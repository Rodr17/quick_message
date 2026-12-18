// Prueba de integración de vigilarRecorridos contra el emulador de Firestore.
// Requiere el emulador en 127.0.0.1:8089:
//   FIRESTORE_EMULATOR_HOST=127.0.0.1:8089 node --test vigilarRecorridos.emulador.test.js
const { test, before } = require("node:test");
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-vigilancia";
process.env.FIRESTORE_DATABASE_ID = "default";
const fft = require("firebase-functions-test")({ projectId: "demo-vigilancia" });
const funciones = require("./index");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const db = getFirestore("default");

const minutos = (m) => Timestamp.fromMillis(Date.now() - m * 60 * 1000);
const senalC1 = minutos(30); // última señal del teléfono de c1
const lastPositionC5 = minutos(20);

before(async () => {
  const escribir = (p, d) => db.doc(p).set(d);
  await Promise.all([
    // Sin señal hace 30 min → se pausa
    escribir("driver_routes/sinSenal", { driverId: "c1", status: "active", startedAt: minutos(60) }),
    escribir("driver_tracking/c1", {
      connected: true, routeId: "sinSenal", latitude: 25.6, longitude: -100.3, speed: 4, heading: 90,
      battery: 40, appVersion: "1.5.0", timestamp: senalC1,
    }),
    escribir("deliveries/e1", { status: "enRuta", routeId: "sinSenal", driverId: "c1" }),
    escribir("deliveries/e2", { status: "entregada", routeId: "sinSenal", driverId: "c1" }),
    // Con señal hace 1 min → sigue activo
    escribir("driver_routes/conSenal", { driverId: "c2", status: "active", startedAt: minutos(60) }),
    escribir("driver_tracking/c2", { timestamp: minutos(1) }),
    escribir("deliveries/e3", { status: "enRuta", routeId: "conSenal", driverId: "c2" }),
    // Recién reanudado, sin documento de seguimiento aún → margen
    escribir("driver_routes/reciente", { driverId: "c3", status: "active", startedAt: minutos(300), resumedAt: minutos(2) }),
    // Seguimiento cerrado hace 1 min (connected: false) con el recorrido aún
    // activo (la pausa no llegó): su timestamp NO cuenta como señal → se pausa
    escribir("driver_routes/cerrado", { driverId: "c5", status: "active", startedAt: minutos(60) }),
    escribir("driver_tracking/c5", {
      connected: false, routeStatus: "paused", disconnectReason: "conductor",
      lastPositionAt: lastPositionC5, latitude: 25.7, longitude: -100.4, timestamp: minutos(1),
    }),
    // Ya pausado por el conductor → no se toca
    escribir("driver_routes/pausado", { driverId: "c4", status: "paused", pauseReason: "conductor" }),
  ]);
});

test("pausa solo los recorridos activos sin señal y regresa sus entregas a pendiente", async () => {
  await fft.wrap(funciones.vigilarRecorridos)({});

  const ruta = (id) => db.doc(`driver_routes/${id}`).get().then((d) => d.data());
  const entrega = (id) => db.doc(`deliveries/${id}`).get().then((d) => d.get("status"));

  const pausada = await ruta("sinSenal");
  assert.equal(pausada.status, "paused");
  assert.equal(pausada.pauseReason, "sin_senal");
  assert.ok(pausada.pausedAt);
  assert.equal(pausada.events.at(-1).origen, "servidor");
  assert.equal(await entrega("e1"), "pendiente");
  assert.equal(await entrega("e2"), "entregada");
  // El seguimiento NO se borra: queda cerrado con la última posición.
  const seguimiento = (await db.doc("driver_tracking/c1").get()).data();
  assert.equal(seguimiento.connected, false);
  assert.equal(seguimiento.routeStatus, "paused");
  assert.equal(seguimiento.disconnectReason, "sin_senal");
  assert.ok(seguimiento.disconnectedAt);
  assert.ok(Date.now() - seguimiento.timestamp.toMillis() < 60 * 1000, "timestamp nuevo: el panel lo detecta");
  assert.equal(seguimiento.lastPositionAt.toMillis(), senalC1.toMillis(), "lastPositionAt = su última señal");
  assert.equal(seguimiento.latitude, 25.6);
  assert.equal(seguimiento.longitude, -100.3);
  assert.equal(seguimiento.routeId, "sinSenal");
  assert.equal(seguimiento.battery, 40);
  assert.equal(seguimiento.appVersion, "1.5.0");
  assert.equal("speed" in seguimiento, false);
  assert.equal("heading" in seguimiento, false);

  // Un seguimiento ya cerrado con timestamp reciente no cuenta como señal.
  assert.equal((await ruta("cerrado")).status, "paused");
  const cerrado = (await db.doc("driver_tracking/c5").get()).data();
  assert.equal(cerrado.disconnectReason, "sin_senal");
  assert.equal(cerrado.lastPositionAt.toMillis(), lastPositionC5.toMillis(), "conserva su lastPositionAt");

  assert.equal((await ruta("conSenal")).status, "active");
  assert.equal(await entrega("e3"), "enRuta");
  assert.equal((await ruta("reciente")).status, "active");
  assert.equal((await ruta("pausado")).pauseReason, "conductor");
});

test("es idempotente: una segunda corrida no cambia nada ni duplica eventos", async () => {
  const antes = (await db.doc("driver_routes/sinSenal").get()).data();
  await fft.wrap(funciones.vigilarRecorridos)({});
  const despues = (await db.doc("driver_routes/sinSenal").get()).data();
  assert.equal(despues.events.length, antes.events.length);
  assert.deepEqual(despues.pausedAt, antes.pausedAt);
});
