import 'package:cloud_firestore/cloud_firestore.dart';

import '../config/app_env.dart';
import '../models/app_release.dart';
import '../utils/firestore_client.dart';

/// Versión publicada (`config/app_version`, la escribe solo el CI) y la versión
/// que reporta cada conductor en su perfil.
class UpdateRepository {
  UpdateRepository({FirebaseFirestore? firestore, String? document})
    : _db = firestore ?? FirestoreClient.instance,
      _document = document ?? AppEnv.updateDoc;

  final FirebaseFirestore _db;
  final String _document;

  DocumentReference<Map<String, dynamic>> get _doc => _db.collection('config').doc(_document);

  /// En tiempo real: con la app abierta, una versión obligatoria la bloquea en
  /// segundos. Sin conexión emite la última conocida (caché de Firestore).
  /// Legible sin sesión (reglas), para bloquear también en el login.
  Stream<AppRelease?> watchLatest() => _doc.snapshots().map(AppRelease.fromFirestore);

  /// Guarda en `users/{uid}` la versión instalada (para el panel). Solo campos
  /// propios del conductor: las reglas lo permiten.
  Future<void> reportInstalledVersion({required String uid, required SemVer version, required int build}) =>
      _db.collection('users').doc(uid).update({
        'appVersion': version.toString(),
        'appBuild': build,
        'appVersionAt': FieldValue.serverTimestamp(),
      });
}
