# Quick Message Collections D2D

Aplicación móvil Flutter para conductores que realizan visitas de cobranza domiciliaria (Door-to-Door).

## 🚀 Características

- ✅ **Autenticación**: Login y registro con Firebase Auth
- ✅ **Registro multi-paso**: 5 pasos con validaciones completas
  - Paso 1: Cuenta (email, contraseña)
  - Paso 2: Perfil (avatar, nombre, teléfono, género, fecha nacimiento)
  - Paso 3: Documentos (INE, CURP, RFC, REPUVE, comprobante)
  - Paso 4: Tarjeta bancaria con firma digital
  - Paso 5: Términos y condiciones
- ✅ **Mapa interactivo**: Visualización de entregas disponibles con Google Maps
- ✅ **Asignación de entregas**: Sistema manual de aceptación de entregas
- ✅ **Navegación GPS**: Ruta en tiempo real hacia el destino
- ✅ **Completar entregas**: Formulario con escaneo QR, captura de foto y datos
- ✅ **Historial de pagos**: Registro de entregas completadas
- ✅ **Navegación bottom**: 5 secciones principales

## 📋 Requisitos previos

- Flutter SDK 3.9.2 o superior
- Dart SDK 3.9.2 o superior
- Android Studio / Xcode
- Cuenta de Firebase
- Google Maps API Key

## 🛠️ Configuración

### 1. Clonar y preparar el proyecto

```bash
cd /var/www/html/quick_message
flutter pub get
```

### 2. Configurar Firebase

1. Ve a [Firebase Console](https://console.firebase.google.com/)
2. Crea un nuevo proyecto o usa uno existente
3. Agrega una app Android e iOS
4. Descarga los archivos de configuración:
   - Android: `google-services.json` → coloca en `android/app/`
   - iOS: `GoogleService-Info.plist` → coloca en `ios/Runner/`

5. En Firebase Console, habilita:
   - **Authentication** → Email/Password
   - **Firestore Database** → Crear base de datos en modo producción
   - **Storage** → Crear bucket de almacenamiento

6. Crea las siguientes colecciones en Firestore:
   - `users`
   - `deliveries`
   - `payments`

7. Reglas de seguridad de Firestore (temporal para desarrollo):

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### 3. Configurar Google Maps

1. Ve a [Google Cloud Console](https://console.cloud.google.com/)
2. Habilita las siguientes APIs:
   - Maps SDK for Android
   - Maps SDK for iOS
   - Directions API
   - Geocoding API

3. Crea una API Key (o usa una existente)

4. **Android**: Edita `android/app/src/main/AndroidManifest.xml`

```xml
<application ...>
    <!-- Antes de </application> -->
    <meta-data
        android:name="com.google.android.geo.API_KEY"
        android:value="TU_GOOGLE_MAPS_API_KEY_AQUI"/>
</application>
```

5. **iOS**: Edita `ios/Runner/AppDelegate.swift`

```swift
import UIKit
import Flutter
import GoogleMaps  // Agregar esta línea

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("TU_GOOGLE_MAPS_API_KEY_AQUI")  // Agregar esta línea
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
```

6. Edita `ios/Podfile` (descomenta y asegúrate de tener):

```ruby
platform :ios, '13.0'
```

### 4. Configurar permisos

**Android** (`android/app/src/main/AndroidManifest.xml`):

```xml
<manifest ...>
    <!-- Antes de <application> -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE"/>
    
    <application ...>
    </application>
</manifest>
```

**iOS** (`ios/Runner/Info.plist`):

```xml
<dict>
    <!-- Agregar estas claves -->
    <key>NSCameraUsageDescription</key>
    <string>Necesitamos acceso a la cámara para tomar fotos de evidencia</string>
    
    <key>NSPhotoLibraryUsageDescription</key>
    <string>Necesitamos acceso a la galería para seleccionar imágenes</string>
    
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>Necesitamos tu ubicación para mostrar entregas cercanas</string>
    
    <key>NSLocationAlwaysUsageDescription</key>
    <string>Necesitamos tu ubicación para rastrear la ruta</string>
    
    <key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
    <string>Necesitamos tu ubicación para funcionalidad del mapa</string>
</dict>
```

### 5. Agregar fuentes Manrope

1. Descarga Manrope desde [Google Fonts](https://fonts.google.com/specimen/Manrope)
2. Extrae los archivos `.ttf` con weights 300, 400 y 700
3. Coloca los archivos en `assets/fonts/`:
   - `Manrope-Light.ttf` (weight 300)
   - `Manrope-Regular.ttf` (weight 400)
   - `Manrope-Bold.ttf` (weight 700)

### 6. Agregar logo

1. Descarga el logo del diseño de Figma
2. Guárdalo como `logo.png` en `assets/images/`

## 🏃‍♂️ Ejecutar la aplicación

```bash
# Verificar dispositivos
flutter devices

# Ejecutar en Android
flutter run

# Ejecutar en iOS
flutter run

# Generar APK
flutter build apk --release

# Generar IPA
flutter build ios --release
```

## 📱 Estructura del proyecto

```
lib/
├── config/
│   ├── theme.dart              # Sistema de diseño y colores
│   ├── routes.dart             # Rutas con go_router
│   └── firebase_config.dart    # Configuración Firebase
├── models/
│   ├── user.dart               # Modelo de usuario
│   ├── delivery.dart           # Modelo de entrega
│   └── payment.dart            # Modelo de pago
├── services/
│   ├── auth_service.dart       # Servicio de autenticación
│   ├── firestore_service.dart  # Servicio Firestore
│   ├── storage_service.dart    # Servicio Firebase Storage
│   └── location_service.dart   # Servicio de ubicación GPS
├── providers/
│   ├── auth_provider.dart      # Provider de autenticación
│   └── delivery_provider.dart  # Provider de entregas
├── screens/
│   ├── auth/
│   │   ├── login_screen.dart
│   │   └── register/
│   │       ├── register_flow_screen.dart
│   │       └── steps/          # 5 pasos del registro
│   ├── home/
│   │   └── home_screen.dart    # Pantalla principal con bottom nav
│   ├── map/
│   │   └── map_screen.dart     # Mapa con entregas
│   ├── delivery/
│   │   ├── active_delivery_screen.dart
│   │   └── delivery_completion_screen.dart
│   ├── payments/
│   │   └── payment_history_screen.dart
│   └── ...
└── widgets/
    └── common/
        ├── custom_button.dart
        ├── custom_input_field.dart
        └── loading_overlay.dart
```

## 🔧 Próximos pasos

### Configuración pendiente:

1. ✅ Código completado
2. ⏳ **Configurar Firebase** (descargar archivos de configuración)
3. ⏳ **Configurar Google Maps API Keys**
4. ⏳ **Agregar fuentes Manrope**
5. ⏳ **Agregar logo**
6. ⏳ **Probar en dispositivo real**

### Funcionalidades futuras:

- OCR para validación automática de documentos (v2)
- Sistema de notificaciones push
- Chat en tiempo real conductor-soporte
- Reportes y estadísticas del conductor
- Integración completa con API de pagos del admin
- Modo offline con sincronización

## 🐛 Solución de problemas

### Error: "Google Maps no se muestra"
- Verifica que la API Key esté correctamente configurada
- Asegúrate de haber habilitado Maps SDK en Google Cloud Console
- Revisa que el dispositivo tenga servicios de Google Play (Android)

### Error: "Permission denied" en ubicación/cámara
- Verifica que los permisos estén declarados en AndroidManifest.xml / Info.plist
- Asegúrate de que el usuario haya aceptado los permisos en tiempo de ejecución

### Error al compilar para iOS
- Ejecuta `cd ios && pod install && cd ..`
- Si persiste: `cd ios && pod deintegrate && pod install && cd ..`

## 📞 Contacto

Para soporte o preguntas: soporte@quickmessage.com

---

**© 2025 Quick Message Collection D2D. Todos los derechos reservados.**
