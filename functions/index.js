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

// =====================================================
// 5. Planeación de rutas en el servidor
// =====================================================
//
// La app llama a planificarRuta({lat, lng}) al iniciar la navegación. El
// servidor elige las paradas de la jornada (máx. config.maxParadasPorRuta),
// calcula el orden (vecino más cercano + 2-opt, sin costo de Google), pide el
// trazo por calles a la Routes API en bloques de ≤10 intermedias (tarifa
// Essentials) y guarda el plan en driver_routes. La app dibuja el mapa leyendo
// ese único documento. Si ya hay un plan vigente, se reutiliza sin escribir.

const { GoogleAuth } = require("google-auth-library");
const planificacion = require("./planificacion");

const CONFIG_OPERACION_DEFECTO = {
  maxParadasPorRuta: 40, // paradas por jornada (decisión del proyecto, 01/12/2026)
  minutosPorVisita: 10, // tiempo estimado en cada domicilio, para las horas de llegada
  horasLiberacionPendiente: 0, // 0 = no liberar; ver liberarEntregasVencidas
  minutosSinSenalParaPausar: 10, // ver vigilarRecorridos
};
const ESTADOS_PENDIENTES = ["pendiente", "enRuta"];
const ESTADOS_PLAN_VIGENTE = ["planned", "active", "paused"]; // paused: se continúa sin recalcular
const VERSION_PLAN = 2;
const VELOCIDAD_RESPALDO_KMH = 25; // si la Routes API falla, estimación urbana

let configCache = null;
let configCacheMs = 0;

/** Configuración operativa desde config/operacion (cacheada 5 min por instancia). */
async function configOperacion() {
  if (configCache && Date.now() - configCacheMs < 5 * 60 * 1000) return configCache;
  const doc = await db.collection("config").doc("operacion").get();
  configCache = { ...CONFIG_OPERACION_DEFECTO, ...(doc.exists ? doc.data() : {}) };
  configCacheMs = Date.now();
  return configCache;
}

const googleAuth = new GoogleAuth({ scopes: ["https://www.googleapis.com/auth/cloud-platform"] });

/**
 * Trazo por calles de un bloque (origen → ≤10 intermedias → destino) con la
 * Routes API. Devuelve null si falla: el plan se guarda igual y la app dibuja
 * líneas rectas para ese bloque.
 */
async function trazarBloque(bloque) {
  const punto = (p) => ({ location: { latLng: { latitude: p.lat, longitude: p.lng } } });
  try {
    const cliente = await googleAuth.getClient();
    const { token } = await cliente.getAccessToken();
    const proyecto = await googleAuth.getProjectId();
    const respuesta = await fetch("https://routes.googleapis.com/directions/v2:computeRoutes", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${token}`,
        "X-Goog-User-Project": proyecto,
        "Content-Type": "application/json",
        // Solo los campos necesarios: menos datos y la tarifa más baja.
        "X-Goog-FieldMask": "routes.polyline.encodedPolyline,routes.legs.distanceMeters,routes.legs.duration",
      },
      body: JSON.stringify({
        origin: punto(bloque.origen),
        destination: punto(bloque.destino),
        intermediates: bloque.intermedias.map(punto),
        travelMode: "DRIVE",
        routingPreference: "TRAFFIC_UNAWARE",
        polylineQuality: "OVERVIEW",
      }),
    });
    if (!respuesta.ok) {
      console.error(`Routes API ${respuesta.status}: ${(await respuesta.text()).slice(0, 300)}`);
      return null;
    }
    const ruta = (await respuesta.json()).routes?.[0];
    if (!ruta) return null;
    return {
      polilinea: ruta.polyline?.encodedPolyline ?? null,
      tramos: (ruta.legs ?? []).map((l) => ({
        distanciaM: l.distanceMeters ?? 0,
        segundos: parseInt(String(l.duration ?? "0s").replace("s", ""), 10) || 0,
      })),
    };
  } catch (error) {
    console.error("Error al trazar bloque con Routes API:", error);
    return null;
  }
}

/** Tramos de respaldo (línea recta a velocidad urbana) cuando la Routes API falla. */
function tramosEstimados(bloque) {
  const puntos = [bloque.origen, ...bloque.intermedias, bloque.destino];
  return puntos.slice(1).map((p, i) => {
    const distanciaM = Math.round(planificacion.distanciaM(puntos[i], p) * 1.3); // factor calles
    return { distanciaM, segundos: Math.round(distanciaM / (VELOCIDAD_RESPALDO_KMH / 3.6)) };
  });
}

/**
 * Busca el plan vigente del conductor y comprueba que sus paradas restantes
 * sigan pendientes y asignadas a él. Lee ≤ (planes vigentes + paradas restantes).
 */
async function planVigente(uid) {
  const planes = await db.collection("driver_routes")
    .where("driverId", "==", uid)
    .where("status", "in", ESTADOS_PLAN_VIGENTE)
    .get();

  const candidato = planes.docs
    .filter((d) => d.get("version") === VERSION_PLAN)
    .sort((a, b) => (b.get("createdAt")?.toMillis() ?? 0) - (a.get("createdAt")?.toMillis() ?? 0))[0];

  const anteriores = planes.docs.filter((d) => d.id !== candidato?.id);
  if (!candidato) return { plan: null, anteriores };

  const indice = candidato.get("currentDeliveryIndex") ?? 0;
  const restantes = (candidato.get("deliveryIds") ?? []).slice(indice);
  if (!restantes.length) return { plan: null, anteriores: planes.docs };

  const docs = await db.getAll(...restantes.map((id) => db.collection("deliveries").doc(id)));
  const vigente = docs.every((d) => d.exists && d.get("driverId") === uid &&
    ESTADOS_PENDIENTES.includes(d.get("status")));

  return vigente ? { plan: candidato, anteriores } : { plan: null, anteriores: planes.docs };
}

exports.planificarRuta = onCall({ ...OPCIONES_PUBLICAS, timeoutSeconds: 60, memory: "256MiB" }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Inicia sesión para planear tu ruta", { reason: "UNAUTHENTICATED" });

  const lat = Number(request.data?.lat);
  const lng = Number(request.data?.lng);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    throw new HttpsError("invalid-argument", "Ubicación inválida", { reason: "INVALID_LOCATION" });
  }
  const forzar = request.data?.forzar === true;
  const origen = { lat, lng };

  // 1. Reutilizar el plan vigente si sigue siendo válido (0 escrituras).
  const { plan, anteriores } = await planVigente(uid);
  if (plan && !forzar) {
    return { routeId: plan.id, reutilizado: true, paradas: plan.get("deliveryIds").length };
  }

  // 2. Entregas pendientes del conductor.
  const config = await configOperacion();
  const pendientes = await db.collection("deliveries")
    .where("driverId", "==", uid)
    .where("status", "in", ESTADOS_PENDIENTES)
    .get();

  const entregas = pendientes.docs
    .map((d) => ({
      id: d.id,
      lat: d.get("latitude"),
      lng: d.get("longitude"),
      prioridad: d.get("priority"),
      vencimientoMs: d.get("deadline")?.toMillis?.(),
    }))
    .filter((e) => Number.isFinite(e.lat) && Number.isFinite(e.lng) && !(e.lat === 0 && e.lng === 0));

  if (!entregas.length) {
    throw new HttpsError("failed-precondition", "No tienes entregas pendientes para planear", { reason: "NO_DELIVERIES" });
  }

  // 3. Selección de la jornada y orden de visita (sin costo de Google).
  const seleccion = planificacion.seleccionarParadas(entregas, origen, config.maxParadasPorRuta);
  const orden = planificacion.ordenarParadas(origen, seleccion);

  // 4. Trazo por calles en bloques de ≤10 intermedias, en paralelo.
  const bloques = planificacion.bloquesParaTrazo(origen, orden);
  const trazos = await Promise.all(bloques.map(trazarBloque));
  const tramos = trazos.flatMap((t, i) => t?.tramos?.length === bloques[i].intermedias.length + 1 ?
    t.tramos : tramosEstimados(bloques[i]));

  // Horas estimadas de llegada (minutos desde el inicio, con tiempo de visita).
  let acumuladoSeg = 0;
  const paradas = orden.map((e, i) => {
    acumuladoSeg += tramos[i].segundos + (i > 0 ? config.minutosPorVisita * 60 : 0);
    return { deliveryId: e.id, lat: e.lat, lng: e.lng, distanciaM: tramos[i].distanciaM, llegadaMin: Math.round(acumuladoSeg / 60) };
  });
  const distanciaTotal = tramos.reduce((s, t) => s + t.distanciaM, 0);
  const minutosTotales = Math.round(acumuladoSeg / 60) + config.minutosPorVisita;

  // 5. Guardar en un solo lote: plan nuevo, planes anteriores reemplazados y
  //    orden en cada entrega (routeId/routeOrder los lee el panel).
  const refPlan = db.collection("driver_routes").doc();
  const lote = db.batch();
  lote.set(refPlan, {
    // Campos que ya leen la app 1.0.x y el panel:
    driverId: uid,
    deliveryIds: orden.map((e) => e.id),
    status: "planned",
    createdAt: FieldValue.serverTimestamp(),
    startedAt: null,
    completedAt: null,
    totalDistance: distanciaTotal,
    estimatedTime: minutosTotales,
    currentDeliveryIndex: 0,
    // Plan del servidor:
    version: VERSION_PLAN,
    algoritmo: "vecino_2opt",
    huella: planificacion.huellaPlan(orden.map((e) => e.id)),
    origen,
    paradas,
    trazos: trazos.map((t) => t?.polilinea ?? null),
    paradasPorTrazo: 11,
    pendientesFueraDelPlan: entregas.length - orden.length,
  });
  anteriores.forEach((d) => lote.update(d.ref, { status: "reemplazada", replacedAt: FieldValue.serverTimestamp() }));
  orden.forEach((e, i) => lote.update(db.collection("deliveries").doc(e.id), { routeId: refPlan.id, routeOrder: i + 1 }));
  await lote.commit();

  console.log(`Plan ${refPlan.id} para ${uid}: ${orden.length}/${entregas.length} paradas, ` +
    `${bloques.length} bloques, ${trazos.filter(Boolean).length} trazados`);

  return { routeId: refPlan.id, reutilizado: false, paradas: orden.length, fueraDelPlan: entregas.length - orden.length };
});

// =====================================================
// 6. Liberar entregas aceptadas y no iniciadas
// =====================================================
//
// Si un conductor ACEPTA una entrega en la app (tiene acceptedAt) y no inicia
// ruta en config/operacion.horasLiberacionPendiente horas, vuelve a quedar
// disponible para otros. Las asignadas desde el panel no tienen acceptedAt y
// no se tocan. Con el valor en 0 (por defecto) solo cuesta 1 lectura por hora.

exports.liberarEntregasVencidas = onSchedule({ schedule: "every 1 hours", timeZone: "America/Monterrey" }, async () => {
  const { horasLiberacionPendiente: horas } = await configOperacion();
  if (!(Number(horas) > 0)) return;

  const limite = Timestamp.fromMillis(Date.now() - Number(horas) * 60 * 60 * 1000);
  const vencidas = await db.collection("deliveries")
    .where("status", "==", "pendiente")
    .where("acceptedAt", "<", limite)
    .get();
  if (vencidas.empty) return;

  // Lotes de hasta 500 escrituras (límite de Firestore).
  for (let i = 0; i < vencidas.docs.length; i += 500) {
    const lote = db.batch();
    vencidas.docs.slice(i, i + 500).forEach((doc) => lote.update(doc.ref, {
      status: "disponible",
      driverId: FieldValue.delete(),
      acceptedAt: FieldValue.delete(),
      routeId: FieldValue.delete(),
      routeOrder: FieldValue.delete(),
      releasedAt: FieldValue.serverTimestamp(),
    }));
    await lote.commit();
  }
  console.log(`Liberadas ${vencidas.size} entregas aceptadas hace más de ${horas} h sin iniciar ruta`);
});

// =====================================================
// 7. Tarjeta bancaria cifrada
// =====================================================
//
// El número de tarjeta (o CLABE) se cifra en el servidor con AES-256-GCM y una
// llave en Secret Manager (TARJETA_LLAVE, 32 bytes en base64). En Firestore
// solo queda el texto cifrado y los últimos 4 dígitos para mostrarlos. La app
// nunca ve la llave. Los datos que aún estén en claro (versiones anteriores de
// la app o registros viejos) los cifra el barrido programado.

const tarjetaLlave = defineSecret("TARJETA_LLAVE");

function llaveTarjeta() {
  const llave = Buffer.from(tarjetaLlave.value() || "", "base64");
  if (llave.length !== 32) throw new Error("TARJETA_LLAVE debe ser de 32 bytes en base64");
  return llave;
}

/** Formato: v1:<iv>:<tag>:<cifrado>, todo en base64. */
function cifrarTarjeta(numero) {
  const iv = crypto.randomBytes(12);
  const cifrador = crypto.createCipheriv("aes-256-gcm", llaveTarjeta(), iv);
  const cifrado = Buffer.concat([cifrador.update(numero, "utf8"), cifrador.final()]);
  return ["v1", iv, cifrador.getAuthTag(), cifrado].map((p) => (typeof p === "string" ? p : p.toString("base64"))).join(":");
}

/** Solo dígitos; tarjeta (15-16) o CLABE (18). */
function normalizarNumeroTarjeta(valor) {
  const digitos = String(valor ?? "").replace(/[\s-]/g, "");
  return /^\d{15,19}$/.test(digitos) ? digitos : null;
}

function datosCifradosTarjeta(numero) {
  return {
    "bankCard.cardNumberCifrado": cifrarTarjeta(numero),
    "bankCard.last4": numero.slice(-4),
    "bankCard.cardNumber": FieldValue.delete(),
    "bankCard.cifradoEn": FieldValue.serverTimestamp(),
  };
}

exports.guardarTarjeta = onCall({ ...OPCIONES_PUBLICAS, secrets: [tarjetaLlave] }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Inicia sesión para guardar tu tarjeta", { reason: "UNAUTHENTICATED" });

  const texto = (v, min, max) => {
    const t = typeof v === "string" ? v.trim() : "";
    return t.length >= min && t.length <= max ? t : null;
  };
  const titular = texto(request.data?.holderName, 2, 120);
  const banco = texto(request.data?.bankName, 2, 80);
  if (!titular || !banco) {
    throw new HttpsError("invalid-argument", "Escribe el nombre del titular y del banco", { reason: "INVALID_FIELDS" });
  }

  const cambios = { "bankCard.holderName": titular, "bankCard.bankName": banco };

  // El número es opcional al editar: si no viene, se conserva el cifrado actual.
  if (request.data?.cardNumber != null && String(request.data.cardNumber).trim() !== "") {
    const numero = normalizarNumeroTarjeta(request.data.cardNumber);
    if (!numero) {
      throw new HttpsError("invalid-argument", "El número debe tener de 15 a 19 dígitos (tarjeta o CLABE)", { reason: "INVALID_CARD" });
    }
    Object.assign(cambios, datosCifradosTarjeta(numero));
  }

  const firma = texto(request.data?.signatureUrl, 10, 2000);
  if (firma) cambios["bankCard.signatureUrl"] = firma;

  const ref = db.collection("users").doc(uid);
  if (!(await ref.get()).exists) {
    throw new HttpsError("failed-precondition", "Tu perfil aún no existe", { reason: "NO_PROFILE" });
  }
  await ref.update(cambios);
  return { last4: cambios["bankCard.last4"] ?? null };
});

exports.cifrarTarjetasEnClaro = onSchedule({ schedule: "every 1 hours", secrets: [tarjetaLlave] }, async () => {
  // Solo trae usuarios que todavía tienen el número en claro (normalmente 0).
  const enClaro = await db.collection("users").where("bankCard.cardNumber", ">", "").get();
  let cifradas = 0;
  for (const doc of enClaro.docs) {
    const numero = normalizarNumeroTarjeta(doc.get("bankCard.cardNumber"));
    // Si el dato guardado no es un número válido, igual se cifra tal cual para no dejarlo en claro.
    const valor = numero ?? String(doc.get("bankCard.cardNumber"));
    await doc.ref.update(datosCifradosTarjeta(valor));
    cifradas++;
  }
  if (cifradas) console.log(`Cifradas ${cifradas} tarjetas que estaban en claro`);
});

// =====================================================
// 8. Vigilancia de recorridos conectados
// =====================================================
//
// Un recorrido `active` significa que el conductor está navegando AHORA. La
// app manda una señal de vida a driver_tracking cada 50–60 s. Si el servidor
// no la recibe en config/operacion.minutosSinSenalParaPausar minutos (la app se
// cerró, se quedó sin batería o sin red), el recorrido pasa a `paused`
// (motivo 'sin_senal'), sus entregas `enRuta` vuelven a `pendiente` y el
// seguimiento queda cerrado (`connected: false`, NO se borra: el panel solo
// copia los documentos cuyo `timestamp` cambió). El conductor lo continúa
// desde la app sin recalcular el plan.
// Costo por corrida: 1 consulta + 1 lectura de seguimiento por recorrido activo
// (+ 1 más dentro de la transacción de cada recorrido que se pausa).

const recorridos = require("./recorridos");

exports.vigilarRecorridos = onSchedule({ schedule: "every 5 minutes", timeZone: "America/Monterrey" }, async () => {
  const { minutosSinSenalParaPausar: minutos } = await configOperacion();
  const activos = await db.collection("driver_routes").where("status", "==", "active").get();
  if (activos.empty) return;

  const conductores = [...new Set(activos.docs.map((d) => d.get("driverId")).filter(Boolean))];
  const seguimientos = await db.getAll(...conductores.map((id) => db.collection("driver_tracking").doc(id)));
  const senalPorConductor = new Map(seguimientos.map((d) => [d.id, recorridos.ultimaSenalMs(d.data())]));

  const debePausar = (ruta, ultimaSenalMs) => recorridos.debePausarPorSenal({
    ahoraMs: Date.now(),
    ultimaSenalMs,
    conectadoDesdeMs: Math.max(recorridos.aMs(ruta.get("startedAt")) ?? 0, recorridos.aMs(ruta.get("resumedAt")) ?? 0) || null,
    minutosSinSenal: Number(minutos) || 10,
  });

  let pausados = 0;
  for (const ruta of activos.docs) {
    const conductor = ruta.get("driverId");
    if (!debePausar(ruta, senalPorConductor.get(conductor) ?? null)) continue;

    // Transacción: solo pausa si sigue activo y sin señal (idempotente si otra
    // corrida o la app ya lo cambiaron), regresa sus entregas enRuta a
    // pendiente y cierra el seguimiento conservando la última posición.
    const pausado = await db.runTransaction(async (tx) => {
      const seguimientoRef = db.collection("driver_tracking").doc(conductor);
      const actual = await tx.get(ruta.ref);
      const seguimiento = await tx.get(seguimientoRef);
      if (actual.get("status") !== "active") return false;
      if (!debePausar(actual, recorridos.ultimaSenalMs(seguimiento.data()))) return false; // llegó señal
      const enRuta = await tx.get(db.collection("deliveries")
        .where("routeId", "==", ruta.id)
        .where("status", "==", "enRuta"));
      tx.update(ruta.ref, {
        status: "paused",
        pausedAt: FieldValue.serverTimestamp(),
        pauseReason: "sin_senal",
        lastActivityAt: FieldValue.serverTimestamp(),
        events: FieldValue.arrayUnion({ tipo: "pausado", en: Timestamp.now(), motivo: "sin_senal", origen: "servidor" }),
      });
      enRuta.docs
        .filter((d) => d.get("driverId") === conductor)
        .forEach((d) => tx.update(d.ref, { status: "pendiente" }));
      if (seguimiento.exists) {
        // Un documento ya cerrado conserva su lastPositionAt; si estaba
        // abierto, su último timestamp fue la última señal del teléfono.
        const yaCerrado = seguimiento.get("connected") === false;
        tx.set(seguimientoRef, {
          connected: false,
          routeStatus: "paused",
          disconnectReason: "sin_senal",
          disconnectedAt: FieldValue.serverTimestamp(),
          timestamp: FieldValue.serverTimestamp(),
          ...(!yaCerrado && seguimiento.get("timestamp") ? { lastPositionAt: seguimiento.get("timestamp") } : {}),
          speed: FieldValue.delete(),
          heading: FieldValue.delete(),
        }, { merge: true });
      }
      return true;
    });
    if (pausado) pausados++;
  }
  if (pausados) console.log(`Pausados ${pausados} recorridos sin señal por más de ${minutos} min`);
});
