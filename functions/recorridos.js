/**
 * Lógica pura de la vigilancia de recorridos (sin Firebase), para probarla.
 *
 * Un recorrido `active` significa "el conductor está navegando ahora". Si el
 * servidor deja de recibir la señal de vida de driver_tracking por más de
 * `minutosSinSenal`, el recorrido se pausa (motivo 'sin_senal') y sus entregas
 * `enRuta` regresan a `pendiente`.
 */

const MINUTO_MS = 60 * 1000;

/**
 * @param {object} p
 * @param {number} p.ahoraMs              hora actual
 * @param {number|null} p.ultimaSenalMs   ultimaSenalMs() de driver_tracking (null si no hay o está cerrado)
 * @param {number|null} p.conectadoDesdeMs la conexión más reciente: max(startedAt, resumedAt)
 * @param {number} p.minutosSinSenal      umbral (config/operacion.minutosSinSenalParaPausar)
 * @returns {boolean}
 */
function debePausarPorSenal({ ahoraMs, ultimaSenalMs, conectadoDesdeMs, minutosSinSenal }) {
  // Sin documento de seguimiento se cuenta desde que se conectó: un recorrido
  // recién iniciado tiene margen para enviar su primera señal.
  const referencia = Math.max(ultimaSenalMs ?? 0, conectadoDesdeMs ?? 0);
  if (!referencia) return true; // activo sin señal ni hora de conexión: dato incoherente
  return ahoraMs - referencia > minutosSinSenal * MINUTO_MS;
}

/**
 * Última señal de vida de un documento de driver_tracking (sus datos, o
 * undefined si no existe). Un documento de cierre (`connected: false`, app ≥
 * 1.5.0 o esta misma función) NO es señal: su `timestamp` es la hora en que se
 * desconectó, no una señal del teléfono.
 * @param {object|undefined} datos
 * @returns {number|null}
 */
function ultimaSenalMs(datos) {
  if (!datos || datos.connected === false) return null;
  return aMs(datos.timestamp) ?? aMs(datos.lastUpdated);
}

/** Milisegundos de un Timestamp de Firestore, Date, texto ISO o null. */
function aMs(valor) {
  if (valor == null) return null;
  if (typeof valor.toMillis === "function") return valor.toMillis();
  if (valor instanceof Date) return valor.getTime();
  if (typeof valor === "string") {
    const ms = Date.parse(valor);
    return Number.isNaN(ms) ? null : ms;
  }
  return null;
}

module.exports = { debePausarPorSenal, ultimaSenalMs, aMs, MINUTO_MS };
