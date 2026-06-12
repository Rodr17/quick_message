# Copilot Instructions — Quick Message D2D

## Contexto del proyecto
App Flutter para conductores que realizan visitas de cobranza domiciliaria (D2D). Los conductores aceptan entregas, se navegan por rutas optimizadas, registran evidencia (foto/firma/QR) y reciben pagos. Backend 100% Firebase (Auth + Firestore + Storage + Cloud Functions).

## Arquitectura general
```
lib/
  config/       # Diseño global: colores, tipografía, espaciado, tema, rutas
  models/       # Entidades de Firestore con fromFirestore/toFirestore
  providers/    # Estado global con ChangeNotifier (AuthProvider, DeliveryProvider, FaqProvider)
  services/     # Lógica de negocio y acceso a datos (Firebase, Maps, Location)
  screens/      # UI organizada por dominio: auth/, delivery/, map/, payments/, etc.
  widgets/      # Componentes reutilizables: common/, custom_nav_icons.dart
```

## Flujo de datos clave
- `AuthProvider` escucha `FirebaseAuth.authStateChanges()` → carga `AppUser` desde `users/{uid}` en Firestore
- `DeliveryProvider` combina `FirestoreService` + `LocationService` + `RouteOptimizationService` + `TrackingService`
- El router `go_router` en `config/routes.dart` se crea con `createAppRouter(authProvider)` y usa `refreshListenable: authProvider` para redirigir automáticamente según autenticación
- Firebase se inicializa con timeout de 3 s en `main.dart`; la app continúa aunque Firebase no esté disponible

## Convenciones de diseño (Figma `Ii1oCgvcoDwRIYw28WYiD4`)
- **Design size**: `393×852` px — siempre usar `flutter_screenutil` para dimensiones responsivas (`.sp`, `.w`, `.h`)
- **Colores**: usar únicamente `AppColors.*` (`lib/config/app_colors.dart`)
- **Tipografía**: usar `AppTextStylesResponsive.*` para texto responsivo (usa `.sp`) o `AppTextStyles.*` para tamaños fijos; fuentes Manrope (principal) e Inter (secundaria)
- **Espaciado**: usar `AppSpacing.*` — e.g. `AppSpacing.pagePadding`, `AppSpacing.xl`, nunca valores hardcoded
- **Tema**: `appTheme()` en `lib/config/app_theme.dart`, Material 3 activado

## Modelos Firestore
- Todos los modelos implementan `factory Model.fromFirestore(DocumentSnapshot)` y `toFirestore()`
- Enums como `DeliveryStatus` y `Priority` se serializan con `.name` (string en Firestore)
- Colecciones principales: `users`, `deliveries`, `driver_tracking`, `routes`
- Los `Timestamp` de Firestore siempre se convierten con `.toDate()`

## Estado de entrega (`DeliveryStatus`)
`disponible` → `pendiente` → `enRuta` → `entregada`
- El conductor acepta una entrega disponible (pasa a `pendiente`)
- Inicia ruta (pasa a `enRuta`, activa `TrackingService`)
- Completa con `DeliveryCompletion` (foto + firma + qrCode opcional)

## Navegación
- Navegador principal: `HomeScreen` contiene `BottomNavigationBar` con 4 tabs: Mapa, Menú, Perfil, Alertas
- Rutas nombradas con `go_router`; parámetros de path en `/delivery/:id`, datos extra via `state.extra`
- Flujo de registro: 5 pasos en `RegisterFlowScreen` con `PageController` y `_registrationData` acumulativo

## Cloud Functions (Node.js v2)
- `sendPasswordResetCode` (callable): envía código por Gmail (nodemailer) usando secrets `EMAIL_USER` / `EMAIL_PASSWORD`
- `verifyPasswordResetCode` + `resetPassword` (callables): flujo completo de reset en 3 pantallas (step1→step2→step3)
- Deploy: `cd functions && npm install`, luego `firebase deploy --only functions`

## Comandos de desarrollo
```bash
flutter pub get          # Instalar dependencias
flutter run              # Ejecutar en dispositivo/emulador
flutter build apk        # APK release
flutter analyze          # Análisis estático
```
- Conectar dispositivo físico (Motorola Edge 60 Pro): usar la tarea VS Code **"Conectar Mi Motorola Edge 60 Pro"** o `adb connect 192.168.1.119:<port>`
- Rama activa: `desarrollo`

## Reglas de Firestore y esquema de permisos

Colección | Lectura | Escritura
---|---|---
`users/{userId}` | Solo el dueño (`auth.uid == userId`) | Solo el dueño
`deliveries/{id}` | Cualquier usuario autenticado | Solo transiciones de estado válidas (ver abajo)
`payments/{id}` | Conductor dueño (`driverId == auth.uid`) | Cualquier autenticado (pendiente restricción admin)
`driver_routes/{id}` | Conductor dueño | Conductor dueño; delete prohibido
`driver_tracking/{driverId}` | Cualquier autenticado | Solo el conductor (`auth.uid == driverId`)
`faqs/{id}` | Cualquier autenticado | Abierto (sin restricción)
`email_logs/{id}` | Solo admins (`isAdmin == true` en `users`) | Solo Cloud Functions (`allow write: if false`)
`rate_limits/{email}` | Bloqueado | Solo Cloud Functions
`password_reset_codes/{email}` | ⚠️ Abierto (modo desarrollo) | ⚠️ Abierto (cambiar en producción)
`password_change_requests/{id}` | Bloqueado | Solo `create: if true`

### Transiciones de estado válidas en `deliveries`
Las reglas Firestore imponen la máquina de estados directamente:
1. `disponible → pendiente`: cualquier conductor autenticado que se asigne a sí mismo (`driverId == auth.uid`)
2. `pendiente → enRuta`: solo el conductor dueño
3. `enRuta → entregada`: solo el conductor dueño
4. Actualizar campos de ruta (`routeId`, `routeOrder`) sin cambiar status: solo el conductor dueño

> ⚠️ **Pendiente para producción**: `password_reset_codes` y `password_change_requests` deben migrarse a Cloud Functions only. El campo `isAdmin` en `users` aún no tiene flujo de asignación.

## Patrones importantes
- Utilizar `ChangeNotifier` para estado global con `Provider` — no usar `setState` para estado que afecta múltiples widgets o pantallas
- Los providers instancian sus servicios internamente; no se inyectan desde fuera
- `DeliveryProvider` gestiona subscripciones (`StreamSubscription`) y las cancela explícitamente con `dispose()`
- Los widgets de pantalla usan `context.read<Provider>()` para acciones y `context.watch<Provider>()` (o `Consumer`) para reactividad
- `figma_cache_manager.dart` y `FigmaConfig` sirven para descargar assets desde la API de Figma en desarrollo — no son necesarios en producción
