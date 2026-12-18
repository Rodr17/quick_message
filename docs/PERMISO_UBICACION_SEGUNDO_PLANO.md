# Permiso `ACCESS_BACKGROUND_LOCATION` (ubicación en segundo plano)

Estado: **pendiente de decidir antes de publicar en Play Store**. Mientras la app se distribuya como APK no hay que hacer nada.

## Contexto

- Desde la 1.4.0 el seguimiento en vivo corre en un **servicio en primer plano** de geolocator, con la notificación fija "Quick Message · En servicio" (`LocationService.getTrackingStream`). Así sigue enviando la ubicación con la pantalla apagada o con Google Maps abierto.
- Para eso basta el permiso de ubicación **"mientras se usa la app"** más `FOREGROUND_SERVICE` y `FOREGROUND_SERVICE_LOCATION`. La app **nunca pide** `ACCESS_BACKGROUND_LOCATION` ("Permitir todo el tiempo") y nuestro `AndroidManifest.xml` no lo declara.
- Aun así, el APK final **sí lo declara**. El reporte de fusión de manifiestos (`build/app/outputs/logs/manifest-merger-prod-release-report.txt`) muestra de dónde viene:

  ```
  uses-permission#android.permission.ACCESS_BACKGROUND_LOCATION
  ADDED from [com.google.android.libraries.navigation:navigation:7.4.0]
  ```

  Lo agrega el **Navigation SDK de Google**, que usamos para la navegación paso a paso. Ya estaba en las versiones anteriores: no lo introdujo la 1.4.0.

## Por qué sucede eso

- En Android, el manifiesto final es la **fusión** del nuestro con los de todas las librerías. Cualquier permiso que declare una dependencia termina en el APK, aunque nuestro código no lo use.
- El Navigation SDK lo declara para cubrir apps que navegan sin servicio en primer plano. Nuestra app no lo necesita, porque mantiene la navegación y el seguimiento con el servicio en primer plano.
- Declararlo no lo concede: el sistema solo lo otorga si la app lo pide y el usuario elige "Permitir todo el tiempo", y la app nunca lo pide.

## En qué afecta

| Ámbito | Efecto |
|---|---|
| Conductores (APK, hoy) | Ninguno. El permiso nunca se pide ni se concede, y en Ajustes la app solo ofrece las opciones normales de ubicación. |
| Funcionamiento | Ninguno. El seguimiento y la navegación usan el servicio en primer plano. |
| **Google Play Store** | **Bloquea o retrasa la publicación.** Basta con que el APK o el AAB declare el permiso para que Play Console exija el formulario de "Ubicación en segundo plano": justificación, video que muestre la función y aviso destacado dentro de la app antes de pedirlo. Si la función principal no lo necesita (es nuestro caso), Google suele **rechazar** la declaración. |
| Revisión de seguridad o privacidad del cliente | Aparece como permiso sensible declarado, aunque no se use. |

## Propuesta de soluciones

### Opción A: quitarlo del manifiesto fusionado (recomendada, **solución definitiva**)

En `android/app/src/main/AndroidManifest.xml`, dentro de `<manifest>`, con el espacio de nombres `xmlns:tools="http://schemas.android.com/tools"`:

```xml
<!-- Lo agrega el Navigation SDK; la app usa servicio en primer plano y no lo necesita.
     Ver docs/PERMISO_UBICACION_SEGUNDO_PLANO.md -->
<uses-permission
    android:name="android.permission.ACCESS_BACKGROUND_LOCATION"
    tools:node="remove" />
```

**Validación obligatoria antes de publicar** (en un teléfono real, con release):

1. Confirmar en `manifest-merger-prod-release-report.txt` que el permiso ya no aparece (`REMOVED`).
2. Iniciar navegación, apagar la pantalla 10 min sin moverse: `driver_tracking/{uid}.lastUpdated` debe avanzar cada 50–60 s.
3. Con Google Maps abierto y en movimiento: actualizaciones cada ~10 s o 25 m.
4. Volver a la app: la navegación paso a paso del Navigation SDK sigue guiando sin errores (sin `NavigationRouteStatus` de falta de ubicación).
5. Registrar una visita y desconectarse: sin cambios respecto a la 1.4.0.

Si todo pasa, se publica como **patch**: no cambia nada para el conductor.

### Opción B: mantenerlo y justificarlo en Play Console

Llenar la declaración de ubicación en segundo plano con video y agregar en la app el aviso destacado y la petición de "Permitir todo el tiempo".

- Contras: pide al conductor un permiso más invasivo que no aporta nada, agrega una pantalla y un paso al alta, y lo más probable es que Google lo rechace porque el servicio en primer plano ya cubre el caso.
- Solo tendría sentido si la validación de la opción A demuestra que el Navigation SDK deja de guiar sin el permiso.

### Al actualizar el Navigation SDK

Revisar en el reporte de fusión si la versión nueva sigue declarando el permiso. Si ya no lo declara, la línea `tools:node="remove"` sobra pero no estorba.

### iOS

No aplica hoy: no hay app iOS distribuida. `Info.plist` usa `UIBackgroundModes=location` con el permiso "mientras se usa", que es el equivalente correcto. No se pide "Siempre".
