# Fase 2 — Instrucciones para trabajar el panel web en un chat aparte

Copia todo el bloque de abajo como primer mensaje de un chat nuevo abierto en
`/var/www/html/quick_message_web`. Está escrito para que el asistente no necesite
el historial de la app.

---

```text
Responde siempre en español. Vamos a corregir el panel web de Quick Message
(este repositorio, Laravel + Filament). Antes de cambiar nada, lee el código
relacionado con cada tarea y el archivo ../quick_message/CLAUDE.md (guía de la app
móvil; contiene el contrato de datos que compartimos).

## Contexto
- La app móvil (Flutter, repo ../quick_message) y este panel comparten Firebase
  quick-message-dc139. La base Firestore es la NOMBRADA "default" (sin paréntesis);
  el panel la usa con cuenta de servicio, así que no pasa por las reglas.
- Producción: Coolify en el VPS. Un push a la rama `desarrollo` de este repo se
  despliega solo a producción. No hagas push sin mi autorización explícita.
- Las reglas de Firestore y las Cloud Functions de la app viven en ../quick_message
  (firestore.rules, functions/). La fuente de verdad de las reglas es ese repo.
  Ambos repos usan el codebase de Functions "default": despliega SIEMPRE con
  `--project prod` y `--only functions:<nombre>`; un deploy completo borraría las
  funciones del otro repo.
- Decisiones del cliente pendientes: esquema de pagos (no tocar `payments`) y
  publicación en Play Store (App Check).

## Contrato de datos con la app (no romper)
- deliveries: campos en inglés (debtorName, address, latitude, longitude, priority,
  deliveryType, status, driverId, deadline, payment, subcredito, routeId,
  routeOrder, acceptedAt, assignedAt, completedAt, completion{...}).
  status ∈ disponible | pendiente | enRuta | entregada.
- driver_routes: la app ya NO crea rutas; las crea la Cloud Function
  planificarRuta (version: 2). Campos: driverId, deliveryIds (en orden), status
  (planned | active | completed | reemplazada), currentDeliveryIndex,
  totalDistance (m), estimatedTime (min), startedAt, completedAt, y del plan:
  paradas[{deliveryId, lat, lng, distanciaM, llegadaMin}], trazos[polilínea
  codificada | null por bloque], paradasPorTrazo (11), pendientesFueraDelPlan.
  Detalle: ../quick_message/docs/PLANEACION_RUTAS.md
- driver_tracking/{uid}: latitude, longitude, status (en_route | arrived |
  completed), lastUpdated (ISO 8601 en UTC con "Z"), timestamp (Timestamp), routeId.
- users/{uid}.bankCard: ya no tiene el número en claro. Tiene holderName,
  bankName, last4, cardNumberCifrado (AES-256-GCM, llave TARJETA_LLAVE en Secret
  Manager; solo el servidor puede descifrar) y signatureUrl.
- config/operacion: maxParadasPorRuta (40), minutosPorVisita (10),
  horasLiberacionPendiente (0 = desactivado).

## Tareas (en este orden). Para cada una: muéstrame el plan, implementa con
## pruebas (Pest/Playwright según aplique) y dime cómo verificarlo.

1. Asignar conductor no cambia el estado.
   app/Infrastructure/Firebase/Mapeadores/MapeadorEntregaFirestore.php (~línea 90)
   escribe la clave `estatus` en lugar de `status`. Al asignar desde el panel la
   entrega debe quedar status = pendiente con driverId y assignedAt.
   Revisa también el flujo de asignación masiva del importador
   (/api/importaciones/{id}/asignar-conductor) y migra en Firestore las entregas
   que hoy tengan `estatus` escrito por error (muéstrame cuántas antes de tocarlas).

2. Horas en UTC mostradas como hora local.
   Los Timestamp se formatean con ->get()->format() sin setTimezone().
   Afecta RepositorioReportesVisitas::aFechaLegible, MapeadorEntregaFirestore::
   convertirFecha y "Actualizado" en Rutas en vivo (formatearHora recibe un valor
   sin zona). Crea un helper único que convierta a config('app.timezone')
   (America/Mexico_City) y que la API entregue ISO 8601 con zona.
   Caso real: una promesa de pago del 5 de diciembre se mostró "2026-12-05 06:00".

3. Ruta optimizada de "Rutas en vivo" duplicada y cara.
   ServicioRutasGoogle llama a computeRoutes con optimizeWaypointOrder y
   TRAFFIC_AWARE (tarifa avanzada, máx. 25 paradas; los planes ahora tienen hasta
   40). Si la ruta tiene version 2, dibuja paradas[] y trazos[] del documento de
   driver_routes (0 llamadas a Google) y deja el cálculo actual solo como respaldo
   para rutas viejas.

4. Mapeo del "Consultor de visita" (RepositorioReportesVisitas, ~líneas 345-393).
   USUARIO (CONDUCTOR) muestra completion.attendedBy (quien atendió) en lugar del
   nombre del conductor (users/{driverId}.fullName); CRÉDITO muestra debtorName en
   lugar de subcredito; TEL ADICIONAL 2 muestra completion.phoneNumber. Antes de
   cambiar columnas del reporte/XLSX, pregúntame: el formato puede ser del cliente.

5. Geocodificación imprecisa aceptada sin aviso.
   GeocodificadorGoogle ya guarda `precision` (geometry.location_type) pero el
   importador no la usa. Acepta automáticamente ROOFTOP y RANGE_INTERPOLATED;
   marca GEOMETRIC_CENTER / APPROXIMATE / partial_match como "Revisar ubicación" en
   la vista previa (editable, como los demás errores). Caso real: "CANADA 410,
   NUEVO AMANECER, APODACA" quedó en el centro de la colonia.

6. createdAt e importId.
   aFirestore() no escribe createdAt. Agrega createdAt (hora del servidor) e
   importId (ID de la importación) a cada entrega publicada.

7. Validación de columnas del archivo.
   Un archivo del cliente traía NOMBRE y SUBCRÉDITO intercambiados y se importaron
   100 entregas con el nombre del deudor = "GN1177…". El orden fijo (A subcrédito,
   B nombre) se mantiene, pero agrega una advertencia en la vista previa cuando la
   columna de nombre parezca un subcrédito (patrón GN + dígitos) o viceversa.

8. Costos de "Rutas en vivo".
   resources/js/rutas-en-vivo.js consulta cada 5 s. Pausa el sondeo con la pestaña
   oculta (document.visibilityState) y sube a 15 s; evalúa Pusher (ya integrado,
   sin configurar en producción) para empujar cambios.

9. Error de consola al navegar.
   panel-control.js (cargarConductores) registra como console.error las peticiones
   canceladas al salir de la página. Ignora AbortError.

10. Funciones de Firebase del panel (firebase-functions/).
    Sus triggers no declaran `database`, así que escuchan la base "(default)" y
    nunca se disparan en producción. Si se siguen usando (puente a Pusher),
    agrega database: "default"; si no, propón retirarlas. Elimina o marca como
    obsoleto firestore.rules.endurecidas (la fuente de verdad está en la app).

11. Pantalla de configuración operativa (opcional, pregúntame antes).
    Página en Filament para editar config/operacion (maxParadasPorRuta,
    minutosPorVisita, horasLiberacionPendiente) con validación de rangos.

## Reglas de trabajo
- Commits en español: "Tipo (Módulo): descripción" (Fixed, Added, Changed).
- Nada de escrituras en Firestore de producción sin mostrarme antes qué y cuántos
  documentos cambian. Para probar en producción, usa datos marcados "QA" y bórralos
  al terminar.
- Al final de cada tarea dime qué probaste y qué no pudiste probar.
```

---

## Notas para ti

- Las tareas 1, 2 y 3 son las de mayor impacto (datos mal mostrados y costo).
- La 4 requiere confirmar con el cliente el significado de las columnas del reporte.
- La 11 es una mejora opcional: hoy `config/operacion` se edita desde la consola
  de Firebase.
