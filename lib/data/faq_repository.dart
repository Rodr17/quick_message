import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/faq_item.dart';
import '../utils/firestore_client.dart';

/// Preguntas frecuentes (`faqs`). Solo lectura desde la app: las reglas no
/// permiten escribirlas; se administran desde la consola o el panel.
class FaqRepository {
  FaqRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirestoreClient.instance;

  final FirebaseFirestore _db;

  Future<List<FaqItem>> fetchAll({Duration timeout = const Duration(seconds: 5)}) async {
    final snapshot = await _db.collection('faqs').orderBy('order').get().timeout(timeout);
    return snapshot.docs.map(FaqItem.fromFirestore).toList();
  }
}
