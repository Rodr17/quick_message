// node --test recorridos.test.js
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { debePausarPorSenal, aMs, MINUTO_MS } = require("./recorridos");

const ahora = Date.parse("2026-12-06T18:00:00Z");
const hace = (min) => ahora - min * MINUTO_MS;
const base = { ahoraMs: ahora, minutosSinSenal: 10 };

test("con señal reciente no se pausa", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: hace(1), conectadoDesdeMs: hace(120) }), false);
});

test("sin señal por más de 10 min se pausa", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: hace(11), conectadoDesdeMs: hace(120) }), true);
});

test("en el umbral exacto todavía no se pausa", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: hace(10), conectadoDesdeMs: hace(120) }), false);
});

test("recién conectado sin documento de seguimiento tiene margen", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: null, conectadoDesdeMs: hace(3) }), false);
});

test("conectado hace mucho y sin documento de seguimiento se pausa", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: null, conectadoDesdeMs: hace(30) }), true);
});

test("una reanudación reciente cuenta aunque la señal vieja sea de antes de pausar", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: hace(300), conectadoDesdeMs: hace(2) }), false);
});

test("sin ninguna hora de referencia se considera incoherente y se pausa", () => {
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: null, conectadoDesdeMs: null }), true);
});

test("aMs acepta Timestamp, Date, ISO y null", () => {
  assert.equal(aMs({ toMillis: () => 123 }), 123);
  assert.equal(aMs(new Date(456)), 456);
  assert.equal(aMs("2026-12-06T18:00:00Z"), ahora);
  assert.equal(aMs("no es fecha"), null);
  assert.equal(aMs(null), null);
});

test("ultimaSenalMs: un seguimiento cerrado (connected: false) no es señal aunque su timestamp sea reciente", () => {
  const { ultimaSenalMs } = require("./recorridos");
  const reciente = new Date(hace(1));
  assert.equal(ultimaSenalMs({ connected: false, timestamp: reciente }), null);
  assert.equal(ultimaSenalMs({ connected: true, timestamp: reciente }), reciente.getTime());
  // Apps < 1.5.0 no escriben `connected`: cuenta como abierto.
  assert.equal(ultimaSenalMs({ timestamp: reciente }), reciente.getTime());
  assert.equal(ultimaSenalMs({ lastUpdated: reciente.toISOString() }), reciente.getTime());
  assert.equal(ultimaSenalMs(undefined), null);
  // Y entonces se pausa contando desde la conexión.
  assert.equal(debePausarPorSenal({ ...base, ultimaSenalMs: ultimaSenalMs({ connected: false, timestamp: reciente }), conectadoDesdeMs: hace(60) }), true);
});
