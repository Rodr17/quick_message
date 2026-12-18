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

- Android tiene flavors `prod` (paquete `com.burojuridico.quickmessage`, el que tienen los conductores) y `dev` (`com.burojuridico.quickmessage.dev`, se instala junto a prod). Cada uno trae `android/app/src/<flavor>/google-services.json`; Gradle toma de ahí la clave de Maps (`manifestPlaceholders`), no está escrita en el Manifest.
- Valores por entorno en `config/<entorno>.json`, leídos con `--dart-define-from-file` en `lib/config/app_env.dart` (por defecto, producción).
- iOS no tiene flavors y `ios/Runner/GoogleService-Info.plist` sigue en `app-d2d-qm` (producción no tiene app iOS registrada).
- En Dart no se usa Firestore directamente: el acceso está en los repositorios de `lib/data/`, que usan `FirestoreClient.instance` (`lib/utils/firestore_client.dart`). Nunca `FirebaseFirestore.instance` (apuntaría a `(default)`).
- En Functions, `getFirestore(process.env.FIRESTORE_DATABASE_ID)`; el valor por proyecto está en `functions/.env.<projectId>`. Los triggers de Firestore deben declarar `database`.
- Firestore y Functions de producción también los usa el panel: desplegar siempre con `--project prod` y **solo las funciones nombradas** (`--only functions:a,functions:b`); ambos repos usan el codebase `default` y un deploy completo intentaría borrar las funciones del otro.

## Comandos

```bash
flutter pub get
flutter analyze                         # debe quedar en "No issues found!"
flutter test                            # pruebas de modelos y repositorios (fake_cloud_firestore)
flutter test test/data/repositories_test.dart --plain-name "rechaza"   # una prueba
flutter run -d <id> --flavor prod --dart-define-from-file=config/prod.json   # debug con el simulador de navegación
flutter run -d <id> --flavor dev  --dart-define-from-file=config/dev.json    # contra app-d2d-qm (sin facturación)
scripts/build_release.sh                # APK release por ABI, ofuscado, verifica firma y sube símbolos a Crashlytics (manual)
git tag vX.Y.Z && git push origin vX.Y.Z  # publicación normal: GitHub Actions + tu aprobación (docs/ACTUALIZACIONES.md)
SUBIR_SIMBOLOS=0 scripts/build_release.sh   # igual, sin subir símbolos (pruebas)

cd functions && npm test                # planeación y vigilancia de recorridos (node --test)
cd functions && npm run test:emulador   # vigilarRecorridos contra el emulador de Firestore (en 127.0.0.1:8089)
cd functions && npm run test:reglas     # firestore.rules: cada escritura de la app, contra el emulador (8089)
node --test --test-name-pattern="huella" functions/planificacion.test.js   # una sola prueba

firebase deploy --only functions:planificarRuta --project prod
firebase deploy --only firestore:rules --project prod          # firebase.json apunta a la base "default"
firebase deploy --only firestore:rules --project prod --dry-run   # solo compila
```

- `.vscode/launch.json` trae las dos configuraciones (prod y dev). Con flavors, `flutter run` sin `--flavor` falla.
- `scripts/deploy_functions.sh` está **obsoleto** (sin `--project`, nombres de funciones viejos): no usarlo.
- Release: subir `version:` en `pubspec.yaml` (solo `X.Y.Z`, sin `+N`: el versionCode lo calcula `scripts/version.sh` como `X*10000+Y*100+Z`) y escribir sus novedades reales en `CHANGELOG.md` (1–5, lenguaje del conductor; es el "Qué hay de nuevo"). Se publica con un tag `vX.Y.Z` (`.github/workflows/release.yml`). Major/minor obligan a actualizar; patch es opcional salvo `(urgente)`. Firma con `android/key.properties` + `~/keys/quick_message/quickmessage.jks` (SHA-1 `78:3C:26:50:…`); si falta `key.properties`, el build firma con la llave de debug. Guardar `build/symbols/<X.Y.Z>` (se borra con `flutter clean`). Ver `scripts/README.md`.
- Reglas de Firestore: `functions/reglas.emulador.test.js` reproduce **cada** escritura de la app con sus campos exactos (requiere el emulador, JDK ≥ 21). Toda escritura nueva o transición de estado nueva necesita su regla **y** su caso ahí; correr `npm run test:reglas` antes de publicar (el emulador necesita JDK ≥ 21: `JAVA_HOME=/usr/lib/jvm/java-26-openjdk-amd64`).

## Arquitectura

**Capas:** pantallas (`lib/screens/`) → providers (`ChangeNotifier`: `AuthProvider`, `DeliveryProvider`, `FaqProvider`) → repositorios (`lib/data/`: `DeliveryRepository`, `RouteRepository`, `PaymentRepository`, `FaqRepository`) y servicios (`lib/services/`: tracking, ubicación, Cloud Functions). `main.dart` es la raíz de composición: crea los repositorios y los inyecta por constructor (en pruebas se pasan dobles con `FakeFirebaseFirestore`). Las pantallas no importan `cloud_firestore`. Router `go_router` en `lib/config/routes.dart` con `refreshListenable: authProvider`.

**Datos de Firestore:** los modelos convierten con `lib/models/firestore_parsing.dart` (`fsDate`, `fsDouble`, `fsString`…), que nunca lanzan; los documentos los escriben la app, el panel (PHP) y las Functions con tipos distintos.

**Listeners de Firestore:** `DeliveryProvider._listen(key, ...)` guarda una suscripción por tipo y conductor y la reutiliza (cambiar de pestaña no relee). `resetForSignOut()` las cancela todas; debe llamarse **antes** de `signOut()`, porque con las reglas cerradas un listener vivo sin sesión falla con `PERMISSION_DENIED`.

**Ciclo de una entrega** (`deliveries.status`): `disponible` → `pendiente` (el conductor la acepta con transacción en `DeliveryRepository.accept`, o el panel la asigna) → `enRuta` (al iniciar la ruta) → `entregada` (con `completion`). `firestore.rules` impone cada transición y los campos exactos que puede tocar (`affectedKeys().hasOnly`). La app trabaja en inglés en Firestore (`debtorName`, `status`…); el panel traduce en `MapeadorEntregaFirestore`.

**Planeación de rutas (servidor, desde 1.0.3)** — detalle en `docs/PLANEACION_RUTAS.md`:
1. "Iniciar navegación" → `DeliveryProvider.planRoute()` reutiliza el plan vigente si sus paradas restantes siguen pendientes (comprobación local, sin lecturas); si no, llama a la callable `planificarRuta`.
2. `planificarRuta` (`functions/index.js` + lógica pura en `functions/planificacion.js`): elige hasta `config/operacion.maxParadasPorRuta` (40), ordena con vecino más cercano + 2-opt, pide el trazo a la Routes API en bloques de 10 intermedias y guarda todo en un lote en `driver_routes` (`version: 2`, `paradas`, `trazos`) + `routeId`/`routeOrder` en las entregas.
3. El mapa dibuja `trazos` del plan (0 llamadas a Google). `ActiveTrackingScreen` navega **una parada a la vez** con `setDestinations` (el Navigation SDK admite máx. 25 por llamada). Al terminar cada entrega se persiste `currentDeliveryIndex` y se carga la siguiente.
- El panel lee `driver_routes` (`deliveryIds`, `status == 'active'`, `currentDeliveryIndex`) y `routeOrder`: no renombrar esos campos.

**Conexión del recorrido (desde 1.0.6):** "Iniciar navegación" = conectarse. Estados de `driver_routes.status`: `planned` → `active` (navegando ahora) ⇄ `paused` → `completed`; el servidor también usa `reemplazada`. Detalle en `docs/PLANEACION_RUTAS.md`.
- Conectar (`DeliveryProvider.connectRoute` → `RouteRepository.activate`): `active`, `startedAt` **solo la primera vez** (después `resumedAt`), entregas no entregadas del plan a `enRuta`, ubicación + señal de vida.
- Desconectar (botón "Desconectarme" o atrás con "¿Deseas desconectarte?", cerrar sesión, `dispose()`): `paused` con `pauseReason` (`conductor` | `cierre_sesion`), entregas `enRuta` → `pendiente` conservando `routeId`/`routeOrder`, seguimiento detenido y borrado. "Continuar recorrido" en el mapa lo reactiva sin recalcular.
- Sin señal: la función `vigilarRecorridos` (cada 5 min) pausa con `pauseReason: 'sin_senal'` los `active` sin señal en `config/operacion.minutosSinSenalParaPausar` (10) min. Si el teléfono seguía navegando, el provider lo reconecta solo al recibir el cambio.
- Bitácora: arreglo `events` `{tipo, en, motivo, origen}` en el propio recorrido (sin lecturas extra).
- Sin estado de abandono: el cliente aún no define la regla.

**Registrar visitas solo conectado (desde 1.4.0):** la visita se registra únicamente desde la navegación (`ActiveTrackingScreen` → `DeliveryDetailsScreen`); la pestaña Deudor ya no abre el detalle. `DeliveryProvider.completeDelivery` exige el recorrido conectado en este teléfono y `DeliveryRepository.complete` lo vuelve a comprobar (`recorridoPermiteRegistrar`: recorrido del conductor que contiene la entrega, `active` o `paused` por `sin_senal`, para no perder visitas guardadas sin red). La misma condición está en `firestore.rules` (`routeAllowsVisit`, desplegada con la 1.4.0). Cada visita guarda `completion.captura` (lat, lng, accuracy, capturedAt, distanciaDomicilioMetros).

**Seguimiento en vivo:** una sola instancia de `TrackingService` (la del provider) escribe `driver_tracking/{uid}` desde un **servicio en primer plano** de geolocator (notificación "Quick Message · En servicio", wake lock): sigue con la pantalla apagada o Google Maps abierto con el permiso "mientras se usa" (no se pide `ACCESS_BACKGROUND_LOCATION`; iOS: `UIBackgroundModes=location`). Cuándo escribir lo decide `PoliticaEnvioUbicacion`: en movimiento cada 10 s o 25 m (mín. 5 s), detenido señal de vida cada 50–60 s, batería ≤ 20 % sin cargar 20 s o 50 m (la señal de vida no cambia). Además del contrato del panel escribe `routeStatus`, `progress {visited,total}`, `nextDeliveryId`, `battery`, `appVersion`, `lastVisitAt`. Reconectar el mismo recorrido no reinicia el GPS (Android no deja iniciar el servicio en segundo plano). Nunca crear otra instancia en pantallas. El panel marca "sin señal" a los 120 s.

**Cierre del seguimiento (desde 1.5.0):** `driver_tracking` **nunca se borra** (el panel copia solo los documentos cuyo `timestamp` cambió y no detectaría un borrado). Desconectarse, cerrar sesión, terminar (`TrackingService.clearTracking`) y `vigilarRecorridos` lo dejan con `connected: false`, `routeStatus` (`paused`|`completed`), `disconnectReason` (`PauseReason.value` o `completado`), `disconnectedAt`, `timestamp` nuevo y `lastPositionAt`; se conservan latitude/longitude, routeId, battery y appVersion, y se quitan speed/heading. Conectarse (`setRouteActive`) lo reabre con `connected: true` y borra esos campos; toda escritura normal lleva `connected: true`. "Conectado" es `connected != false`, no "el documento existe": `ultimaSenalMs` en `functions/recorridos.js` no cuenta un documento cerrado como señal.

**Recuperar contraseña:** callables `sendPasswordResetCode` → `verifyPasswordResetCode` (devuelve `resetToken`) → `confirmPasswordReset`. Código y token con hash, límites de envíos e intentos; la app nunca lee `password_reset_codes`. Los errores de negocio traen `details.reason`; sin `reason` es error de infraestructura y no debe mostrarse como "correo no registrado". Secretos `EMAIL_USER`/`EMAIL_PASSWORD` en Secret Manager.

**Maps y costos de Google:** la app no llama a servicios web de pago de Google. El mapa dibuja los trazos del plan, las distancias de "Deudor" son en línea recta (calculadas en el teléfono) y solo Maps SDK / Navigation SDK usan la clave del flavor. No reintroducir llamadas a Directions/Routes por tarjeta o por parada.

**Fallas de navegación:** `ActiveTrackingScreen` convierte cada `NavigationRouteStatus` en un `_NavigationFailure` tipado (sin conexión, sin GPS, dirección inválida, servicio no disponible, términos) con Reintentar y "Abrir en Google Maps" (`ExternalNavigation`). Se reportan con `AnalyticsService.logNavigationError` (evento `navegacion_error` + no fatal en Crashlytics). El mapa muestra una franja "Sin conexión" (`connectivity_plus`).

**Actualizaciones sin tienda (desde 1.1.0):** `UpdateController` escucha `config/app_version` (lo escribe solo el CI; lectura pública) y el router redirige a `/actualizar` mientras `mustBlock`. Descarga desde Storage `app_releases/` (lectura pública), verifica SHA-256 y abre el instalador (`MainActivity.kt`, canal `quick_message/updater`). Envolver con `UpdateController.protect` cualquier guardado que no deba interrumpirse. Detalle en `docs/ACTUALIZACIONES.md`.

**Tarjeta bancaria:** la app nunca guarda ni lee el número. `BankCardService` lo manda a la callable `guardarTarjeta`, que lo cifra (AES-256-GCM, secreto `TARJETA_LLAVE`) y deja `cardNumberCifrado` + `last4`. `cifrarTarjetasEnClaro` (cada hora) cifra lo que llegue en claro de versiones viejas.

**Entregas vencidas:** `liberarEntregasVencidas` (cada hora) regresa a `disponible` las entregas ACEPTADAS en la app (`acceptedAt`) que siguen `pendiente` más de `config/operacion.horasLiberacionPendiente` horas. Hoy está en 0 (desactivado) hasta que el cliente defina el plazo; las asignadas desde el panel no se tocan.

## Convenciones

- Diseño Figma `Ii1oCgvcoDwRIYw28WYiD4`, tamaño base 393×852 con `flutter_screenutil` (`.w`, `.h`, `.sp`); colores `AppColors`, espaciado `AppSpacing`, texto `AppTextStyles`/`AppTextStylesResponsive`. App bloqueada en vertical.
- Los textos fijos que vienen de Figma (p. ej. "Revisión del contrato de trabajo" en las tarjetas de "Deudor") son intencionales: no reemplazarlos por datos sin preguntar.
- `debugPrint` se silencia en release (`main.dart`); no usar `print`.
- Commits: `Tipo (Módulo): descripción` en español (`Fixed`, `Added`, `Changed`, `Reverted`). Rama de trabajo: `desarrollo`.

## Decisiones abiertas (no cambiar sin el usuario)

- **Pagos:** la app crea `payments` al completar (monto = `payment` de la entrega, $10 fijo del importador). Las reglas impiden inflar el monto, no los duplicados. El cliente no ha definido la tarifa: no mover a servidor ni cambiar montos.
- **App Check:** se activará al publicar en Play Store; mientras tanto la app se distribuye como APK y las Functions registran advertencias de App Check (esperado).
- **Clave de Maps:** pendiente restringirla a la app (SHA-1 de release y de debug) cuando todos los conductores tengan ≥ 1.0.1.
- **Reglas cuando todos tengan la versión nueva:** prohibir que la app cree `driver_routes` (≥ 1.0.3) y que escriba `bankCard.cardNumber` en `users` (≥ 1.0.5).
- **`ACCESS_BACKGROUND_LOCATION`:** lo declara el Navigation SDK (no la app, que nunca lo pide). Antes de Play Store, quitarlo con `tools:node="remove"` y validar en dispositivo: `docs/PERMISO_UBICACION_SEGUNDO_PLANO.md`.
- **Abandono de recorridos:** sin regla hasta que el cliente la defina; hoy perder la señal solo pausa.
- **Proyecto `quick-message-dev`:** existe pero sin facturación ni apps; el flavor y el alias `dev` siguen apuntando a `app-d2d-qm`.
- **Panel web (fase 2):** instrucciones listas para otro chat en `docs/PROMPT_PANEL_WEB.md`.
- Las preguntas frecuentes de `faqs` son de ejemplo; el usuario cambiará su contenido.
