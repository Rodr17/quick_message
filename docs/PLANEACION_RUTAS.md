# Planeación de rutas en el servidor

Desde la versión 1.0.3 la ruta del conductor se calcula en la Cloud Function
`planificarRuta` (`functions/index.js`) y no en el teléfono.

## Por qué

Con 100 entregas, el diseño anterior hacía que la app:

- pidiera a Google una ruta por cada parada, en serie, cada vez que abría el mapa
  (100 peticiones, 30–60 s);
- escribiera las 100 entregas una por una y creara una ruta nueva en cada intento;
- mandara las 100 paradas al Navigation SDK, que admite **máximo 25 por llamada**:
  la navegación fallaba con `networkError`.

## Cómo funciona

1. El conductor presiona **"Iniciar navegación"**.
2. Si ya tiene un plan vigente y sus paradas restantes siguen pendientes, la app
   lo reutiliza **sin llamar al servidor** (comprobación local, sin lecturas).
3. Si no, la app llama a `planificarRuta({lat, lng})`. El servidor:
   1. comprueba si hay un plan vigente válido (lee solo sus paradas restantes) y,
      si lo hay, lo devuelve sin escribir nada;
   2. lee las entregas `pendiente`/`enRuta` del conductor;
   3. elige las de la jornada: prioridad (alta → baja), vencimiento más próximo y
      cercanía, hasta `maxParadasPorRuta`;
   4. ordena la visita con vecino más cercano + 2-opt (sin costo de Google);
   5. pide el trazo por calles a la Routes API en bloques de 11 paradas
      (10 intermedias: tarifa Essentials). Si un bloque falla, el plan se guarda
      igual y la app dibuja líneas rectas en ese tramo;
   6. guarda todo en un solo lote: el plan en `driver_routes`, los planes
      anteriores del conductor como `reemplazada` y `routeId`/`routeOrder` en las
      entregas del plan.
4. La app dibuja el mapa con el trazo guardado (**0 llamadas a Google**) y navega
   **una parada a la vez**. Al registrar cada entrega carga la siguiente.

## Conexión del recorrido (desde 1.0.6)

El botón "Iniciar navegación" es el de conectarse; no hay un interruptor de turno
aparte. La app es responsable de que el estado diga la verdad; el panel solo lo lee.

| Transición | Quién | `driver_routes` | Entregas restantes | `driver_tracking` |
|---|---|---|---|---|
| Iniciar | App | `active`, `startedAt` (solo la 1.ª vez) | `pendiente → enRuta` | Se reabre (`connected: true`); ubicación + señal de vida cada 50–60 s |
| Desconectarse (botón o atrás con confirmación) | App | `paused`, `pausedAt`, `pauseReason: conductor` | `enRuta → pendiente` (conservan `routeId`/`routeOrder`) | Se detiene y se cierra: `connected: false`, `routeStatus: paused`, `disconnectReason: conductor` |
| Cerrar sesión con el recorrido activo | App | `paused`, `pauseReason: cierre_sesion` | `enRuta → pendiente` | Se cierra (`disconnectReason: cierre_sesion`) |
| Continuar recorrido | App | `active`, `resumedAt` (sin recalcular) | `pendiente → enRuta` | Se reabre (`connected: true`) |
| Sin señal > 10 min | `vigilarRecorridos` | `paused`, `pauseReason: sin_senal` | `enRuta → pendiente` | Se cierra (`disconnectReason: sin_senal`) |
| Última parada | App | `completed`, `completedAt` | Todas `entregada` | Se cierra (`routeStatus: completed`, `disconnectReason: completado`) |

- Cada transición agrega `{tipo, en, motivo, origen}` al arreglo `events` del
  recorrido (`iniciado`, `pausado`, `reanudado`, `completado`) y actualiza
  `lastActivityAt`. La hora de cada evento es la del teléfono o la función (Firestore
  no admite la hora del servidor dentro de arreglos); las oficiales son
  `startedAt`/`pausedAt`/`resumedAt`/`completedAt`.
- `enRuta` significa siempre "en un recorrido `active` ahora".
- Si el servidor pausa por falta de señal pero el teléfono seguía navegando (zona sin
  cobertura), la app lo reconecta sola al recibir el cambio.
- Aún no hay regla de abandono: el cliente no la ha definido.

## Configuración

Documento `config/operacion` en Firestore (base `default`). La función lo cachea
5 minutos; se puede cambiar desde la consola de Firebase sin publicar nada.

| Campo | Valor | Uso |
|---|---|---|
| `maxParadasPorRuta` | 40 | Paradas por plan (jornada). El resto queda para el siguiente plan |
| `minutosPorVisita` | 10 | Tiempo en cada domicilio, para las horas estimadas de llegada |
| `minutosSinSenalParaPausar` | 10 (por defecto en el código) | Minutos sin señal de vida tras los que `vigilarRecorridos` pausa un recorrido `active` |

Con 40 paradas en Valle de Lincoln el plan dio 9.6 h (400 min de visitas más el
manejo), es decir, una jornada completa.

## Documento del plan (`driver_routes/{id}`, `version: 2`)

Conserva los campos que ya leen la app 1.0.x y el panel (`driverId`,
`deliveryIds`, `status`, `totalDistance` en metros, `estimatedTime` en minutos,
`currentDeliveryIndex`, `startedAt`, `completedAt`) y agrega:

| Campo | Contenido |
|---|---|
| `version` | `2` = plan del servidor |
| `paradas[]` | `deliveryId`, `lat`, `lng`, `distanciaM` del tramo, `llegadaMin` estimada |
| `trazos[]` | Polilínea codificada por bloque (o `null` si la Routes API falló) |
| `paradasPorTrazo` | Paradas que cubre cada bloque (11) |
| `huella` | Hash del conjunto de entregas del plan |
| `pendientesFueraDelPlan` | Entregas que quedaron para el siguiente plan |
| `origen` | Ubicación del conductor al planear |

Un plan de 40 paradas pesa unos 16 KB (el límite de Firestore es 1 MB).

## Costo por plan (40 paradas)

| Recurso | Cantidad |
|---|---|
| Lecturas Firestore | planes vigentes + entregas pendientes del conductor |
| Escrituras Firestore | 1 plan + 40 entregas + planes reemplazados, en un lote |
| Routes API | 4 solicitudes Essentials |
| Abrir el mapa / volver a navegar con el mismo plan | 1 lectura, 0 escrituras, 0 llamadas a Google |
| Navigation SDK | 1 destino por llamada (cobro mínimo por parada) |

## Pruebas

```bash
cd functions && npm test     # selección, orden, huella y bloques de trazo
```

## Pendiente

- Cuando todos los conductores tengan la 1.0.3 o superior, prohibir en las reglas
  que la app cree documentos en `driver_routes` (hoy la app 1.0.2 aún los crea).
- Si el cliente nota órdenes de visita malos en rutas dispersas, cambiar el
  ordenamiento a la Route Optimization API detrás de la misma función.
- La app no tiene botón para "replanificar"; la función ya acepta `forzar: true`.
