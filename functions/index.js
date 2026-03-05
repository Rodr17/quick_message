const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");
const nodemailer = require("nodemailer");

admin.initializeApp();

// =====================================================
// SECRETS (nueva forma de configurar)
// =====================================================

const emailUser = defineSecret("EMAIL_USER");
const emailPassword = defineSecret("EMAIL_PASSWORD");

// =====================================================
// CONFIGURACIÓN DE EMAIL
// =====================================================

const getEmailTransporter = (user, password) => {
  return nodemailer.createTransport({
    service: "gmail",
    auth: {
      user: user,
      pass: password,
    },
  });
};

// =====================================================
// FUNCIÓN 1: Enviar Código de Verificación (CALLABLE)
// =====================================================

exports.sendPasswordResetCode = onCall({
  secrets: [emailUser, emailPassword],
}, async (request) => {
  const email = request.data.email?.toLowerCase();

  if (!email) {
    throw new HttpsError("invalid-argument", "Email es requerido");
  }

  console.log(`📧 Solicitud de código para: ${email}`);

  // Validar formato de email
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  if (!emailRegex.test(email)) {
    console.error(`❌ Email inválido: ${email}`);
    throw new HttpsError("invalid-argument", "Formato de email inválido");
  }

  // Verificar que el usuario existe en Firebase Auth
  try {
    await admin.auth().getUserByEmail(email);
    console.log(`✅ Usuario verificado: ${email}`);
  } catch (error) {
    console.error(`❌ Usuario no encontrado: ${email}`);
    
    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "failed",
      error: "User not found",
    });
    
    throw new HttpsError("not-found", "Este correo no está registrado");
  }

  // Generar código de 4 dígitos
  const code = (Date.now() % 9000 + 1000).toString();

  // Crear documento en Firestore
  await admin.firestore().collection("password_reset_codes").doc(email).set({
    email,
    code,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    verified: false,
    expiresAt: admin.firestore.Timestamp.fromDate(
      new Date(Date.now() + 10 * 60 * 1000) // 10 minutos
    ),
  });

  // Enviar email
  const mailOptions = {
    from: "Quick Message <noreply@quickmessage.com>",
    to: email,
    subject: "Código de Verificación - Quick Message",
    html: `
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { 
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Arial, sans-serif;
            line-height: 1.6; 
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
          }
          .container { 
            max-width: 600px; 
            margin: 20px auto; 
            background: white;
            border-radius: 12px;
            overflow: hidden;
            box-shadow: 0 2px 8px rgba(0,0,0,0.1);
          }
          .header { 
            background: linear-gradient(135deg, #00CC88 0%, #CCFF00 100%); 
            color: white; 
            padding: 40px 20px; 
            text-align: center;
          }
          .header h1 {
            margin: 0;
            font-size: 24px;
            font-weight: 600;
          }
          .content { 
            padding: 40px 30px; 
          }
          .code-container {
            background: #f8f9fa;
            border: 3px solid #00CC88;
            border-radius: 12px;
            padding: 30px;
            text-align: center;
            margin: 30px 0;
          }
          .code { 
            font-size: 48px;
            font-weight: bold;
            color: #00CC88;
            letter-spacing: 12px;
            margin: 10px 0;
            font-family: 'Courier New', monospace;
          }
          .code-label {
            color: #666;
            font-size: 14px;
            text-transform: uppercase;
            letter-spacing: 1px;
          }
          .expiry {
            background: #fff3cd;
            border-left: 4px solid #ffc107;
            padding: 15px;
            margin: 20px 0;
            border-radius: 4px;
          }
          .footer { 
            text-align: center; 
            color: #666; 
            font-size: 12px; 
            padding: 20px;
            background: #f8f9fa;
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <h1>🔐 Recuperación de Contraseña</h1>
          </div>
          <div class="content">
            <p>Hola,</p>
            <p>Recibimos una solicitud para restablecer tu contraseña en <strong>Quick Message</strong>.</p>
            
            <p>Usa el siguiente código de verificación en la app:</p>
            
            <div class="code-container">
              <div class="code-label">Tu Código de Verificación</div>
              <div class="code">${code}</div>
            </div>
            
            <div class="expiry">
              <strong>⏰ Importante:</strong> Este código expira en 10 minutos.
            </div>
            
            <p>Si no solicitaste este código, puedes ignorar este email de forma segura.</p>
            
            <p>Saludos,<br><strong>El equipo de Quick Message</strong></p>
          </div>
          <div class="footer">
            <p>Este es un email automático, por favor no respondas.</p>
            <p>© 2026 Quick Message. Todos los derechos reservados.</p>
          </div>
        </div>
      </body>
      </html>
    `,
  };

  try {
    const transporter = getEmailTransporter(
      emailUser.value(),
      emailPassword.value()
    );
    await transporter.sendMail(mailOptions);

    console.log(`✅ Email enviado exitosamente a: ${email}`);

    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "sent",
    });

    return { 
      success: true, 
      message: "Código enviado exitosamente",
    };
  } catch (error) {
    console.error(`❌ Error al enviar email a ${email}:`, error);

    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "failed",
      error: error.message,
    });

    throw new HttpsError("internal", "Error al enviar email");
  }
});

// =====================================================
// FUNCIÓN 1B: Trigger heredado (mantener para compatibilidad)
// =====================================================

exports.sendVerificationCode = onDocumentCreated({
  document: "password_reset_codes/{email}",
  secrets: [emailUser, emailPassword],
}, async (event) => {
  const data = event.data.data();
  const { email, code } = data;

  console.log(`📧 Enviando código a: ${email}`);

  // Validar formato de email
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  if (!emailRegex.test(email)) {
    console.error(`❌ Email inválido: ${email}`);

    // Actualizar documento con error para que frontend lo detecte inmediatamente
    await event.data.ref.update({
      error: "Formato de email inválido",
      failedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "failed",
      error: "Invalid email format",
    });

    // NO lanzar error - el frontend ya recibió la notificación vía Firestore
    console.log("✓ Error comunicado al frontend");
    return;
  }

  // Verificar que el usuario existe en Firebase Auth
  try {
    await admin.auth().getUserByEmail(email);
    console.log(`✅ Usuario verificado: ${email}`);
  } catch (error) {
    console.error(`❌ Usuario no encontrado: ${email}`);

    // Actualizar documento con error para que frontend lo detecte inmediatamente
    await event.data.ref.update({
      error: "Este correo no está registrado",
      failedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Registrar en logs
    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "failed",
      error: "User not found",
    });

    // NO lanzar error - el frontend ya recibió la notificación vía Firestore
    console.log("✓ Error comunicado al frontend");
    return;
  }

  const mailOptions = {
    from: "Quick Message <noreply@quickmessage.com>",
    to: email,
    subject: "Código de Verificación - Quick Message",
    html: `
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { 
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Arial, sans-serif;
            line-height: 1.6; 
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
          }
          .container { 
            max-width: 600px; 
            margin: 20px auto; 
            background: white;
            border-radius: 12px;
            overflow: hidden;
            box-shadow: 0 2px 8px rgba(0,0,0,0.1);
          }
          .header { 
            background: linear-gradient(135deg, #00CC88 0%, #CCFF00 100%); 
            color: white; 
            padding: 40px 20px; 
            text-align: center;
          }
          .header h1 {
            margin: 0;
            font-size: 24px;
            font-weight: 600;
          }
          .content { 
            padding: 40px 30px; 
          }
          .code-container {
            background: #f8f9fa;
            border: 3px solid #00CC88;
            border-radius: 12px;
            padding: 30px;
            text-align: center;
            margin: 30px 0;
          }
          .code { 
            font-size: 48px;
            font-weight: bold;
            color: #00CC88;
            letter-spacing: 12px;
            margin: 10px 0;
            font-family: 'Courier New', monospace;
          }
          .code-label {
            color: #666;
            font-size: 14px;
            text-transform: uppercase;
            letter-spacing: 1px;
          }
          .expiry {
            background: #fff3cd;
            border-left: 4px solid #ffc107;
            padding: 15px;
            margin: 20px 0;
            border-radius: 4px;
          }
          .footer { 
            text-align: center; 
            color: #666; 
            font-size: 12px; 
            padding: 20px;
            background: #f8f9fa;
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <h1>🔐 Recuperación de Contraseña</h1>
          </div>
          <div class="content">
            <p>Hola,</p>
            <p>Recibimos una solicitud para restablecer tu contraseña en <strong>Quick Message</strong>.</p>
            
            <p>Usa el siguiente código de verificación en la app:</p>
            
            <div class="code-container">
              <div class="code-label">Tu Código de Verificación</div>
              <div class="code">${code}</div>
            </div>
            
            <div class="expiry">
              <strong>⏰ Importante:</strong> Este código expira en 10 minutos.
            </div>
            
            <p>Si no solicitaste este código, puedes ignorar este email de forma segura.</p>
            
            <p>Saludos,<br><strong>El equipo de Quick Message</strong></p>
          </div>
          <div class="footer">
            <p>Este es un email automático, por favor no respondas.</p>
            <p>© ${new Date().getFullYear()} Quick Message. Todos los derechos reservados.</p>
          </div>
        </div>
      </body>
      </html>
    `,
  };

  try {
    const transporter = getEmailTransporter(
      emailUser.value(),
      emailPassword.value()
    );
    await transporter.sendMail(mailOptions);

    console.log(`✅ Email enviado exitosamente a: ${email}`);

    // Marcar el documento como enviado para que el frontend sepa
    await event.data.ref.update({
      sent: true,
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "sent",
    });

    return { success: true };
  } catch (error) {
    console.error(`❌ Error al enviar email a ${email}:`, error);

    // Marcar error en el documento para que el frontend lo detecte
    await event.data.ref.update({
      error: error.message,
      failedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await admin.firestore().collection("email_logs").add({
      email,
      type: "verification_code",
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "failed",
      error: error.message,
    });

    throw new HttpsError("internal", "Error al enviar email");
  }
});

// =====================================================
// FUNCIÓN 2: Cambiar Contraseña
// =====================================================

exports.resetPassword = onDocumentCreated({
  document: "password_change_requests/{requestId}",
  secrets: [emailUser, emailPassword],
}, async (event) => {
  const data = event.data.data();
  const { email, newPassword } = data;

  console.log(`🔑 Procesando cambio de contraseña para: ${email}`);

  try {
    const codeDoc = await admin.firestore()
      .collection("password_reset_codes")
      .doc(email.toLowerCase())
      .get();

    if (!codeDoc.exists || !codeDoc.data().verified) {
      throw new Error("Código no verificado");
    }

    const user = await admin.auth().getUserByEmail(email);

    await admin.auth().updateUser(user.uid, {
      password: newPassword,
    });

    await event.data.ref.update({
      status: "completed",
      completedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await codeDoc.ref.delete();

    console.log(`✅ Contraseña cambiada exitosamente para: ${email}`);

    await sendPasswordChangedEmail(
      email,
      emailUser.value(),
      emailPassword.value()
    );

    return { success: true };
  } catch (error) {
    console.error(`❌ Error al cambiar contraseña:`, error);

    await event.data.ref.update({
      status: "failed",
      error: error.message,
      failedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    throw new HttpsError("internal", "Error al cambiar contraseña");
  }
});

// =====================================================
// FUNCIÓN AUXILIAR: Email de Confirmación
// =====================================================

async function sendPasswordChangedEmail(email, user, password) {
  const mailOptions = {
    from: "Quick Message <noreply@quickmessage.com>",
    to: email,
    subject: "Contraseña Actualizada - Quick Message",
    html: `
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <style>
          body { 
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Arial;
            line-height: 1.6; 
            color: #333;
          }
          .container { 
            max-width: 600px; 
            margin: 20px auto; 
            background: white;
            border-radius: 12px;
          }
          .header { 
            background: linear-gradient(135deg, #00CC88 0%, #CCFF00 100%); 
            color: white; 
            padding: 40px 20px; 
            text-align: center;
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <h1>✅ Contraseña Actualizada</h1>
          </div>
          <div style="padding: 40px 30px;">
            <p>Tu contraseña ha sido cambiada exitosamente.</p>
            <p>Ya puedes iniciar sesión con tu nueva contraseña.</p>
          </div>
        </div>
      </body>
      </html>
    `,
  };

  try {
    const transporter = getEmailTransporter(user, password);
    await transporter.sendMail(mailOptions);
    console.log(`✅ Email de confirmación enviado a: ${email}`);
  } catch (error) {
    console.error("⚠️ Error al enviar email de confirmación:", error);
  }
}

// =====================================================
// FUNCIÓN 3: Limpieza Programada
// =====================================================

exports.scheduledCleanup = onSchedule("every 1 hours", async () => {
  console.log("🕐 Limpieza automática...");

  const now = admin.firestore.Timestamp.now();
  const expiredCodes = await admin.firestore()
    .collection("password_reset_codes")
    .where("expiresAt", "<", now)
    .get();

  const batch = admin.firestore().batch();
  expiredCodes.docs.forEach((doc) => {
    batch.delete(doc.ref);
  });

  await batch.commit();

  console.log(`✅ Limpiados ${expiredCodes.size} códigos`);
});

// =====================================================
// FUNCIÓN 4: Rate Limiting
// =====================================================

exports.checkRateLimit = onCall(async (request) => {
  const { email } = request.data;

  const rateLimitDoc = await admin.firestore()
    .collection("rate_limits")
    .doc(email)
    .get();

  if (rateLimitDoc.exists) {
    const { attempts, lastAttempt } = rateLimitDoc.data();
    const timeSince = Date.now() - lastAttempt.toMillis();

    if (timeSince < 3600000 && attempts >= 3) {
      throw new HttpsError(
        "resource-exhausted",
        "Demasiados intentos. Intenta en 1 hora."
      );
    }
  }

  return { allowed: true };
});
