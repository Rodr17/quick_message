#!/usr/bin/env node
// create_test_user.js
// Crea un usuario de prueba en Firebase Auth + Firestore, sin pasar por el flujo de registro.
//
// Requisitos (una sola vez, desde la carpeta scripts/):
//   npm install firebase-admin
//
// Uso básico (usa los valores por defecto definidos abajo):
//   node scripts/create_test_user.js
//
// Uso con opciones:
//   node scripts/create_test_user.js --email test@example.com --password Test1234! --name "Juan Pérez"
//
// Opciones disponibles:
//   --email          Correo del usuario        (default: test.driver@quickmessage.com)
//   --password       Contraseña                (default: TestDriver123!)
//   --name           Nombre completo           (default: "John Doe")
//   --phone          Teléfono                  (default: +521234567890)
//   --gender         male | female | other     (default: male)
//   --dob            Fecha de nacimiento YYYY-MM-DD (default: 1998-08-15)
//   --card           Incluir tarjeta bancaria de prueba (flag, sin valor)
//   --force          Si el email ya existe, eliminarlo y recrearlo

"use strict";

const path = require("path");
const fs = require("fs");
const admin = require("firebase-admin");

// ── Parseo de argumentos CLI ───────────────────────────────────────────────────

function parseArgs(argv) {
  const args = {};
  for (let i = 2; i < argv.length; i++) {
    const key = argv[i];
    if (key.startsWith("--")) {
      const name = key.slice(2);
      const next = argv[i + 1];
      if (!next || next.startsWith("--")) {
        args[name] = true; // flag sin valor
      } else {
        args[name] = next;
        i++;
      }
    }
  }
  return args;
}

const args = parseArgs(process.argv);

const config = {
  email: args.email || "test.driver@quickmessage.com",
  password: args.password || "TestDriver123!",
  name: args.name || "John Doe",
  gender: args.gender || "male",
  dob: args.dob || "1998-08-15",
  withCard: Boolean(args.card),
  force: Boolean(args.force),
};

// ── Credenciales Firebase Admin ────────────────────────────────────────────────

const SERVICE_ACCOUNT_PATH = path.resolve(__dirname, "serviceAccountKey.json");

if (!fs.existsSync(SERVICE_ACCOUNT_PATH)) {
  console.error("❌ No se encontró functions/serviceAccountKey.json");
  console.error("   Descárgalo desde: Firebase Console → Configuración del proyecto → Cuentas de servicio");
  process.exit(1);
}

const serviceAccount = JSON.parse(fs.readFileSync(SERVICE_ACCOUNT_PATH, "utf8"));
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

const auth = admin.auth();
const db = admin.firestore();

// ── Construcción del documento Firestore (espejo de AppUser.toFirestore) ───────

function buildUserDoc(uid, dob) {
  const doc = {
    email: config.email,
    fullName: config.name,
    gender: config.gender,
    dateOfBirth: admin.firestore.Timestamp.fromDate(dob),
    avatarUrl: null,
    documents: {}, // sin documentos adjuntos aún
    bankCard: null,
    termsAccepted: true,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  if (config.withCard) {
    doc.bankCard = {
      holderName: config.name,
      cardNumber: "4111 1111 1111 1111",
      bankName: "Banco de Prueba",
      signatureUrl: null,
    };
  }

  return doc;
}

// ── Main ───────────────────────────────────────────────────────────────────────

async function main() {
  console.log("");
  console.log("👤 Creando usuario de prueba...");
  console.log(`   Email:    ${config.email}`);
  console.log(`   Nombre:   ${config.name}`);
  console.log("");

  // Validar fecha de nacimiento
  const dob = new Date(config.dob);
  if (isNaN(dob.getTime())) {
    console.error(`❌ Fecha de nacimiento inválida: "${config.dob}" (usa formato YYYY-MM-DD)`);
    process.exit(1);
  }

  // ── 1. Crear (o reutilizar) usuario en Firebase Auth ──────────────────────
  let uid;

  try {
    const existing = await auth.getUserByEmail(config.email);
    uid = existing.uid;

    if (config.force) {
      console.log(`♻️  Usuario existente encontrado (uid: ${uid}). --force activado, eliminando...`);
      await auth.deleteUser(uid);
      // También borra el doc de Firestore si existía
      await db.collection("users").doc(uid).delete().catch(() => { });
      uid = null;
      console.log("   Eliminado correctamente.");
    } else {
      console.log(`⚠️  El email ya existe en Firebase Auth (uid: ${uid}).`);
      console.log("   Usa --force para eliminarlo y recrearlo, o elige otro email.");
      console.log("   Actualizando solo el documento en Firestore...");
    }
  } catch (err) {
    if (err.code !== "auth/user-not-found") throw err;
    // No existe — continuamos con la creación normal
  }

  if (!uid) {
    const userRecord = await auth.createUser({
      email: config.email,
      password: config.password,
      displayName: config.name,
      emailVerified: true,
    });
    uid = userRecord.uid;
    console.log(`✅ Usuario creado en Firebase Auth`);
    console.log(`   UID: ${uid}`);
  }

  // ── 2. Escribir documento en Firestore users/{uid} ─────────────────────────
  const userDoc = buildUserDoc(uid, dob);
  await db.collection("users").doc(uid).set(userDoc, { merge: true });

  console.log(`✅ Documento creado en Firestore: users/${uid}`);

  // ── 3. Resumen ─────────────────────────────────────────────────────────────
  console.log("");
  console.log("════════════════════════════════════════");
  console.log("📋 Credenciales del usuario de prueba:");
  console.log(`   Email:      ${config.email}`);
  console.log(`   Contraseña: ${config.password}`);
  console.log(`   UID:        ${uid}`);
  if (config.withCard) {
    console.log("   Tarjeta:    4111 1111 1111 1111 (Banco de Prueba)");
  }
  console.log("════════════════════════════════════════");
  console.log("");

  process.exit(0);
}

main().catch((err) => {
  console.error("❌ Error inesperado:", err.message || err);
  process.exit(1);
});
