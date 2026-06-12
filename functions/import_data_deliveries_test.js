#!/usr/bin/env node
// import_data_deliveries_test.js
// Sube entregas desde un XLSX a Firestore usando Firebase Admin SDK.
//
// Requisitos (una sola vez):
//   cd scripts && npm install xlsx firebase-admin
//
// Uso:
//   node scripts/import_data_deliveries_test.js
//   node scripts/import_data_deliveries_test.js "ruta/al/archivo.xlsx"
//
// Columnas esperadas (en orden):
//   A: Nombre          → debtorName
//   B: Dirección       → address
//   C: Tipo de entrega → deliveryType  (visita | cobranza)
//   D: Prioridad       → priority      (alta | media | baja)
//   E: Coordenadas     → "lat, lng"

'use strict';

const path = require('path');
const fs = require('fs');
const XLSX = require('xlsx');
const admin = require('firebase-admin');

// ── Configuración ──────────────────────────────────────────────────────────────

const XLSX_PATH = process.argv[2]
  ? path.resolve(process.argv[2])
  : path.resolve(__dirname, '..', 'importar-ubicaciones-pruebas.xlsx');

// Ruta al archivo de credenciales de servicio.
// Descárgalo desde Firebase Console → Configuración del proyecto → Cuentas de servicio
const SERVICE_ACCOUNT_PATH = path.resolve(__dirname, 'serviceAccountKey.json');

/** Documentos por WriteBatch (límite Firestore: 100) */
const BATCH_SIZE = 100;

/** Lotes en vuelo simultáneamente */
const MAX_CONCURRENT_BATCHES = 3;

/** Fecha límite por defecto: 30 días desde ahora */
const deadline = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

// ── Inicialización ─────────────────────────────────────────────────────────────

if (!fs.existsSync(SERVICE_ACCOUNT_PATH)) {
  console.error('❌ No se encontró el archivo de credenciales:');
  console.error(`   ${SERVICE_ACCOUNT_PATH}`);
  console.error('');
  console.error('   Descárgalo desde:');
  console.error('   Firebase Console → Configuración del proyecto → Cuentas de servicio → Generar nueva clave privada');
  console.error('   y guárdalo como scripts/serviceAccountKey.json');
  process.exit(1);
}

if (!fs.existsSync(XLSX_PATH)) {
  console.error(`❌ No se encontró el archivo XLSX: ${XLSX_PATH}`);
  process.exit(1);
}

const serviceAccount = JSON.parse(fs.readFileSync(SERVICE_ACCOUNT_PATH, 'utf8'));

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();
const collection = db.collection('deliveries');

// ── Parseo del XLSX ────────────────────────────────────────────────────────────

console.log(`📂 Leyendo archivo: ${XLSX_PATH}`);
const workbook = XLSX.readFile(XLSX_PATH);
const sheetName = workbook.SheetNames[0];
const rows = XLSX.utils.sheet_to_json(workbook.Sheets[sheetName], {
  header: 1,   // array de arrays, sin depender de nombres de columna
  defval: '',
});

// Omitir fila de cabecera
const dataRows = rows.slice(1).filter((r) => String(r[0] ?? '').trim() !== '');
console.log(`📊 Registros encontrados: ${dataRows.length}`);

const validDocs = [];
const parseErrors = [];

for (let i = 0; i < dataRows.length; i++) {
  const row = dataRows[i];
  const rowNumber = i + 2; // 1-indexed + cabecera

  const nombre    = String(row[0] ?? '').trim();
  const direccion = String(row[1] ?? '').trim();
  const tipo      = String(row[2] ?? '').trim().toLowerCase();
  const prioridad = String(row[3] ?? '').trim().toLowerCase();
  const coordStr  = String(row[4] ?? '').trim();

  if (!nombre) {
    parseErrors.push(`Fila ${rowNumber}: Nombre vacío`);
    continue;
  }
  if (!coordStr) {
    parseErrors.push(`Fila ${rowNumber}: Coordenadas vacías`);
    continue;
  }

  const parts = coordStr.split(',');
  if (parts.length < 2) {
    parseErrors.push(`Fila ${rowNumber}: Formato inválido de coordenadas "${coordStr}"`);
    continue;
  }

  const lat = parseFloat(parts[0].trim());
  const lng = parseFloat(parts[1].trim());

  if (isNaN(lat) || isNaN(lng)) {
    parseErrors.push(`Fila ${rowNumber}: Coordenadas no numéricas "${coordStr}"`);
    continue;
  }

  const deliveryType = tipo === 'cobranza' ? 'cobranza' : 'visita';
  const priority = ['alta', 'media', 'baja'].includes(prioridad) ? prioridad : 'media';

  validDocs.push({
    debtorName:   nombre,
    address:      direccion,
    latitude:     lat,
    longitude:    lng,
    deliveryType: deliveryType,
    priority:     priority,
    status:       'disponible',
    driverId:     null,
    assignedAt:   null,
    acceptedAt:   null,
    completedAt:  null,
    completion:   null,
    deadline:     admin.firestore.Timestamp.fromDate(deadline),
    routeId:      null,
    routeOrder:   null,
    createdAt:    admin.firestore.FieldValue.serverTimestamp(),
  });
}

console.log(`   ✅ Filas válidas:  ${validDocs.length}`);
if (parseErrors.length > 0) {
  console.log(`   ⚠️  Errores de parseo: ${parseErrors.length}`);
  parseErrors.forEach((e) => console.log(`      ${e}`));
}

// ── Subida por batches ─────────────────────────────────────────────────────────

/** Divide un array en subarrays de tamaño máximo n */
function chunk(arr, n) {
  const result = [];
  for (let i = 0; i < arr.length; i += n) {
    result.push(arr.slice(i, i + n));
  }
  return result;
}

/** Commiteea un grupo de documentos en un solo WriteBatch */
async function commitBatch(docs) {
  const batch = db.batch();
  for (const doc of docs) {
    batch.set(collection.doc(), doc);
  }
  await batch.commit();
  return docs.length;
}

async function main() {
  const batches = chunk(validDocs, BATCH_SIZE);
  console.log(`\n📦 Lotes a procesar: ${batches.length} (${BATCH_SIZE} docs/lote máx, ${MAX_CONCURRENT_BATCHES} en paralelo)`);

  const start = Date.now();
  let successCount = 0;
  let batchErrors = 0;
  const batchErrorDetails = [];

  for (let i = 0; i < batches.length; i += MAX_CONCURRENT_BATCHES) {
    const concurrentBatches = batches.slice(i, i + MAX_CONCURRENT_BATCHES);

    const results = await Promise.allSettled(
      concurrentBatches.map((docs, idx) => commitBatch(docs).catch((err) => {
        const msg = `Lote ${i + idx + 1}: ${String(err.message ?? err).slice(0, 120)}`;
        batchErrorDetails.push(msg);
        throw err;
      }))
    );

    for (const result of results) {
      if (result.status === 'fulfilled') {
        successCount += result.value;
      } else {
        batchErrors++;
      }
    }

    const processed = Math.min(i + concurrentBatches.length, batches.length);
    const pct = ((processed / batches.length) * 100).toFixed(1);
    console.log(`   📤 Lotes completados: ${processed}/${batches.length} (${pct}%) — docs subidos: ${successCount}`);
  }

  const elapsed = ((Date.now() - start) / 1000).toFixed(1);

  console.log('\n════════════════════════════════════════');
  console.log('📊 Resumen final:');
  console.log(`   ✅ Documentos subidos:  ${successCount}`);
  console.log(`   ⚠️  Errores de parseo:  ${parseErrors.length}`);
  console.log(`   ❌ Lotes fallidos:      ${batchErrors}`);
  console.log(`   ⏱  Tiempo total:        ${elapsed}s`);
  if (batchErrorDetails.length > 0) {
    console.log('\nDetalle de lotes fallidos:');
    batchErrorDetails.forEach((e) => console.log(`   ${e}`));
  }
  console.log('════════════════════════════════════════');
  console.log('🎉 Proceso completado!');
  process.exit(0);
}

main().catch((err) => {
  console.error('❌ Error inesperado:', err);
  process.exit(1);
});
