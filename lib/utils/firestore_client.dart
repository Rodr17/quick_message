import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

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
    
    _instance = FirebaseFirestore.instanceFor(app: app, databaseId: 'default');
  }
}