# ✅ Checklist de Configuración - Quick Message D2D

## 🔥 Firebase Setup

### 1. Crear proyecto Firebase
- [ ] Ir a [Firebase Console](https://console.firebase.google.com/)
- [ ] Crear nuevo proyecto o seleccionar existente
- [ ] Nombre: `quick-message-d2d` (o el que prefieras)

### 2. Configurar aplicaciones
- [ ] Agregar app Android
  - [ ] Package name: `com.example.quick_message`
  - [ ] Descargar `google-services.json`
  - [ ] Colocar en: `android/app/google-services.json`
  
- [ ] Agregar app iOS
  - [ ] Bundle ID: `com.example.quickMessage`
  - [ ] Descargar `GoogleService-Info.plist`
  - [ ] Colocar en: `ios/Runner/GoogleService-Info.plist`

### 3. Habilitar servicios Firebase

#### Authentication
- [ ] Ir a Authentication → Sign-in method
- [ ] Habilitar "Email/Password"
- [ ] Guardar

#### Firestore Database
- [ ] Ir a Firestore Database
- [ ] Crear base de datos
- [ ] Modo: Producción
- [ ] Ubicación: us-central (o la más cercana)
- [ ] Agregar las reglas o despliegalo con el comando `firebase firestore:rules --deploy`

#### Firestore - Crear colecciones
- [ ] Crear colección `users` (vacía por ahora)
- [ ] Crear colección `deliveries`
  - [ ] Agregar 3-5 documentos de ejemplo (usar `FIRESTORE_SETUP.js`)
- [ ] Crear colección `payments` (vacía por ahora)

#### Firestore - Crear índices
- [ ] Ir a Índices
- [ ] Los índices se crearán automáticamente cuando ejecutes queries
- [ ] O crearlos manualmente (ver `FIRESTORE_SETUP.js`)

#### Storage
- [ ] Ir a Storage
- [ ] Comenzar
- [ ] Modo: Producción
- [ ] Ubicación: la misma que Firestore
- [ ] Agregar las reglas o despliegalo con el comando `firebase storage:rules --deploy`
- [ ] Crear carpetas (se crean automáticamente al subir archivos):
  - avatars/
  - documents/
  - signatures/
  - delivery_evidence/

---

## 🗺️ Google Maps Setup

### 1. Crear proyecto en Google Cloud
- [ ] Ir a [Google Cloud Console](https://console.cloud.google.com/)
- [ ] Crear nuevo proyecto o usar existente
- [ ] Nombre: `quick-message-d2d`

### 2. Habilitar APIs
- [ ] Ir a "APIs y servicios" → "Biblioteca"
- [ ] Buscar y habilitar:
  - [ ] Maps SDK for Android
  - [ ] Maps SDK for iOS
  - [ ] Directions API
  - [ ] Geocoding API
  - [ ] Places API (opcional)

### 3. Crear API Key
- [ ] Ir a "Credenciales"
- [ ] "Crear credenciales" → "Clave de API"
- [ ] Copiar la API Key generada

### 4. Configurar restricciones (Recomendado para producción)

#### Restricción de aplicación
- **Android**:
  - [ ] Agregar restricción de aplicaciones Android
  - [ ] Package name: `com.example.quick_message`
  - [ ] Obtener SHA-1: `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`
  
- **iOS**:
  - [ ] Agregar restricción de aplicaciones iOS
  - [ ] Bundle ID: `com.example.quickMessage`

#### Restricción de API
- [ ] Restringir key solo a las APIs habilitadas arriba

### 5. Agregar API Key al proyecto
- [ ] Android: Editar `android/app/src/main/AndroidManifest.xml`
  - Reemplazar `YOUR_GOOGLE_MAPS_API_KEY_HERE` con tu API Key
  
- [ ] iOS: Editar `ios/Runner/AppDelegate.swift`
  - Agregar línea: `GMSServices.provideAPIKey("TU_API_KEY")`
  - Ver ejemplo en `SETUP_GUIDE.md`

---

## 🎨 Assets y Recursos

### 1. Fuentes Manrope
- [ ] Ir a [Google Fonts - Manrope](https://fonts.google.com/specimen/Manrope)
- [ ] Descargar la familia completa
- [ ] Extraer archivos .ttf:
  - [ ] `Manrope-Light.ttf` (weight 300)
  - [ ] `Manrope-Regular.ttf` (weight 400)
  - [ ] `Manrope-Bold.ttf` (weight 700)
- [ ] Copiar a: `assets/fonts/`

### 2. Logo de la aplicación
- [ ] Descargar logo desde Figma
- [ ] Guardar como: `assets/images/logo.png`
- [ ] Tamaño recomendado: 269x179 px

### 3. Iconos de la app (Opcional)
- [ ] Usar [Flutter Launcher Icons](https://pub.dev/packages/flutter_launcher_icons)
- [ ] O reemplazar manualmente:
  - Android: `android/app/src/main/res/mipmap-*/ic_launcher.png`
  - iOS: `ios/Runner/Assets.xcassets/AppIcon.appiconset/`

---

## 📱 Configuración de dispositivos

### Android
- [ ] Conectar dispositivo o iniciar emulador
- [ ] Verificar: `flutter devices`
- [ ] Habilitar modo desarrollador en dispositivo
- [ ] Habilitar depuración USB

### iOS (Solo macOS)
- [ ] Abrir Xcode: `open ios/Runner.xcworkspace`
- [ ] Configurar equipo de desarrollo (Signing)
- [ ] Conectar dispositivo o iniciar simulador
- [ ] Verificar: `flutter devices`

### Permisos en tiempo real
- [ ] Al ejecutar la app por primera vez:
  - [ ] Aceptar permisos de ubicación
  - [ ] Aceptar permisos de cámara
  - [ ] Aceptar permisos de almacenamiento

---

## 🚀 Compilar y Ejecutar

### Verificar instalación
```bash
cd /var/www/html/quick_message
flutter doctor -v
flutter pub get
```

### Ejecutar en modo debug
```bash
# Ver dispositivos disponibles
flutter devices

# Ejecutar
flutter run

# O especificar dispositivo
flutter run -d <device-id>
```

### Solución de problemas comunes
```bash
# Limpiar build
flutter clean
flutter pub get

# iOS: Reinstalar pods
cd ios
pod deintegrate
pod install
cd ..

# Android: Sincronizar Gradle
flutter build apk --debug
```

---

## 🧪 Probar funcionalidades

### 1. Registro de usuario
- [ ] Abrir app → "Registrate"
- [ ] Completar los 5 pasos
- [ ] Verificar que el usuario se crea en Firebase Authentication
- [ ] Verificar que el documento se crea en Firestore `users/{userId}`
- [ ] Verificar que las imágenes se suben a Storage

### 2. Login
- [ ] Cerrar sesión
- [ ] Login con las credenciales creadas
- [ ] Verificar navegación a home

### 3. Mapa y entregas
- [ ] Ver mapa centrado en ubicación actual
- [ ] Ver markers de entregas disponibles
- [ ] Seleccionar marker → ver bottomsheet
- [ ] Aceptar entrega
- [ ] Verificar en Firestore que el estado cambió a "asignada"

### 4. Navegación y completar entrega
- [ ] Desde el mapa, navegar a entrega asignada
- [ ] Ver ruta en el mapa
- [ ] Completar entrega:
  - [ ] Llenar formulario
  - [ ] Escanear QR (o saltar)
  - [ ] Tomar foto evidencia
  - [ ] Finalizar visita
- [ ] Verificar en Firestore que el estado cambió a "entregada"
- [ ] Verificar que se creó un pago en `payments`

### 5. Historial de pagos
- [ ] Ir a Menú → Historial de Pagos
- [ ] Ver entregas completadas con montos

---

## 📝 Notas finales

### Datos de prueba
- Usa los ejemplos en `FIRESTORE_SETUP.js` para crear entregas de prueba
- Cambia las coordenadas para que estén cerca de tu ubicación actual
- Puedes obtener coordenadas desde [Google Maps](https://maps.google.com)

### Seguridad
- Las reglas de Firestore actuales son para desarrollo
- Antes de producción, revisar y endurecer reglas
- Nunca exponer API Keys en repositorios públicos

### Próximos pasos
- Configurar CI/CD
- Agregar pruebas unitarias
- Implementar notificaciones push
- Integrar API de pagos del admin
- Implementar OCR para documentos (v2)

---

## ✅ Checklist completado

Una vez que hayas marcado todos los items:

```bash
flutter run --release
```

¡Tu aplicación está lista para usar! 🎉

---

**¿Problemas?** Consulta `SETUP_GUIDE.md` o contacta a soporte@quickmessage.com
