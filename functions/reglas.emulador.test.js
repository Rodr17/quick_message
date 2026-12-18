// Pruebas de firestore.rules contra el emulador: reproducen CADA escritura que
// hace la app (mismos campos que lib/data/*.dart y lib/services/*.dart).
// Si la app agrega una escritura nueva, debe agregarse aquí su caso.
//
//   cd functions && npm run test:reglas   (emulador en 127.0.0.1:8089)

const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, addDoc, deleteDoc, collection, writeBatch,
  runTransaction, serverTimestamp, deleteField, arrayUnion, Timestamp,
} = require('firebase/firestore');

const CONDUCTOR = 'conductor-a';
const OTRO = 'conductor-b';
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'reglas-quick-message',
    firestore: {
      rules: fs.readFileSync(process.env.REGLAS || path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8089,
    },
  });
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

const db = (uid = CONDUCTOR) => env.authenticatedContext(uid).firestore();

/** Documentos como los escribe el panel (Admin SDK, sin reglas). */
async function sembrar(docs) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    for (const [ruta, datos] of Object.entries(docs)) await setDoc(doc(fs, ruta), datos);
  });
}

const entrega = (extra = {}) => ({
  debtorName: 'Deudor QA', address: 'Calle 1', latitude: 25.6, longitude: -100.3,
  payment: 10, deliveryType: 'visita', priority: 'media', importId: 'imp-1',
  createdAt: Timestamp.now(), assignedAt: Timestamp.now(), ...extra,
});

const completion = {
  receiverName: 'Ana', receiverPhone: '1111111111', notes: 'sin gente',
  qrScanned: 'QR-123', photoEvidenceUrl: 'https://x/evidence.jpg',
  visitResult: 'NO SE PUDO COMPROBAR', completedAt: Timestamp.now(),
  captura: { lat: 25.6, lng: -100.3, accuracy: 8, capturedAt: Timestamp.now(), distanciaDomicilioMetros: 12 },
};

// DeliveryRepository.complete
const completar = (fs, id) => updateDoc(doc(fs, 'deliveries', id), {
  status: 'entregada', completedAt: serverTimestamp(), completion,
});

// PaymentRepository.createPending
const crearPago = (fs, deliveryId, driverId = CONDUCTOR, amount = 10) => addDoc(collection(fs, 'payments'), {
  deliveryId, driverId, amount, deliveryType: 'visita', status: 'pending',
  createdAt: serverTimestamp(), paidAt: null,
});

const evento = (tipo, motivo) => ({ tipo, en: Timestamp.now(), origen: 'app', ...(motivo ? { motivo } : {}) });

// ---------------------------------------------------------------- entregas

test('aceptar una entrega disponible (transacción)', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'disponible' }) });
  const fs = db();
  await assertSucceeds(runTransaction(fs, async (tx) => {
    const ref = doc(fs, 'deliveries', 'd1');
    await tx.get(ref);
    tx.update(ref, { status: 'pendiente', driverId: CONDUCTOR, acceptedAt: serverTimestamp() });
  }));
});

test('no puede aceptar asignándosela a otro conductor', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'disponible' }) });
  await assertFails(updateDoc(doc(db(), 'deliveries', 'd1'), {
    status: 'pendiente', driverId: OTRO, acceptedAt: serverTimestamp(),
  }));
});

// Registrar la visita exige estar conectado (app ≥ 1.4.0): la entrega es del
// recorrido (routeId) y el recorrido está active, o paused por sin_senal.
const rutaR1 = (extra = {}) => ({
  driverId: CONDUCTOR, version: 2, status: 'active', currentDeliveryIndex: 0,
  deliveryIds: ['d1', 'd2', 'd3', 'd4', 'd5'], createdAt: Timestamp.now(), events: [], ...extra,
});

test('CASO REPORTADO: sin recorrido no puede registrar la visita de una entrega pendiente', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR }) });
  await assertFails(completar(db(), 'd1'));
});

test('registrar varias visitas seguidas conectado (la 2.ª, 3.ª… también pasan) + sus pagos', async () => {
  const ids = ['d1', 'd2', 'd3', 'd4', 'd5'];
  await sembrar({
    'driver_routes/r1': rutaR1(),
    ...Object.fromEntries(ids.map((id) => [`deliveries/${id}`,
      entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'r1' })])),
  });
  const fs = db();
  for (const id of ids) {
    await assertSucceeds(completar(fs, id));
    await assertSucceeds(crearPago(fs, id));
  }
});

test('con el recorrido pausado por el conductor NO puede registrar la visita', async () => {
  await sembrar({
    'driver_routes/r1': rutaR1({ status: 'paused', pauseReason: 'conductor' }),
    'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR, routeId: 'r1', routeOrder: 3 }),
  });
  await assertFails(completar(db(), 'd1'));
});

test('con el recorrido pausado por sin_senal SÍ entra la visita guardada sin red', async () => {
  await sembrar({
    'driver_routes/r1': rutaR1({ status: 'paused', pauseReason: 'sin_senal' }),
    'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR, routeId: 'r1' }),
  });
  await assertSucceeds(completar(db(), 'd1'));
});

test('registrar la visita en recorrido activo (enRuta)', async () => {
  await sembrar({
    'driver_routes/r1': rutaR1(),
    'deliveries/d1': entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'r1' }),
  });
  await assertSucceeds(completar(db(), 'd1'));
});

test('no puede registrar si el recorrido no incluye la entrega, está completado o es de otro', async () => {
  await sembrar({
    'driver_routes/r1': rutaR1({ deliveryIds: ['d2'] }),
    'driver_routes/r2': rutaR1({ status: 'completed', deliveryIds: ['d1'] }),
    'driver_routes/r3': rutaR1({ driverId: OTRO, deliveryIds: ['d1'] }),
    'deliveries/d1': entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'r1' }),
    'deliveries/d2': entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'r2' }),
    'deliveries/d3': entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'r3' }),
    'deliveries/d4': entrega({ status: 'enRuta', driverId: CONDUCTOR, routeId: 'no-existe' }),
  });
  const fs = db();
  for (const id of ['d1', 'd2', 'd3', 'd4']) await assertFails(completar(fs, id));
});

test('no puede registrar la visita de una entrega de otro conductor', async () => {
  await sembrar({
    'driver_routes/r1': rutaR1(),
    'deliveries/d1': entrega({ status: 'enRuta', driverId: OTRO, routeId: 'r1' }),
  });
  await assertFails(completar(db(), 'd1'));
});

test('no puede registrar la visita de una entrega disponible (sin aceptar)', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'disponible' }) });
  await assertFails(completar(db(), 'd1'));
});

test('no puede cambiar datos de la entrega al registrar la visita', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR }) });
  await assertFails(updateDoc(doc(db(), 'deliveries', 'd1'), {
    status: 'entregada', completedAt: serverTimestamp(), completion, payment: 999,
  }));
});

test('no puede reabrir una entrega ya entregada', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'entregada', driverId: CONDUCTOR, completion }) });
  await assertFails(updateDoc(doc(db(), 'deliveries', 'd1'), { status: 'pendiente' }));
});

test('no puede crear ni borrar entregas', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR }) });
  await assertFails(setDoc(doc(db(), 'deliveries', 'nueva'), entrega({ status: 'pendiente', driverId: CONDUCTOR })));
  await assertFails(deleteDoc(doc(db(), 'deliveries', 'd1')));
});

test('orden de ruta sin cambiar estado (apps ≤ 1.0.2)', async () => {
  await sembrar({ 'deliveries/d1': entrega({ status: 'pendiente', driverId: CONDUCTOR }) });
  await assertSucceeds(updateDoc(doc(db(), 'deliveries', 'd1'), { routeId: 'r1', routeOrder: 1 }));
});

// ---------------------------------------------------------------- recorridos

const plan = (extra = {}) => ({
  driverId: CONDUCTOR, version: 2, status: 'planned', currentDeliveryIndex: 0,
  deliveryIds: ['d1', 'd2', 'd3'], createdAt: Timestamp.now(), events: [], ...extra,
});

async function sembrarRecorrido(estadoEntregas, extraPlan = {}) {
  await sembrar({
    'driver_routes/r1': plan(extraPlan),
    ...Object.fromEntries(['d1', 'd2', 'd3'].map((id, i) => [`deliveries/${id}`,
      entrega({ status: estadoEntregas[i], driverId: CONDUCTOR, routeId: 'r1', routeOrder: i + 1 })])),
  });
}

// RouteRepository.activate
const conectar = (fs, firstStart, ids) => {
  const b = writeBatch(fs);
  b.update(doc(fs, 'driver_routes', 'r1'), {
    status: 'active',
    [firstStart ? 'startedAt' : 'resumedAt']: serverTimestamp(),
    lastActivityAt: serverTimestamp(),
    pauseReason: deleteField(),
    events: arrayUnion(evento(firstStart ? 'iniciado' : 'reanudado')),
  });
  for (const id of ids) b.update(doc(fs, 'deliveries', id), { status: 'enRuta' });
  return b.commit();
};

// RouteRepository.pause
const pausar = (fs, motivo, ids) => {
  const b = writeBatch(fs);
  b.update(doc(fs, 'driver_routes', 'r1'), {
    status: 'paused', pausedAt: serverTimestamp(), pauseReason: motivo,
    lastActivityAt: serverTimestamp(), events: arrayUnion(evento('pausado', motivo)),
  });
  for (const id of ids) b.update(doc(fs, 'deliveries', id), { status: 'pendiente' });
  return b.commit();
};

test('recorrido completo: conectar, avanzar, pausar, continuar, completar visitas y terminar', async () => {
  await sembrarRecorrido(['pendiente', 'pendiente', 'pendiente']);
  const fs = db();
  await assertSucceeds(conectar(fs, true, ['d1', 'd2', 'd3']));
  await assertSucceeds(completar(fs, 'd1'));
  await assertSucceeds(crearPago(fs, 'd1'));
  await assertSucceeds(updateDoc(doc(fs, 'driver_routes', 'r1'), { currentDeliveryIndex: 1, lastActivityAt: serverTimestamp() }));
  await assertSucceeds(pausar(fs, 'conductor', ['d2', 'd3']));
  // desconectado ya no puede registrar; al continuar, sí
  await assertFails(completar(fs, 'd2'));
  await assertSucceeds(conectar(fs, false, ['d2', 'd3']));
  await assertSucceeds(completar(fs, 'd2'));
  await assertSucceeds(crearPago(fs, 'd2'));
  await assertSucceeds(completar(fs, 'd3'));
  await assertSucceeds(updateDoc(doc(fs, 'driver_routes', 'r1'), {
    status: 'completed', completedAt: serverTimestamp(), lastActivityAt: serverTimestamp(),
    events: arrayUnion(evento('completado')),
  }));
});

test('cerrar sesión con el recorrido activo pausa con cierre_sesion', async () => {
  await sembrarRecorrido(['enRuta', 'enRuta', 'entregada'], { status: 'active' });
  await assertSucceeds(pausar(db(), 'cierre_sesion', ['d1', 'd2']));
});

test('reconectar tras sin_senal aunque alguna entrega ya esté enRuta', async () => {
  await sembrarRecorrido(['enRuta', 'pendiente', 'pendiente'], { status: 'paused', pauseReason: 'sin_senal' });
  await assertSucceeds(conectar(db(), false, ['d1', 'd2', 'd3']));
});

test('guardar progreso de un plan que el servidor marcó reemplazada, sin revivirlo', async () => {
  await sembrarRecorrido(['enRuta', 'enRuta', 'enRuta'], { status: 'reemplazada' });
  const fs = db();
  await assertSucceeds(updateDoc(doc(fs, 'driver_routes', 'r1'), { currentDeliveryIndex: 2, lastActivityAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(fs, 'driver_routes', 'r1'), { status: 'active' }));
});

test('no puede tocar el recorrido de otro conductor ni ponerle reemplazada', async () => {
  await sembrarRecorrido(['pendiente', 'pendiente', 'pendiente']);
  await assertFails(updateDoc(doc(db(OTRO), 'driver_routes', 'r1'), { currentDeliveryIndex: 1 }));
  await assertFails(updateDoc(doc(db(), 'driver_routes', 'r1'), { status: 'reemplazada' }));
});

// ---------------------------------------------------------------- pagos

test('no puede crear un pago de una entrega no entregada, ajena o con otro monto', async () => {
  await sembrar({
    'deliveries/p': entrega({ status: 'pendiente', driverId: CONDUCTOR }),
    'deliveries/e': entrega({ status: 'entregada', driverId: CONDUCTOR, completion }),
    'deliveries/x': entrega({ status: 'entregada', driverId: OTRO, completion }),
  });
  const fs = db();
  await assertFails(crearPago(fs, 'p'));
  await assertFails(crearPago(fs, 'e', CONDUCTOR, 999));
  await assertFails(crearPago(fs, 'x'));
  await assertSucceeds(crearPago(fs, 'e'));
});

// ---------------------------------------------------------------- seguimiento y perfil

test('seguimiento en vivo: escribir, señal de vida, cerrar y reabrir el propio', async () => {
  const fs = db();
  const ref = doc(fs, 'driver_tracking', CONDUCTOR);
  await assertSucceeds(setDoc(ref, { driverId: CONDUCTOR, latitude: 25.6, longitude: -100.3, timestamp: serverTimestamp() }));
  await assertSucceeds(updateDoc(ref, { timestamp: serverTimestamp(), lastUpdated: new Date().toISOString() }));
  // TrackingService (1.4.0): avance del recorrido, batería, versión
  await assertSucceeds(setDoc(ref, {
    driverId: CONDUCTOR, routeId: 'r1', latitude: 25.6, longitude: -100.3, heading: 90, speed: 4, accuracy: 6,
    timestamp: serverTimestamp(), lastUpdated: new Date().toISOString(),
    routeStatus: 'active', progress: { visited: 1, total: 3 }, nextDeliveryId: 'd2',
    lastVisitAt: Timestamp.now(), battery: 55, appVersion: '1.4.0',
  }, { merge: true }));
  // Cerrar (1.5.0, TrackingService.clearTracking): ya no se borra
  await assertSucceeds(setDoc(ref, {
    connected: false, routeStatus: 'paused', disconnectReason: 'conductor',
    disconnectedAt: serverTimestamp(), timestamp: serverTimestamp(), lastPositionAt: Timestamp.now(),
    speed: deleteField(), heading: deleteField(),
  }, { merge: true }));
  await assertSucceeds(setDoc(ref, {
    connected: false, routeStatus: 'completed', disconnectReason: 'completado',
    disconnectedAt: serverTimestamp(), timestamp: serverTimestamp(),
    speed: deleteField(), heading: deleteField(), status: 'completed', routeCompletedAt: serverTimestamp(),
  }, { merge: true }));
  // Reabrir al conectarse (setRouteActive)
  await assertSucceeds(setDoc(ref, {
    driverId: CONDUCTOR, routeId: 'r1', connected: true, routeStatus: 'active', status: 'en_route',
    routeStartedAt: serverTimestamp(), timestamp: serverTimestamp(),
    disconnectedAt: deleteField(), disconnectReason: deleteField(), lastPositionAt: deleteField(),
  }, { merge: true }));
  await assertFails(setDoc(doc(fs, 'driver_tracking', OTRO), { connected: false, timestamp: serverTimestamp() }, { merge: true }));
  await assertFails(setDoc(doc(fs, 'driver_tracking', OTRO), { latitude: 1 }));
});

test('perfil: crear y editar el propio sin campos privilegiados', async () => {
  const fs = db();
  const ref = doc(fs, 'users', CONDUCTOR);
  await assertSucceeds(setDoc(ref, { id: CONDUCTOR, name: 'QA', email: 'qa@x.com' }));
  await assertSucceeds(updateDoc(ref, { name: 'QA 2', phone: '8111111111' }));
  await assertSucceeds(getDoc(ref));
  await assertFails(updateDoc(ref, { role: 'admin' }));
  await assertFails(getDoc(doc(fs, 'users', OTRO)));
});

// ---------------------------------------------------------------- actualizaciones

test('versión publicada: cualquiera la lee (también sin sesión), nadie la escribe desde la app', async () => {
  await sembrar({
    'config/app_version': { version: '1.1.0', build: 9 },
    'config/app_version_qa': { version: '1.2.0', build: 11 },
    'config/operacion': { maxParadasPorRuta: 40 },
  });
  const anonimo = env.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(anonimo, 'config', 'app_version')));
  await assertSucceeds(getDoc(doc(anonimo, 'config', 'app_version_qa')));
  await assertFails(setDoc(doc(db(), 'config', 'app_version_qa'), { version: '9.9.9' }));
  await assertSucceeds(getDoc(doc(db(), 'config', 'app_version')));
  await assertFails(setDoc(doc(db(), 'config', 'app_version'), { version: '9.9.9' }));
  await assertFails(updateDoc(doc(db(), 'config', 'app_version'), { minimaRequerida: '0.0.0' }));
  // el resto de config sigue cerrado
  await assertFails(getDoc(doc(anonimo, 'config', 'operacion')));
  await assertFails(getDoc(doc(db(), 'config', 'operacion')));
});

test('el conductor reporta su versión instalada en su perfil (UpdateRepository)', async () => {
  await sembrar({ [`users/${CONDUCTOR}`]: { id: CONDUCTOR, name: 'QA' }, [`users/${OTRO}`]: { id: OTRO } });
  await assertSucceeds(updateDoc(doc(db(), 'users', CONDUCTOR), {
    appVersion: '1.1.0', appBuild: 9, appVersionAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(db(), 'users', OTRO), { appVersion: '1.1.0' }));
});
