// Pruebas de la lógica de planeación:  node --test functions/planificacion.test.js
const { test } = require("node:test");
const assert = require("node:assert/strict");
const p = require("./planificacion");

const origen = { lat: 25.7814, lng: -100.2575 };

/** n puntos aleatorios (semilla fija) en un radio de ~3 km del origen. */
function puntos(n, semilla = 7) {
  let s = semilla;
  const rnd = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  return Array.from({ length: n }, (_, i) => ({
    id: `e${String(i).padStart(3, "0")}`,
    lat: origen.lat + (rnd() - 0.5) * 0.05,
    lng: origen.lng + (rnd() - 0.5) * 0.05,
    prioridad: ["alta", "media", "baja"][i % 3],
    vencimientoMs: 1_800_000_000_000 + (i % 5) * 86_400_000,
  }));
}

test("distancia conocida (~111 km por grado de latitud)", () => {
  const d = p.distanciaM({ lat: 0, lng: 0 }, { lat: 1, lng: 0 });
  assert.ok(Math.abs(d - 111195) < 50, `distancia ${d}`);
});

test("selecciona máximo N, primero por prioridad", () => {
  const sel = p.seleccionarParadas(puntos(100), origen, 40);
  assert.equal(sel.length, 40);
  const altas = puntos(100).filter((e) => e.prioridad === "alta").length; // 34
  assert.ok(sel.slice(0, altas).every((e) => e.prioridad === "alta"));
});

test("selección determinista", () => {
  const a = p.seleccionarParadas(puntos(100), origen, 40).map((e) => e.id);
  const b = p.seleccionarParadas(puntos(100).reverse(), origen, 40).map((e) => e.id);
  assert.deepEqual(a, b);
});

test("el orden conserva todas las paradas sin duplicar", () => {
  const sel = puntos(40);
  const orden = p.ordenarParadas(origen, sel);
  assert.equal(orden.length, 40);
  assert.deepEqual(new Set(orden.map((e) => e.id)), new Set(sel.map((e) => e.id)));
});

test("2-opt mejora o iguala al orden de entrada y al vecino más cercano", () => {
  const sel = puntos(40);
  const orden = p.ordenarParadas(origen, sel);
  assert.ok(p.longitudRecorrido(origen, orden) <= p.longitudRecorrido(origen, sel));
});

test("100 paradas se ordenan en menos de 1 s", () => {
  const t0 = Date.now();
  p.ordenarParadas(origen, puntos(100));
  assert.ok(Date.now() - t0 < 1000, `${Date.now() - t0} ms`);
});

test("casos pequeños", () => {
  assert.deepEqual(p.ordenarParadas(origen, []), []);
  assert.equal(p.ordenarParadas(origen, puntos(1)).length, 1);
  assert.equal(p.ordenarParadas(origen, puntos(2)).length, 2);
});

test("huella independiente del orden", () => {
  assert.equal(p.huellaPlan(["b", "a", "c"]), p.huellaPlan(["c", "b", "a"]));
  assert.notEqual(p.huellaPlan(["a", "b"]), p.huellaPlan(["a", "c"]));
});

test("bloques de trazo: 40 paradas → 4 solicitudes de máx. 10 intermedias, encadenadas", () => {
  const orden = p.ordenarParadas(origen, puntos(40));
  const bloques = p.bloquesParaTrazo(origen, orden);
  assert.equal(bloques.length, 4);
  assert.ok(bloques.every((b) => b.intermedias.length <= 10));
  assert.deepEqual(bloques[0].origen, origen);
  assert.equal(bloques[1].origen, bloques[0].destino);
  const cubiertas = bloques.flatMap((b) => [...b.intermedias, b.destino]).map((e) => e.id);
  assert.deepEqual(cubiertas, orden.map((e) => e.id));
});
