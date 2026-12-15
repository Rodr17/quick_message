# Actualizaciones automáticas sin tiendas (desde 1.1.0)

La app se actualiza sin Play Store: GitHub Actions compila y publica, y cada
teléfono detecta la versión nueva en tiempo real, la descarga, la verifica y
abre el instalador de Android.

Diseño aprobado (pantallas y plan): lienzo "Quick Message · Actualizaciones
automáticas" en claude.ai.

## Reglas de negocio

| Cambio | Ejemplo | En el teléfono |
|---|---|---|
| Major o minor | 1.0.8 → 1.1.0 | **Bloqueo**: pantalla de actualización sin salida, también en el login |
| Patch | 1.1.0 → 1.1.1 | **Opcional**: la misma pantalla con "Más tarde" (una vez por sesión, se pospone 24 h) y aviso en el Perfil |
| Patch urgente | `## 1.1.1 — fecha (urgente)` en CHANGELOG.md | Bloqueo, como una minor |

- Si llega mientras se guarda una visita, el bloqueo espera a que termine
  (`UpdateController.protect`).
- Al bloquear se cierra la navegación y el recorrido se pausa con motivo
  `conductor`; al volver, "Continuar recorrido" sigue igual.
- Sin internet: si el teléfono ya conocía la versión nueva (caché de Firestore)
  sigue bloqueado; si nunca la vio, deja trabajar y bloquea al reconectarse.
- La versión instalada se ve al pie del Login y del Perfil (`v1.1.0`, `· dev`
  en el flavor de desarrollo) y se guarda en `users/{uid}.appVersion` para el panel.

## Publicar una versión

1. Sube `version:` en `pubspec.yaml`: solo la versión semántica (`version: 1.2.0`,
   sin `+N`). El número de compilación de Android lo calcula `scripts/version.sh`
   (`X*10000 + Y*100 + Z`); nadie lo escribe a mano.
2. Escribe en `CHANGELOG.md` la sección `## X.Y.Z — AAAA-MM-DD` con 1 a 5
   novedades **reales**, en lenguaje del conductor. Es lo que se ve en "Qué hay
   de nuevo" (el teléfono junta las de todas las versiones que le faltan, máx. 5).
3. Commit y push a `desarrollo`.
4. `git tag vX.Y.Z && git push origin vX.Y.Z` (solo `vX.Y.Z`: otros tags no disparan el workflow)
5. GitHub Actions → "Publicar versión":
   - **validar**: tag = pubspec, CHANGELOG, `flutter analyze`, `flutter test`,
     pruebas de Functions y de reglas (emulador);
   - **compilar**: APK firmados por procesador, ofuscados;
   - **publicar** (espera **tu aprobación** en el entorno `produccion`):
     comprueba que la versión sea mayor que la publicada, sube símbolos a
     Crashlytics, APK a `gs://…/app_releases/X.Y.Z/`, escribe
     `config/app_version` y crea el GitHub Release como respaldo.
6. En segundos los teléfonos abiertos muestran la pantalla.

No hay regreso a una versión anterior (Android no instala un build menor): un
rollback es publicar una versión nueva con el arreglo.

## Cómo funciona

```
CHANGELOG.md + tag ──▶ GitHub Actions ──(aprobación)──▶ Storage app_releases/X.Y.Z/*.apk
                                                     └▶ Firestore config/app_version
App: UpdateRepository.watchLatest() ─▶ UpdateController ─▶ router /actualizar ─▶ UpdateScreen
     AppUpdaterService: descarga (reanuda con Range) ─▶ SHA-256 ─▶ instalador (MainActivity.kt)
```

`config/app_version` (lo escribe solo el CI; lectura pública, sin escritura en las reglas):

| Campo | Ejemplo | Uso |
|---|---|---|
| `version`, `build` | `1.1.0`, `9` | Versión publicada |
| `minimaRequerida` | `1.1.0` | Debajo, bloqueo. El CI pone `X.Y.0`, o la versión si es urgente |
| `novedades` | `[{version, cambios[]}]` | Últimas 5 versiones del CHANGELOG |
| `apks.<abi>` | `{ruta, sha256, bytes}` | `arm64-v8a` y `armeabi-v7a` |
| `publicadoEn` | hora del servidor | Auditoría |

Piezas en la app:

- `lib/models/app_release.dart`: `SemVer`, `AppRelease`, regla `requirementFor`.
- `lib/data/update_repository.dart`: escucha el documento y reporta la versión.
- `lib/services/app_updater_service.dart`: descarga, verificación e instalador
  (canal `quick_message/updater`; `FileProvider` en `res/xml/updater_paths.xml`).
- `lib/providers/update_controller.dart`: estados, permiso, "Más tarde", `protect`.
- `lib/screens/update/update_screen.dart` y `widgets/common/app_version_label.dart`.
- Router: `redirect` a `/actualizar` mientras `mustBlock`.

Se compara la versión semántica, no el build: con `--split-per-abi` Android
le suma 1000/2000 al build de cada APK.

## Configuración única

`scripts/ci/configurar_github.sh` (lo corre el dueño, con `gcloud` y `gh`):

- Cuenta de servicio `github-publicador@` con permisos mínimos (Storage del
  bucket, Firestore, Crashlytics) y Workload Identity Federation limitada a
  este repo: **sin llaves JSON**.
- Secrets `RELEASE_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`,
  `KEY_ALIAS`; variables `GCP_WIF_PROVIDER`, `GCP_SA_EMAIL`.
- Entorno `produccion` con tu aprobación obligatoria.

## Límites

- Android siempre pide confirmar ("Actualizar" o "Instalar", según la marca);
  la primera vez, el permiso "Permitir/Confiar en esta fuente" (la app lo
  explica y continúa sola al regresar).
- Google Play Protect muestra "Se recomienda analizar la app" porque el APK no
  viene de Play Store: "Más detalles" → "Instalar sin analizar" (la pantalla
  "Instalar" lo explica). Desaparece al publicar en Play Store.
- Quien tenga 1.0.7 o anterior instala a mano, una vez, la 1.1.0.
- iOS no aplica.

## Probar sin publicar a producción

- Flavor `dev` contra `app-d2d-qm`: publica ahí un `config/app_version` con
  `scripts/ci/publicar_version.py --proyecto app-d2d-qm --base "(default)" …`
  y sube los APK de dev a `app_releases/` de su bucket.
- Pruebas: `flutter test test/updates`, `cd functions && npm run test:reglas`.
- Canal QA en producción sin afectar a los conductores: compilar con
  `--dart-define=UPDATE_DOC=app_version_qa`, subir los APK a
  `app_releases/qa/<versión>/` y publicar con `--documento app_version_qa`.
  Al terminar, borrar `config/app_version_qa` y `app_releases/qa/`.
