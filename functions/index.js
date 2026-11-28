/**
 * Cloud Functions de Quick Message — Recuperación de contraseña.
 *
 * Flujo (todo del lado del servidor; la app NO lee ni escribe en
 * `password_reset_codes`, las reglas de Firestore lo bloquean):
 *
 *   1. sendPasswordResetCode({email})                  → envía código de 4 dígitos
 *   2. verifyPasswordResetCode({email, code})          → devuelve resetToken
 *   3. confirmPasswordReset({email, resetToken, newPassword}) → cambia la contraseña
 *
 * El código y el token se guardan como hash (sha256 + sal), con expiración,
 * límite de intentos y límite de envíos por hora.
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const crypto = require("crypto");
const nodemailer = require("nodemailer");

initializeApp();

// La base de datos de producción se llama "default" (sin paréntesis).
// Se puede sobrescribir por proyecto con functions/.env.<projectId>.
const DATABASE_ID = process.env.FIRESTORE_DATABASE_ID || "default";
const db = getFirestore(DATABASE_ID);

const emailUser = defineSecret("EMAIL_USER");
const emailPassword = defineSecret("EMAIL_PASSWORD");

const COLECCION_CODIGOS = "password_reset_codes";
const COLECCION_LIMITES = "rate_limits";
const COLECCION_LOGS = "email_logs";

const MINUTOS_EXPIRACION_CODIGO = 10;
const MINUTOS_EXPIRACION_TOKEN = 15;
const MAX_INTENTOS_VERIFICACION = 5;
const MAX_ENVIOS_POR_HORA = 5;
const LONGITUD_MINIMA_CONTRASENA = 6;
const REGEX_EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Las callables se usan ANTES de iniciar sesión (olvidé mi contraseña), así que
// Cloud Run debe permitir invocarlas sin credenciales de Google. La seguridad
// la dan las validaciones, límites de intentos y el token de un solo uso.
const OPCIONES_PUBLICAS = { invoker: "public" };

// =====================================================
// Utilidades
// =====================================================

function normalizarEmail(valor) {
  const email = typeof valor === "string" ? valor.trim().toLowerCase() : "";
  if (!email) {
    throw new HttpsError("invalid-argument", "El correo es requerido", { reason: "EMAIL_REQUIRED" });
  }
  if (!REGEX_EMAIL.test(email)) {
    throw new HttpsError("invalid-argument", "Formato de correo inválido", { reason: "EMAIL_INVALID" });
  }
  return email;
}

function hashear(valor, sal) {
  return crypto.createHash("sha256").update(`${sal}:${valor}`).digest("hex");
}

function igualesSeguro(a, b) {
  const bufferA = Buffer.from(a, "hex");
  const bufferB = Buffer.from(b, "hex");
  return bufferA.length === bufferB.length && crypto.timingSafeEqual(bufferA, bufferB);
}

function minutosDesdeAhora(minutos) {
  return Timestamp.fromMillis(Date.now() + minutos * 60 * 1000);
}

async function registrarLog(email, type, status, error) {
  try {
    await db.collection(COLECCION_LOGS).add({
      email,
      type,
      status,
      error: error || null,
      sentAt: FieldValue.serverTimestamp(),
    });
  } catch (e) {
    console.error("No se pudo registrar email_log:", e);
  }
}

/** Busca el usuario en Auth. Solo "user-not-found" se reporta como tal. */
async function obtenerUsuario(email) {
  try {
    return await getAuth().getUserByEmail(email);
  } catch (error) {
    if (error.code === "auth/user-not-found") {
      throw new HttpsError("not-found", "Este correo no está registrado", { reason: "USER_NOT_FOUND" });
    }
    console.error("Error consultando Firebase Auth:", error);
    throw new HttpsError("internal", "No se pudo validar el correo", { reason: "AUTH_LOOKUP_FAILED" });
  }
}

/** Máximo MAX_ENVIOS_POR_HORA códigos por correo en una ventana de 1 hora. */
async function verificarLimiteEnvios(email) {
  const ref = db.collection(COLECCION_LIMITES).doc(email);
  await db.runTransaction(async (tx) => {
    const doc = await tx.get(ref);
    const ahora = Date.now();
    const datos = doc.exists ? doc.data() : null;
    const ventanaVigente = datos && ahora - datos.windowStart.toMillis() < 60 * 60 * 1000;

    if (ventanaVigente && datos.count >= MAX_ENVIOS_POR_HORA) {
      throw new HttpsError("resource-exhausted", "Demasiadas solicitudes. Intenta de nuevo en una hora.", {
        reason: "TOO_MANY_REQUESTS",
      });
    }

    tx.set(ref, ventanaVigente ?
      { count: datos.count + 1, windowStart: datos.windowStart } :
      { count: 1, windowStart: Timestamp.fromMillis(ahora) });
  });
}

function crearTransporte() {
  return nodemailer.createTransport({
    service: "gmail",
    auth: { user: emailUser.value(), pass: emailPassword.value() },
  });
}

// =====================================================
// Plantillas de correo
// =====================================================

function plantillaCodigo(code) {
  return `
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Arial, sans-serif; line-height: 1.6; color: #333; margin: 0; padding: 0; background-color: #f5f5f5; }
    .container { max-width: 600px; margin: 20px auto; background: white; border-radius: 12px; overflow: hidden; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }
    .header { background: linear-gradient(135deg, #00CC88 0%, #CCFF00 100%); color: white; padding: 40px 20px; text-align: center; }
    .header h1 { margin: 0; font-size: 24px; font-weight: 600; }
    .content { padding: 40px 30px; }
    .code-container { background: #f8f9fa; border: 3px solid #00CC88; border-radius: 12px; padding: 30px; text-align: center; margin: 30px 0; }
    .code { font-size: 48px; font-weight: bold; color: #00CC88; letter-spacing: 12px; margin: 10px 0; font-family: 'Courier New', monospace; }
    .code-label { color: #666; font-size: 14px; text-transform: uppercase; letter-spacing: 1px; }
    .expiry { background: #fff3cd; border-left: 4px solid #ffc107; padding: 15px; margin: 20px 0; border-radius: 4px; }
    .footer { text-align: center; color: #666; font-size: 12px; padding: 20px; background: #f8f9fa; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header"><h1>🔐 Recuperación de Contraseña</h1></div>
    <div class="content">
      <p>Hola,</p>
      <p>Recibimos una solicitud para restablecer tu contraseña en <strong>Quick Message</strong>.</p>
      <p>Usa el siguiente código de verificación en la app:</p>
      <div class="code-container">
        <div class="code-label">Tu Código de Verificación</div>
        <div class="code">${code}</div>
      </div>
      <div class="expiry"><strong>⏰ Importante:</strong> Este código expira en ${MINUTOS_EXPIRACION_CODIGO} minutos.</div>
      <p>Si no solicitaste este código, puedes ignorar este email de forma segura.</p>
      <p>Saludos,<br><strong>El equipo de Quick Message</strong></p>
    </div>
    <div class="footer">
      <p>Este es un email automático, por favor no respondas.</p>
      <p>© ${new Date().getFullYear()} Quick Message. Todos los derechos reservados.</p>
    </div>
  </div>
</body>
</html>`;
}

function plantillaContrasenaActualizada() {
  return `
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"></head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Arial; line-height: 1.6; color: #333;">
  <div style="max-width: 600px; margin: 20px auto; background: white; border-radius: 12px;">
    <div style="background: linear-gradient(135deg, #00CC88 0%, #CCFF00 100%); color: white; padding: 40px 20px; text-align: center;">
      <h1>✅ Contraseña Actualizada</h1>
    </div>
    <div style="padding: 40px 30px;">
      <p>Tu contraseña ha sido cambiada exitosamente.</p>
      <p>Ya puedes iniciar sesión con tu nueva contraseña.</p>
      <p>Si no fuiste tú, contacta de inmediato al administrador.</p>
    </div>
  </div>
</body>
</html>`;
}

// =====================================================
// 1. Enviar código
// =====================================================

exports.sendPasswordResetCode = onCall({ ...OPCIONES_PUBLICAS, secrets: [emailUser, emailPassword] }, async (request) => {
  const email = normalizarEmail(request.data?.email);

  await obtenerUsuario(email);
  await verificarLimiteEnvios(email);

  const code = crypto.randomInt(1000, 10000).toString();
  const salt = crypto.randomBytes(16).toString("hex");

  await db.collection(COLECCION_CODIGOS).doc(email).set({
    email,
    codeHash: hashear(code, salt),
    salt,
    attempts: 0,
    verified: false,
    createdAt: FieldValue.serverTimestamp(),
    expiresAt: minutosDesdeAhora(MINUTOS_EXPIRACION_CODIGO),
  });

  try {
    await crearTransporte().sendMail({
      from: `Quick Message <${emailUser.value()}>`,
      to: email,
      subject: "Código de Verificación - Quick Message",
      html: plantillaCodigo(code),
    });
  } catch (error) {
    console.error(`Error al enviar correo a ${email}:`, error);
    await registrarLog(email, "verification_code", "failed", error.message);
    throw new HttpsError("internal", "No se pudo enviar el correo. Intenta más tarde.", { reason: "EMAIL_SEND_FAILED" });
  }

  await registrarLog(email, "verification_code", "sent");
  return { success: true };
});

// =====================================================
// 2. Verificar código → resetToken
// =====================================================

exports.verifyPasswordResetCode = onCall(OPCIONES_PUBLICAS, async (request) => {
  const email = normalizarEmail(request.data?.email);
  const code = typeof request.data?.code === "string" ? request.data.code.trim() : "";

  if (!/^\d{4}$/.test(code)) {
    throw new HttpsError("invalid-argument", "El código debe tener 4 dígitos", { reason: "CODE_FORMAT" });
  }

  const ref = db.collection(COLECCION_CODIGOS).doc(email);

  // La transacción devuelve un resultado en vez de lanzar error en los casos
  // de código incorrecto, para que el incremento de intentos sí se guarde.
  const resultado = await db.runTransaction(async (tx) => {
    const doc = await tx.get(ref);
    if (!doc.exists) return { error: "CODE_NOT_FOUND" };

    const datos = doc.data();
    if (datos.expiresAt.toMillis() < Date.now()) return { error: "CODE_EXPIRED" };
    if (datos.attempts >= MAX_INTENTOS_VERIFICACION) return { error: "TOO_MANY_ATTEMPTS" };

    if (!igualesSeguro(hashear(code, datos.salt), datos.codeHash)) {
      tx.update(ref, { attempts: FieldValue.increment(1) });
      return { error: "CODE_INVALID", restantes: MAX_INTENTOS_VERIFICACION - datos.attempts - 1 };
    }

    const resetToken = crypto.randomBytes(32).toString("hex");
    tx.update(ref, {
      verified: true,
      tokenHash: hashear(resetToken, datos.salt),
      tokenExpiresAt: minutosDesdeAhora(MINUTOS_EXPIRACION_TOKEN),
      verifiedAt: FieldValue.serverTimestamp(),
    });
    return { resetToken };
  });

  switch (resultado.error) {
    case undefined:
      return { resetToken: resultado.resetToken };
    case "CODE_NOT_FOUND":
      throw new HttpsError("failed-precondition", "Código expirado o inválido. Solicita uno nuevo.", { reason: "CODE_NOT_FOUND" });
    case "CODE_EXPIRED":
      throw new HttpsError("deadline-exceeded", "El código ha expirado. Solicita uno nuevo.", { reason: "CODE_EXPIRED" });
    case "TOO_MANY_ATTEMPTS":
      throw new HttpsError("resource-exhausted", "Demasiados intentos. Solicita un código nuevo.", { reason: "TOO_MANY_ATTEMPTS" });
    default:
      throw new HttpsError(
        "permission-denied",
        resultado.restantes > 0 ?
          `Código incorrecto. Te quedan ${resultado.restantes} intento(s).` :
          "Código incorrecto. Solicita un código nuevo.",
        { reason: "CODE_INVALID" },
      );
  }
});

// =====================================================
// 3. Cambiar contraseña
// =====================================================

exports.confirmPasswordReset = onCall({ ...OPCIONES_PUBLICAS, secrets: [emailUser, emailPassword] }, async (request) => {
  const email = normalizarEmail(request.data?.email);
  const resetToken = typeof request.data?.resetToken === "string" ? request.data.resetToken : "";
  const newPassword = typeof request.data?.newPassword === "string" ? request.data.newPassword : "";

  if (newPassword.length < LONGITUD_MINIMA_CONTRASENA) {
    throw new HttpsError("invalid-argument", `La contraseña debe tener al menos ${LONGITUD_MINIMA_CONTRASENA} caracteres`, {
      reason: "WEAK_PASSWORD",
    });
  }

  const ref = db.collection(COLECCION_CODIGOS).doc(email);
  const doc = await ref.get();
  const datos = doc.exists ? doc.data() : null;

  const tokenValido = datos &&
    datos.verified === true &&
    datos.tokenHash &&
    /^[0-9a-f]{64}$/.test(resetToken) &&
    datos.tokenExpiresAt.toMillis() > Date.now() &&
    igualesSeguro(hashear(resetToken, datos.salt), datos.tokenHash);

  if (!tokenValido) {
    throw new HttpsError("permission-denied", "La verificación expiró. Vuelve a solicitar el código.", {
      reason: "TOKEN_INVALID",
    });
  }

  const usuario = await obtenerUsuario(email);

  try {
    await getAuth().updateUser(usuario.uid, { password: newPassword });
  } catch (error) {
    console.error(`Error actualizando contraseña de ${email}:`, error);
    if (error.code === "auth/invalid-password") {
      throw new HttpsError("invalid-argument", "La contraseña no cumple los requisitos", { reason: "WEAK_PASSWORD" });
    }
    throw new HttpsError("internal", "No se pudo cambiar la contraseña", { reason: "UPDATE_FAILED" });
  }

  // Invalida sesiones abiertas con la contraseña anterior y consume el código.
  await getAuth().revokeRefreshTokens(usuario.uid).catch((e) => console.error("revokeRefreshTokens:", e));
  await ref.delete();

  try {
    await crearTransporte().sendMail({
      from: `Quick Message <${emailUser.value()}>`,
      to: email,
      subject: "Contraseña Actualizada - Quick Message",
      html: plantillaContrasenaActualizada(),
    });
    await registrarLog(email, "password_changed", "sent");
  } catch (error) {
    // El cambio ya se aplicó; el correo de confirmación es informativo.
    console.error("Error al enviar confirmación:", error);
    await registrarLog(email, "password_changed", "failed", error.message);
  }

  return { success: true };
});

// =====================================================
// 4. Limpieza programada de códigos vencidos
// =====================================================

exports.scheduledCleanup = onSchedule("every 1 hours", async () => {
  const limite = Timestamp.fromMillis(Date.now() - MINUTOS_EXPIRACION_TOKEN * 60 * 1000);
  const vencidos = await db.collection(COLECCION_CODIGOS).where("expiresAt", "<", limite).get();

  if (vencidos.empty) return;

  const batch = db.batch();
  vencidos.docs.forEach((doc) => batch.delete(doc.ref));
  await batch.commit();

  console.log(`Limpiados ${vencidos.size} códigos vencidos`);
});
