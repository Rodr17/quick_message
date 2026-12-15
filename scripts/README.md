# Scripts de Quick Message

Este directorio contiene scripts útiles para el desarrollo y mantenimiento de la aplicación.

## 🚀 Build de release (APK para conductores)

**Archivo:** `build_release.sh`

Genera los APK firmados, ofuscados y separados por arquitectura, verifica la firma
y sube los símbolos a Crashlytics.

### Uso:
```bash
scripts/build_release.sh                 # build + verificación + símbolos a Crashlytics
SUBIR_SIMBOLOS=0 scripts/build_release.sh   # sin subir símbolos (pruebas locales)
```

### Requisitos:
- `android/key.properties` con la llave de release (`quickmessage.jks`); Git lo ignora.
- Subir `version:` en `pubspec.yaml` antes de cada entrega, solo la semántica (p. ej. `1.2.0` → `1.2.1`). El build lo calcula `scripts/version.sh`.
- Sesión de Firebase CLI con acceso a `quick-message-dc139`.

### Resultado (`build/app/outputs/flutter-apk/`):
- `QuickMessage-v<versión>-arm64-v8a.apk`: casi todos los teléfonos.
- `QuickMessage-v<versión>-armeabi-v7a.apk`: teléfonos viejos de 32 bits.

Respalda `build/symbols/<versión>` junto con el keystore: sin ellos los errores de esa
versión no se pueden leer.

## 📦 Descargar Íconos desde Iconify

**Archivo:** `download_icons.dart`

Descarga íconos SVG desde la API de Iconify para usar en la aplicación.

### Uso:
```bash
dart scripts/download_icons.dart
```

### Configuración:
Edita el archivo y agrega los íconos que necesites en la lista `icons`:
```dart
final icons = [
  'rivet-icons:map-pin-solid',
  'material-symbols:groups',
  'fluent-color:edit-16',
  // Agrega más íconos aquí
];
```

Los íconos se guardan en `assets/icons/steps/` por defecto.

---

## 🔥 Subir Datos de Prueba a Firestore

**Archivo:** `upload_test_data.dart`

Sube automáticamente datos de prueba de entregas a Firestore.

### Uso:

1. **Asegúrate de tener Firebase configurado:**
   ```bash
   flutter pub get
   flutterfire configure
   ```

2. **Actualiza las reglas de Firestore** para permitir escritura:
   - Ve a Firebase Console → Firestore Database → Reglas
   - Copia las reglas del archivo `FIRESTORE_SETUP.js`
   - Publica las reglas

3. **Ejecuta el script:**
   ```bash
   # IMPORTANTE: Debes estar autenticado en Firebase
   # El script requiere autenticación para escribir en Firestore
   
   # Opción 1: Ejecutar desde la app (recomendado)
   # - Inicia sesión en la app primero
   # - Luego ejecuta el script mientras la sesión está activa
   
   # Opción 2: Usar Firebase Admin (requiere configuración adicional)
   dart scripts/upload_test_data.dart
   ```

4. **Ejecutar desde la aplicación (Alternativa recomendada):**
   
   Si tienes problemas con la autenticación desde el script, puedes ejecutar la subida desde dentro de la app:

   a. Crea un botón temporal en alguna pantalla (ej: ProfileScreen):
   ```dart
   ElevatedButton(
     onPressed: () async {
       await _uploadTestData();
     },
     child: Text('Subir datos de prueba'),
   )
   ```

   b. Implementa la función:
   ```dart
   Future<void> _uploadTestData() async {
     // Copia el código de upload_test_data.dart aquí
   }
   ```

   c. Inicia sesión en la app y presiona el botón

### Datos que se subirán:

El script sube **8 entregas de prueba** con diferentes ubicaciones en México:
- Ciudad de México (2 entregas - alta y media prioridad)
- Guadalajara (1 entrega - media prioridad)
- Monterrey (1 entrega - baja prioridad)
- Puebla (1 entrega - alta prioridad)
- Querétaro (1 entrega - media prioridad)
- Toluca (1 entrega - alta prioridad)
- Cuernavaca (1 entrega - media prioridad)
- León (1 entrega - baja prioridad)

Cada entrega incluye:
- Nombre del deudor
- Dirección completa
- Coordenadas (latitud/longitud)
- Prioridad (alta/media/baja)
- Estado inicial: "disponible"
- Código QR único

### Verificar los datos:

Después de ejecutar el script, verifica en Firebase Console:
```
https://console.firebase.google.com/project/[tu-proyecto]/firestore/data/deliveries
```

### Solución de problemas:

**Error: "Permission denied"**
- Verifica que las reglas de Firestore permitan `create` en la colección `deliveries`
- Asegúrate de estar autenticado (ejecutar desde la app después de login)

**Error: "Firebase not initialized"**
- Ejecuta `flutterfire configure` para configurar Firebase
- Verifica que existe el archivo `lib/firebase_options.dart`

**Error: "No internet connection"**
- Verifica tu conexión a internet
- Revisa que no haya firewall bloqueando Firebase

---

## 📝 Notas Importantes

### Autenticación requerida
Los scripts que interactúan con Firebase requieren autenticación. Para desarrollo, la forma más fácil es:

1. **Para upload_test_data.dart**: Ejecutar el código desde dentro de la app después de hacer login
2. **Para download_icons.dart**: No requiere autenticación, usa API pública

### Reglas de Firestore

Las reglas en `FIRESTORE_SETUP.js` están configuradas para desarrollo. En producción:
- Restringe `create` en `deliveries` solo a usuarios con rol de admin
- Implementa validación de datos con `request.resource.data`
- Agrega rate limiting y protección contra spam

### Índices de Firestore

Firebase sugerirá crear índices cuando ejecutes queries. También puedes crearlos manualmente siguiendo las instrucciones en `FIRESTORE_SETUP.js`.

---

## 🔧 Agregar más scripts

Para agregar nuevos scripts:

1. Crea un archivo `.dart` en este directorio
2. Usa `dart:developer` para logging (no `print`)
3. Documenta el script en este README
4. Maneja errores apropiadamente con try-catch

Ejemplo:
```dart
import 'dart:developer' as developer;

void main() async {
  try {
    developer.log('🚀 Iniciando script...');
    // Tu código aquí
    developer.log('✅ Completado!');
  } catch (e) {
    developer.log('❌ Error: $e');
  }
}
```
