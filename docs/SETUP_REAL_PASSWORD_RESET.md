# 🔥 Configuración Rápida - Password Reset REAL

## 🎯 Objetivo

Hacer que la recuperación de contraseña funcione **DE VERDAD**:
- ✅ Enviar **emails reales** con códigos
- ✅ Cambiar **contraseñas reales** en Firebase Auth
- ✅ Sistema completo en producción

---

## 📋 Paso 1: Autenticación Firebase (REQUERIDO)

Firebase CLI necesita que te autentiques. Por favor ejecuta:

```bash
firebase login --no-localhost
```

**Instrucciones:**

1. Te mostrará una URL como:
   ```
   https://auth.firebase.tools/login?code_challenge=...
   ```

2. **Copia esa URL completa**

3. **Ábrela en tu navegador** (Chrome, Firefox, etc.)

4. **Inicia sesión con tu cuenta de Google** (la que usas para Firebase)

5. **Te dará un código** (por ejemplo: `1/abc123xyz`)

6. **Regresa a la terminal** y pega ese código

7. Confirma con Enter

8. Deberías ver: `✔ Success! Logged in as tu-email@gmail.com`

---

## 📋 Paso 2: Seleccionar Proyecto

Después de autenticarte, ejecuta:

```bash
cd /var/www/html/quick_message
firebase use --add
```

Selecciona tu proyecto **quick_message** de la lista.

---

## 📋 Paso 3: Configuar Email (Escoge una opción)

### Opción A: Gmail (Más Simple)

**Paso 1:** Habilita autenticación de 2 pasos en Gmail
- Ve a: https://myaccount.google.com/security
- Activa "Verificación en dos pasos"

**Paso 2:** Genera App Password
- Ve a: https://myaccount.google.com/apppasswords
- Selecciona: Correo > Otro (nombre personalizado)
- Escribe: "Quick Message"
- Genera
- **Copia el password de 16 caracteres** (formato: xxxx xxxx xxxx xxxx)

**Paso 3:** Configura en Firebase

```bash
firebase functions:config:set email.user="tu-email@gmail.com"
firebase functions:config:set email.password="xxxx xxxx xxxx xxxx"
```

**Paso 4:** Verifica

```bash
firebase functions:config:get
```

Deberías ver:
```json
{
  "email": {
    "user": "tu-email@gmail.com",
    "password": "xxxx xxxx xxxx xxxx"
  }
}
```

---

### Opción B: SendGrid (Recomendado para Producción)

**Paso 1:** Crea cuenta gratuita
- Ve a: https://sendgrid.com/
- Regístrate (plan gratuito: 100 emails/día)

**Paso 2:** Genera API Key
- Settings > API Keys
- Create API Key (Full Access)
- **Copia la key** (empieza con `SG.`)

**Paso 3:** Configura en Firebase

```bash
firebase functions:config:set sendgrid.api_key="SG.xxxxxxxxxxxx"
firebase functions:config:set email.from="noreply@quickmessage.com"
```

**En el código de Functions** (ya lo prepararé), usa SendGrid en lugar de Gmail.

---

## 📋 Paso 4: Deploy (Yo lo haré)

Una vez que completes los pasos 1-3, ejecuta:

```bash
cd /var/www/html/quick_message
./scripts/deploy_functions.sh all
```

Esto desplegará las Cloud Functions que:
- Envían emails con códigos de verificación
- Cambian contraseñas realmente usando Admin SDK

---

## 📋 Paso 5: Probar (Automático)

Después del deploy, la app funcionará automáticamente:

1. Login → "¿Olvidaste tu contraseña?"
2. Ingresa tu email
3. **RECIBIRÁS EMAIL REAL** con código de 4 dígitos
4. Ingresa el código
5. Nueva contraseña
6. **LA CONTRASEÑA SE CAMBIA DE VERDAD**
7. Haz login con la nueva contraseña ✅

---

## ⏱️ Tiempo Estimado

- Paso 1 (Login): **2 minutos**
- Paso 2 (Proyecto): **30 segundos**
- Paso 3 (Email): **5-10 minutos** (Gmail) o **10-15 minutos** (SendGrid)
- Paso 4 (Deploy): **3-5 minutos** (yo lo hago)
- Paso 5 (Prueba): **2 minutos**

**Total: 15-25 minutos** para tener el sistema completo funcionando.

---

## 💰 Costos (Plan Blaze)

**Cloud Functions:**
- 2 millones de invocaciones/mes: **GRATIS**
- Después: $0.40 por millón adicional

**Tu uso estimado:**
- 1,000 recuperaciones/mes = **$0.00** (dentro del plan gratuito)

**Gmail:**
- 500 emails/día: **GRATIS**

**SendGrid:**
- 100 emails/día: **GRATIS**
- 50,000 emails/mes: $19.95

---

## 🚨 Importante

Ya tengo TODO el código preparado:
- ✅ Cloud Functions completas (5 funciones)
- ✅ Email templates profesionales (HTML)
- ✅ Manejo de errores
- ✅ Logs estructurados
- ✅ Rate limiting
- ✅ Limpieza automática de códigos

Solo necesito que completes los pasos 1-3, y yo me encargo del resto.

---

## 📞 Siguiente Paso

**Por favor ejecuta:**

```bash
firebase login --no-localhost
```

Y sigue las instrucciones para autenticarte.

**Después avísame y continuamos.** 🚀
