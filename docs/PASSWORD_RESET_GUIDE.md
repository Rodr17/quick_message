# Recuperación de Contraseña con Códigos de Verificación

## 📋 Flujo Implementado

El sistema de recuperación de contraseña funciona en **3 pasos**:

### **Paso 1: Solicitar Código de Verificación**
1. Usuario ingresa su email
2. Sistema verifica que el email exista en Firebase Auth
3. Genera código de 4 dígitos aleatorio
4. Guarda el código en Firestore con expiración de 10 minutos
5. **IMPORTANTE**: El código se muestra en el debug console

### **Paso 2: Verificar Código**
1. Usuario ingresa el código de 4 dígitos
2. Sistema valida contra Firestore:
   - Código correcto
   - No expirado (< 10 minutos)
   - No usado anteriormente
3. Marca el código como verificado
4. Permite pasar al paso 3

### **Paso 3: Nueva Contraseña**
1. Usuario ingresa nueva contraseña y confirmación
2. Sistema simula el cambio de contraseña
3. Muestra modal de éxito
4. Redirige al login

## ⚠️ Limitaciones Actuales (Modo Desarrollo)

### **No se envía email automáticamente**
- Los códigos se generan pero NO se envían por email
- Los códigos se muestran en el **Debug Console** para pruebas
- Ver salida de `flutter run` para encontrar el código

### **No se cambia la contraseña realmente**
- Firebase Auth no permite cambiar contraseñas sin autenticación
- Se guarda una "solicitud" en Firestore pero no se aplica
- En producción, necesitas **Cloud Functions**

## 🔧 Configuración de Firestore

Agrega estas reglas de seguridad a tu Firestore:

```javascript
match /password_reset_codes/{email} {
  // Solo lectura/escritura desde el servidor (Cloud Functions)
  // O permitir escritura solo si el documento no existe o está expirado
  allow create: if true;
  allow read: if request.auth != null || request.resource.data.email == email;
  allow update: if request.auth != null;
  allow delete: if request.auth != null;
}

match /password_change_requests/{requestId} {
  // Solo para Cloud Functions
  allow create: if true;
  allow read, update, delete: if false;
}
```

## 🚀 Implementación en Producción

Para hacer que esto funcione **100% en producción**, necesitas:

### **1. Cloud Function para Enviar Emails**

Crea una Cloud Function que envíe el código por email:

```javascript
// functions/index.js
const functions = require('firebase-functions');
const admin = require('firebase-admin');
const nodemailer = require('nodemailer');

admin.initializeApp();

// Configurar transporte de email (ejemplo con Gmail)
const transporter = nodemailer.createTransporter({
  service: 'gmail',
  auth: {
    user: 'tu-email@gmail.com',
    pass: 'tu-app-password'
  }
});

exports.sendVerificationCode = functions.firestore
  .document('password_reset_codes/{email}')
  .onCreate(async (snap, context) => {
    const data = snap.data();
    const { email, code } = data;

    const mailOptions = {
      from: 'Quick Message <noreply@quickmessage.com>',
      to: email,
      subject: 'Código de Verificación - Quick Message',
      html: `
        <h2>Recuperación de Contraseña</h2>
        <p>Tu código de verificación es:</p>
        <h1 style="color: #00CC88; font-size: 32px;">${code}</h1>
        <p>Este código expira en 10 minutos.</p>
        <p>Si no solicitaste este código, ignora este email.</p>
      `
    };

    try {
      await transporter.sendMail(mailOptions);
      console.log('Email enviado a:', email);
    } catch (error) {
      console.error('Error al enviar email:', error);
    }
  });
```

### **2. Cloud Function para Cambiar Contraseña**

```javascript
exports.resetPassword = functions.firestore
  .document('password_change_requests/{requestId}')
  .onCreate(async (snap, context) => {
    const data = snap.data();
    const { email, newPasswordHash } = data;

    try {
      // Obtener usuario por email
      const user = await admin.auth().getUserByEmail(email);
      
      // Cambiar contraseña usando Admin SDK
      await admin.auth().updateUser(user.uid, {
        password: newPasswordHash // En realidad usa la contraseña real, no el hash
      });

      // Actualizar estado de la solicitud
      await snap.ref.update({ status: 'completed' });
      
      console.log('Contraseña cambiada para:', email);
    } catch (error) {
      console.error('Error al cambiar contraseña:', error);
      await snap.ref.update({ status: 'failed', error: error.message });
    }
  });
```

### **3. Desplegar Cloud Functions**

```bash
# Instalar Firebase CLI
npm install -g firebase-tools

# Login
firebase login

# Inicializar Functions
firebase init functions

# Instalar dependencias
cd functions
npm install nodemailer

# Desplegar
firebase deploy --only functions
```

## 🧪 Cómo Probar (Desarrollo)

### **1. Iniciar la app**
```bash
flutter run
```

### **2. Ir a "Olvidé mi contraseña"**
- Desde login, tap en "¿Olvidaste tu contraseña?"

### **3. Paso 1: Ingresar email**
- Usa un email que exista en Firebase Auth
- Ejemplo: `test@example.com`
- Tap "Continuar"

### **4. Ver código en consola**
Busca en la salida del terminal:
```
✅ Código de verificación generado para test@example.com
🔐 CÓDIGO (solo para desarrollo): 1234
⏰ Expira a las: 2026-02-28 15:30:00.000
```

### **5. Paso 2: Ingresar código**
- Ingresa el código de 4 dígitos que viste en consola
- Tap "Confirmar"

### **6. Paso 3: Nueva contraseña**
- Ingresa nueva contraseña (mínimo 6 caracteres)
- Confirma la contraseña
- Tap "Continuar"

### **7. Ver modal de éxito**
- Debe aparecer el modal "¡Restablecimiento de contraseña exitoso!"
- Tap "Iniciar sesión"

### **⚠️ NOTA**: 
La contraseña NO se cambia realmente. Para probarlo completamente, necesitas implementar Cloud Functions.

## 📱 Servicios Alternativos de Email

Si no quieres usar Cloud Functions, puedes usar servicios de terceros:

### **SendGrid**
```dart
// lib/services/email_service.dart
import 'package:http/http.dart' as http;
import 'dart:convert';

class EmailService {
  static const String _apiKey = 'TU_SENDGRID_API_KEY';
  
  Future<void> sendVerificationCode(String email, String code) async {
    final response = await http.post(
      Uri.parse('https://api.sendgrid.com/v3/mail/send'),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'personalizations': [
          {
            'to': [{'email': email}],
            'subject': 'Código de Verificación - Quick Message'
          }
        ],
        'from': {'email': 'noreply@quickmessage.com'},
        'content': [
          {
            'type': 'text/html',
            'value': '<h1>Tu código es: $code</h1>'
          }
        ]
      }),
    );
    
    if (response.statusCode != 202) {
      throw Exception('Error al enviar email');
    }
  }
}
```

### **Mailgun**
Similar a SendGrid pero con diferentes endpoints.

## 📊 Estructura de Firestore

```
password_reset_codes/
  {email}/
    code: "1234"
    email: "user@example.com"
    expiresAt: Timestamp
    createdAt: Timestamp
    verified: false

password_change_requests/
  {requestId}/
    email: "user@example.com"
    newPasswordHash: "hash..."
    timestamp: Timestamp
    status: "pending" | "completed" | "failed"
```

## 🔒 Seguridad

### **Riesgos Actuales (Desarrollo)**
- Códigos visibles en debug console (OK para dev)
- No rate limiting (cualquiera puede generar códigos)
- Contraseñas no se almacenan cifradas en Firestore

### **Recomendaciones para Producción**
1. ✅ Limitar intentos de generación de código (max 3 por hora)
2. ✅ Implementar CAPTCHA en Step 1
3. ✅ Nunca guardar contraseñas en Firestore (usar solo Admin SDK)
4. ✅ Logs de auditoría para cambios de contraseña
5. ✅ Notificación por email cuando se cambia la contraseña

## 📝 Checklist de Producción

- [ ] Cloud Functions desplegadas
- [ ] Servicio de email configurado (SendGrid/Mailgun)
- [ ] Reglas de Firestore actualizadas
- [ ] Rate limiting implementado
- [ ] CAPTCHA en formularios
- [ ] Logs y monitoreo configurados
- [ ] Tests de integración escritos
- [ ] Documentación de usuario final

## 🆘 Solución de Problemas

### **"No existe una cuenta con este correo"**
- El email debe existir en Firebase Auth
- Crea una cuenta primero con registro

### **"El código ha expirado"**
- Los códigos expiran en 10 minutos
- Solicita un nuevo código

### **"Código incorrecto"**
- Verifica que ingresaste exactamente lo que muestra la consola
- Los códigos son case-sensitive (aunque solo son números)

### **"Firebase no está listo"**
- Espera unos segundos después de abrir la app
- Verifica que `google-services.json` esté configurado

---

**Última actualización**: 28 de febrero de 2026  
**Versión**: 1.0.0 - Modo Desarrollo
