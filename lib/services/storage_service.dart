import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as path;

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Upload file to Firebase Storage
  Future<String> uploadFile(File file, String folderPath, String fileName) async {
    try {
      final ref = _storage.ref().child('$folderPath/$fileName');
      final uploadTask = await ref.putFile(file);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      // Se relanza el error original (FirebaseException) para que la pantalla
      // muestre la causa real en español (ver UserFacingError).
      rethrow;
    }
  }

  // Upload avatar image
  Future<String> uploadAvatar(File file, String userId) async {
    final extension = path.extension(file.path);
    final fileName = 'avatar_$userId$extension';
    return await uploadFile(file, 'avatars/$userId', fileName);
  }

  // Upload document
  Future<String> uploadDocument(File file, String userId, String documentType) async {
    final extension = path.extension(file.path);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = '${documentType}_${userId}_$timestamp$extension';
    return await uploadFile(file, 'documents/$userId', fileName);
  }

  // Upload signature
  Future<String> uploadSignature(File file, String userId) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'signature_${userId}_$timestamp.png';
    return await uploadFile(file, 'signatures', fileName);
  }

  // Upload delivery evidence photo
  Future<String> uploadDeliveryEvidence(File file, String deliveryId) async {
    final extension = path.extension(file.path);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'evidence_${deliveryId}_$timestamp$extension';
    return await uploadFile(file, 'delivery_evidence', fileName);
  }

  // Delete file from Firebase Storage
  Future<void> deleteFile(String fileUrl) async {
    try {
      final ref = _storage.refFromURL(fileUrl);
      await ref.delete();
    } catch (e) {
      throw Exception('Error al eliminar el archivo: $e');
    }
  }
}
