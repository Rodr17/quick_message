/**
 * Lógica pura de planeación de rutas (sin Firebase ni red), para poder probarla.
 *
 *   seleccionarParadas → qué entregas entran al plan de la jornada (máx. N)
 *   ordenarParadas     → orden de visita: vecino más cercano + mejora 2-opt
 *   huellaPlan         → identifica un conjunto de entregas para reutilizar planes
 *   bloquesParaTrazo   → divide las paradas en bloques para la Routes API
 */

const crypto = require("crypto");

const RADIO_TIERRA_M = 6371008.8;
const PESO_PRIORIDAD = { alta: 0, media: 1, baja: 2 };

/** Distancia en metros entre dos puntos {lat, lng} (fórmula de Haversine). */
function distanciaM(a, b) {
  const rad = (g) => (g * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * RADIO_TIERRA_M * Math.asin(Math.min(1, Math.sqrt(h)));
}

/**
 * Elige las entregas de la jornada: prioridad (alta → baja), luego vencimiento
 * más próximo y, en empate, cercanía al conductor. Desempate final por id para
 * que el resultado sea determinista.
 *
 * @param {Array<{id:string, lat:number, lng:number, prioridad?:string, vencimientoMs?:number}>} entregas
 * @param {{lat:number, lng:number}} origen
 * @param {number} maximo
 */
function seleccionarParadas(entregas, origen, maximo) {
  return [...entregas]
    .map((e) => ({ ...e, _dist: distanciaM(origen, e) }))
    .sort((a, b) =>
      (PESO_PRIORIDAD[a.prioridad] ?? 1) - (PESO_PRIORIDAD[b.prioridad] ?? 1) ||
      (a.vencimientoMs ?? Infinity) - (b.vencimientoMs ?? Infinity) ||
      a._dist - b._dist ||
      a.id.localeCompare(b.id))
    .slice(0, Math.max(0, maximo))
    .map(({ _dist, ...e }) => e);
}

/** Longitud total de un recorrido abierto que empieza en `origen`. */
function longitudRecorrido(origen, paradas) {
  let total = 0;
  let previo = origen;
  for (const p of paradas) {
    total += distanciaM(previo, p);
    previo = p;
  }
  return total;
}

/**
 * Orden de visita que minimiza la distancia: vecino más cercano desde el
 * origen y después 2-opt (invierte tramos mientras eso acorte el recorrido).
 * Para 40 paradas son milisegundos y no cuesta nada de Google.
 */
function ordenarParadas(origen, paradas) {
  if (paradas.length <= 2) {
    return [...paradas].sort((a, b) => distanciaM(origen, a) - distanciaM(origen, b));
  }

  // 1. Vecino más cercano
  const pendientes = [...paradas];
  const ruta = [];
  let actual = origen;
  while (pendientes.length) {
    let mejor = 0;
    for (let i = 1; i < pendientes.length; i++) {
      if (distanciaM(actual, pendientes[i]) < distanciaM(actual, pendientes[mejor])) mejor = i;
    }
    actual = pendientes.splice(mejor, 1)[0];
    ruta.push(actual);
  }

  // 2. Mejora 2-opt sobre recorrido abierto (el origen queda fijo)
  const punto = (i) => (i < 0 ? origen : ruta[i]);
  let mejoro = true;
  let vueltas = 0;
  while (mejoro && vueltas++ < 50) {
    mejoro = false;
    for (let i = 0; i < ruta.length - 1; i++) {
      for (let k = i + 1; k < ruta.length; k++) {
        const antes = distanciaM(punto(i - 1), ruta[i]) +
          (k + 1 < ruta.length ? distanciaM(ruta[k], ruta[k + 1]) : 0);
        const despues = distanciaM(punto(i - 1), ruta[k]) +
          (k + 1 < ruta.length ? distanciaM(ruta[i], ruta[k + 1]) : 0);
        if (despues + 1e-6 < antes) {
          ruta.splice(i, k - i + 1, ...ruta.slice(i, k + 1).reverse());
          mejoro = true;
        }
      }
    }
  }
  return ruta;
}

/** Huella estable del conjunto de entregas (sin importar el orden). */
function huellaPlan(ids) {
  return crypto.createHash("sha256").update([...ids].sort().join("|")).digest("hex").slice(0, 32);
}

/**
 * Divide el recorrido en bloques para la Routes API. Cada bloque va del último
 * punto del bloque anterior a hasta `paradasPorBloque` paradas (las últimas
 * `paradasPorBloque - 1` como intermedias y la última como destino). Con 11
 * paradas por bloque cada solicitud lleva 10 intermedias: tarifa Essentials.
 */
function bloquesParaTrazo(origen, paradas, paradasPorBloque = 11) {
  const bloques = [];
  let inicio = origen;
  for (let i = 0; i < paradas.length; i += paradasPorBloque) {
    const tramo = paradas.slice(i, i + paradasPorBloque);
    bloques.push({ origen: inicio, intermedias: tramo.slice(0, -1), destino: tramo[tramo.length - 1] });
    inicio = tramo[tramo.length - 1];
  }
  return bloques;
}

module.exports = {
  distanciaM,
  seleccionarParadas,
  ordenarParadas,
  longitudRecorrido,
  huellaPlan,
  bloquesParaTrazo,
};
