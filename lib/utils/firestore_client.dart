import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../config/app_env.dart';

class FirestoreClient {
  FirestoreClient._();

  static FirebaseFirestore? _instance;

  static FirebaseFirestore get instance {
    if (_instance != null) return _instance!;
    throw StateError(
      'FirestoreClient no ha sido inicializado. Llama FirestoreClient.init() antes de usar.',
    );
  }

  static Future<void> init() async {
    if (_instance != null) return;
    final app = Firebase.app();
    // Producción usa la base nombrada "default" (sin paréntesis); desarrollo,
    // la estándar "(default)". El valor viene de config/<entorno>.json (AppEnv).
    _instance = FirebaseFirestore.instanceFor(app: app, databaseId: AppEnv.firestoreDatabaseId);
  }
}