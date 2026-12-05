# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Idioma

Responder, comentar código, escribir commits y textos de UI **siempre en español**, salvo que el usuario pida otro idioma explícitamente.

## Qué es

App Flutter (Android; iOS sin distribuir) para conductores de visitas de cobranza domiciliaria (D2D) del cliente Buro Jurídico. El conductor acepta entregas, navega una ruta, registra la visita (QR, foto, resultado) y se genera un pago. Backend: Firebase (Auth, Firestore, Storage, Cloud Functions en `functions/`).

El **panel web** (Laravel + Filament) vive en `../quick_message_web` y comparte la misma base Firestore: importa entregas desde Excel, las asigna, muestra "Rutas en vivo" y reportes. Tratarlo como **solo lectura** salvo autorización explícita: un push a su rama `desarrollo` se despliega solo a producción (Coolify). Sus hallazgos pendientes están en `docs/HALLAZGOS_PANEL_WEB.md`.

## Entornos Firebase (crítico)

| | Proyecto | Base Firestore |
|---|---|---|
| Producción | `quick-message-dc139` (alias `prod`) | **nombrada `default`** (sin paréntesis) |
| Desarrollo | `app-d2d-qm` (alias `dev`, por defecto en `.firebaserc`) | `(default)` |

- `android/app/google-services.json` apunta a **producción**; `ios/Runner/GoogleService-Info.plist` sigue en `app-d2d-qm`. No hay flavors.
- En Dart, usar siempre `FirestoreClient.instance` (`lib/utils/firestore_client.dart`), nunca `FirebaseFirestore.instance` (apuntaría a `(default)`).
- En Functions, `getFirestore(process.env.FIRESTORE_DATABASE_ID)`; el valor por proyecto está en `functions/.env.<projectId>`. Los triggers de Firestore deben declarar `database`.
- Firestore y Functions de producción también los usa el panel: desplegar siempre con `--project prod` y **solo las funciones nombradas** (`--only functions:a,functions:b`); ambos repos usan el codebase `default` y un deploy completo intentaría borrar las funciones del otro.

## Comandos

```bash
flutter pub get
flutter analyze                         # debe quedar en "No issues found!"
flutter run -d <id>                     # debug: incluye el simulador de navegación (kDebugMode)
scripts/build_release.sh                # APK release por ABI, ofuscado, verifica firma y sube símbolos a Crashlytics
SUBIR_SIMBOLOS=0 scripts/build_release.sh   # igual, sin subir símbolos (pruebas)

cd functions && npm test                # pruebas de la planeación de rutas (node --test)
node --test --test-name-pattern="huella" functions/planificacion.test.js   # una sola prueba

firebase deploy --only functions:planificarRuta --project prod
firebase deploy --only firestore:rules --project prod          # firebase.json apunta a la base "default"
firebase deploy --only firestore:rules --project prod --dry-run   # solo compila
```

- No hay pruebas de Flutter (`test/` no existe).
- `scripts/deploy_functions.sh` está **obsoleto** (sin `--project`, nombres de funciones viejos): no usarlo.
- Release: subir `version:` en `pubspec.yaml` antes de cada entrega. Firma con `android/key.properties` + `~/keys/quick_message/quickmessage.jks` (SHA-1 `78:3C:26:50:…`); si falta `key.properties`, el build firma con la llave de debug. Guardar `build/symbols/<versión>` (se borra con `flutter clean`). Ver `scripts/README.md`.
- Reglas de Firestore: probarlas con el emulador (requiere JDK ≥ 21) antes de publicarlas; cualquier escritura nueva de la app necesita su regla.

## Arquitectura

**Estado:** `Provider` + `ChangeNotifier` (`AuthProvider`, `DeliveryProvider`, `FaqProvider`), creados en `main.dart`. Los providers instancian sus servicios (`lib/services/`); no hay inyección de dependencias. Router `go_router` en `lib/config/routes.dart` con `refreshListenable: authProvider`.

**Listeners de Firestore:** `DeliveryProvider._listen(key, ...)` guarda una suscripción por tipo y conductor y la reutiliza (cambiar de pestaña no relee). `resetForSignOut()` las cancela todas; debe llamarse **antes** de `signOut()`, porque con las reglas cerradas un listener vivo sin sesión falla con `PERMISSION_DENIED`.

**Ciclo de una entrega** (`deliveries.status`): `disponible` → `pendiente` (el conductor la acepta, o el panel la asigna) → `enRuta` (al iniciar la ruta) → `entregada` (con `completion`). `firestore.rules` impone cada transición y los campos exactos que puede tocar (`affectedKeys().hasOnly`). La app trabaja en inglés en Firestore (`debtorName`, `status`…); el panel traduce en `MapeadorEntregaFirestore`.

**Planeación de rutas (servidor, desde 1.0.3)** — detalle en `docs/PLANEACION_RUTAS.md`:
1. "Iniciar navegación" → `DeliveryProvider.planRoute()` reutiliza el plan vigente si sus paradas restantes siguen pendientes (comprobación local, sin lecturas); si no, llama a la callable `planificarRuta`.
2. `planificarRuta` (`functions/index.js` + lógica pura en `functions/planificacion.js`): elige hasta `config/operacion.maxParadasPorRuta` (40), ordena con vecino más cercano + 2-opt, pide el trazo a la Routes API en bloques de 10 intermedias y guarda todo en un lote en `driver_routes` (`version: 2`, `paradas`, `trazos`) + `routeId`/`routeOrder` en las entregas.
3. El mapa dibuja `trazos` del plan (0 llamadas a Google). `ActiveTrackingScreen` navega **una parada a la vez** con `setDestinations` (el Navigation SDK admite máx. 25 por llamada). Al terminar cada entrega se persiste `currentDeliveryIndex` y se carga la siguiente.
- El panel lee `driver_routes` (`deliveryIds`, `status == 'active'`, `currentDeliveryIndex`) y `routeOrder`: no renombrar esos campos.

**Seguimiento en vivo:** `TrackingService` escribe `driver_tracking/{uid}` como máximo cada 5 s (`status` `en_route`/`arrived`, `lastUpdated` en UTC). El panel lo consulta cada 5 s.

**Recuperar contraseña:** callables `sendPasswordResetCode` → `verifyPasswordResetCode` (devuelve `resetToken`) → `confirmPasswordReset`. Código y token con hash, límites de envíos e intentos; la app nunca lee `password_reset_codes`. Los errores de negocio traen `details.reason`; sin `reason` es error de infraestructura y no debe mostrarse como "correo no registrado". Secretos `EMAIL_USER`/`EMAIL_PASSWORD` en Secret Manager.

**Maps:** la clave Android está en `AndroidManifest.xml` y `FirebaseConfig.googleMapsAndroidApiKey` (es la clave Firebase Android de `quick-message-dc139`). Las llamadas HTTP a Google (`GoogleMapsService`) agregan `X-Android-Package`/`X-Android-Cert` leídos de la firma real del APK (`lib/utils/android_signature.dart` + `MainActivity.kt`).

## Convenciones

- Diseño Figma `Ii1oCgvcoDwRIYw28WYiD4`, tamaño base 393×852 con `flutter_screenutil` (`.w`, `.h`, `.sp`); colores `AppColors`, espaciado `AppSpacing`, texto `AppTextStyles`/`AppTextStylesResponsive`. App bloqueada en vertical.
- Los textos fijos que vienen de Figma (p. ej. "Revisión del contrato de trabajo" en las tarjetas de "Deudor") son intencionales: no reemplazarlos por datos sin preguntar.
- `debugPrint` se silencia en release (`main.dart`); no usar `print`.
- Commits: `Tipo (Módulo): descripción` en español (`Fixed`, `Added`, `Changed`, `Reverted`). Rama de trabajo: `desarrollo`.

## Decisiones abiertas (no cambiar sin el usuario)

- **Pagos:** la app crea `payments` al completar (monto = `payment` de la entrega, $10 fijo del importador). Las reglas impiden inflar el monto, no los duplicados. El cliente no ha definido la tarifa: no mover a servidor ni cambiar montos.
- **App Check:** se activará al publicar en Play Store; mientras tanto la app se distribuye como APK y las Functions registran advertencias de App Check (esperado).
- **Clave de Maps:** pendiente restringirla a la app (SHA-1 de release y de debug) cuando todos los conductores tengan ≥ 1.0.1.
- **Reglas de `driver_routes`:** cuando todos tengan ≥ 1.0.3, prohibir que la app las cree.
- Las preguntas frecuentes de `faqs` son de ejemplo; el usuario cambiará su contenido.
