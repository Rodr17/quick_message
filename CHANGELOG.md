# Novedades de Quick Message

Lo que se escribe aquí es lo que ve el conductor en "Qué hay de nuevo" al
actualizar (ver docs/ACTUALIZACIONES.md). Reglas:

- Una sección por versión: `## X.Y.Z — AAAA-MM-DD`, la más nueva arriba.
- De 1 a 5 viñetas por versión, solo lo más importante y en lenguaje del
  conductor (qué cambia para él), no detalles técnicos.
- Major y minor obligan a actualizar. Un patch es opcional; para forzarlo
  (corrección urgente) agrega `(urgente)` al final del título.
- El CI no publica si falta la sección de la versión del tag.

## 1.5.0 — 2026-12-18
- La oficina ve al momento cuando te desconectas, cierras sesión o terminas tu recorrido, con el último lugar donde estuviste

## 1.4.0 — 2026-12-17
- Para registrar una visita primero toca "Iniciar navegación": así la oficina te ve en el mapa mientras trabajas
- Tu ubicación se sigue enviando aunque abras Google Maps o apagues la pantalla; verás la notificación "Quick Message · En servicio" mientras estés conectado
- Al desconectarte deja de compartirse tu ubicación y la notificación desaparece

## 1.3.0 — 2026-12-16
- Al abrir el mapa ves tus entregas cercanas sin tener que alejarlo
- El detalle de cada entrega muestra su estado real: Pendiente, En progreso o Entregado
- Fechas y horas en español en el historial de entregas y de pagos

## 1.2.0 — 2026-12-15
- La app se actualiza sola: avisa cuando hay una versión nueva. Solo versiones mayores y menores, parches opcionales

## 1.1.0 — 2026-12-15
- La app se actualiza sola: avisa cuando hay una versión nueva y la instala sin pasar por la tienda
- Ves tu versión instalada al pie del inicio de sesión y de tu perfil
- Si llega una actualización mientras guardas una visita, espera a que termine de guardarse

## 1.0.7 — 2026-12-14
- Mensajes de error claros cuando una visita no se puede guardar, sin texto técnico
- Las visitas se registran aunque el recorrido esté pausado o la entrega no esté en el plan del día

## 1.0.6 — 2026-12-05
- "Iniciar navegación" te conecta al recorrido y "Desconectarme" lo pausa sin perder tu avance
- "Continuar recorrido" retoma desde la parada donde te quedaste
- Si pierdes la señal por más de 10 minutos, el recorrido se pausa y se reanuda solo al volver

## 1.0.5 — 2026-12-05
- Tu tarjeta bancaria se guarda cifrada
- Avisos claros cuando falla la navegación, con la opción de abrir Google Maps

## 1.0.3 — 2026-12-01
- La ruta del día se calcula en el servidor: el mapa abre al instante y navegas parada por parada
