# Hallazgos del panel web pendientes de corregir

Detectados el 28/11/2026 durante la prueba de punta a punta en producción
(`quick-message-dc139`). Por decisión del proyecto, en ese momento solo se corrigió la
app móvil; estos puntos quedan documentados para atenderse en `quick_message_web`.

Rutas relativas al repositorio `quick_message_web`. Recordatorio: un push a
`desarrollo` despliega solo a producción (Coolify).

## Prioridad alta: datos que el cliente ve mal

### 1. Horas en UTC mostradas como hora local

- **Síntoma:** "Rutas en vivo" mostró "Actualizado: 10:00 p.m." a las 4:00 p.m. En el
  "Consultor de visita", la fecha y hora de la visita y la fecha de promesa salen
  desfasadas 6 horas (la promesa del 5 de diciembre aparece como `2026-12-05 06:00:00`).
- **Causa:** los `Timestamp` de Firestore se convierten con `->get()->format(...)` sin
  `setTimezone()`, así que se imprimen en UTC aunque `config/app.php` usa
  `America/Mexico_City`.
  - `app/Infrastructure/Firebase/Repositorios/RepositorioReportesVisitas.php`
    (`aFechaLegible`, ~línea 552).
  - `app/Infrastructure/Firebase/Mapeadores/MapeadorEntregaFirestore.php`
    (`convertirFecha`).
  - `formatearHora(conductor.ultima_actualizacion_en)` en
    `resources/views/filament/paginas/rutas-en-vivo.blade.php:187`: el valor llega sin
    zona horaria.
- **Corrección:** un único helper `FechaFirestore::aLocal($valor)` que convierta a
  `config('app.timezone')`. La API debe entregar ISO 8601 con zona (`...-06:00`) para
  que el navegador no adivine. La app ya guarda `lastUpdated` en UTC con sufijo `Z`
  desde la v1.0.2.

### 2. Mapeo incorrecto en el "Consultor de visita"

`RepositorioReportesVisitas.php`, ~líneas 345-393:

| Campo mostrado | Hoy muestra | Debe mostrar |
|---|---|---|
| USUARIO (CONDUCTOR) | `completion.attendedBy` (quien atendió en el domicilio) | Nombre del conductor (`users/{driverId}.fullName`) |
| CRÉDITO | `debtorName` | `subcredito` |
| TEL ADICIONAL 2 | `completion.phoneNumber` (teléfono de quien atendió) | Confirmar con el cliente. Probablemente debe ir en un campo propio "Teléfono de quien atendió" |

Hay que confirmar con el cliente el significado de cada columna del reporte (parece
seguir un formato de su sistema) antes de cambiarlo.

### 3. Geocodificación imprecisa aceptada sin aviso

- **Síntoma:** "CANADA 410, NUEVO AMANECER, APODACA" se geocodificó solo a nivel colonia
  (`address = "Nuevo Amanecer, Cdad. Apodaca, N.L., México"`). La fila se importó como
  válida y el conductor sería enviado al centro de la colonia.
- **Causa:** `GeocodificadorGoogle` ya guarda `precision` (`geometry.location_type`),
  pero el importador no la usa.
- **Corrección:** aceptar automáticamente solo `ROOFTOP` y `RANGE_INTERPOLATED`. Las
  filas con `GEOMETRIC_CENTER` o `APPROXIMATE`, o con `partial_match`, se marcan como
  "Revisar ubicación" en la vista previa, para corregir la dirección o confirmarla
  manualmente.

## Prioridad media: datos y costos

### 4. El importador no escribe `createdAt`

- `MapeadorEntregaFirestore::aFirestore()` no incluye `createdAt`. La app no puede
  ordenar el historial con fiabilidad; desde la v1.0.2 usa la fecha de aceptación como
  respaldo.
- **Corrección:** agregar `createdAt` con la hora del servidor y un campo `importId`
  (ID de la importación) para trazabilidad y para poder limpiar una importación completa.

### 5. Asignar conductor desde el panel no cambia el estado

- `MapeadorEntregaFirestore.php:90` escribe la clave `estatus` (en español) en lugar de
  `status`. Una entrega asignada desde el panel queda en `disponible` con `driverId`, y la
  app no la muestra como pendiente del conductor.
- **Corrección:** `$datos['status'] = $entrega['estatus'] ?? 'pendiente';`. Además, las
  reglas de Firestore de la app ya permiten al conductor operar entregas `pendiente`
  asignadas a él.

### 6. "Rutas en vivo" consulta cada 5 segundos

- `resources/js/rutas-en-vivo.js:71` (`intervaloSegundos: 5`). Cada consulta lee en el
  servidor todos los `driver_tracking` y rutas activas. El costo crece con el número de
  conductores × administradores con la página abierta.
- **Corrección a corto plazo:** pausar el sondeo cuando la pestaña no está visible
  (`document.visibilityState`) y subir a 10-15 s.
- **Corrección a mediano plazo:** empujar cambios con Pusher, que ya está integrado pero
  sin configurar en producción.

### 7. Error de consola al navegar

- `resources/js/panel-control.js:73` (`cargarConductores`) registra como `console.error`
  una petición cancelada al salir de la página (`TypeError: Failed to fetch`).
- **Corrección:** ignorar `AbortError` y cancelaciones al descargar la página.

## Ya atendido

- `Sitio Web Panel` y la app usan ahora claves distintas en `quick-message-dc139`.
- Reglas de Firestore cerradas (el panel usa cuenta de servicio y no le afectan).
