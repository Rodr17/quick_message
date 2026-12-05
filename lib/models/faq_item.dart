import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_parsing.dart';

class FaqItem {
  final String id;
  final String question;
  final String answer;
  final int order;
  final DateTime createdAt;

  FaqItem({
    required this.id,
    required this.question,
    required this.answer,
    required this.order,
    required this.createdAt,
  });

  factory FaqItem.fromFirestore(DocumentSnapshot doc) {
    final data = fsData(doc);
    return FaqItem(
      id: doc.id,
      question: data['question'] ?? '',
      answer: data['answer'] ?? '',
      order: data['order'] ?? 0,
      createdAt: fsDate(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {'question': question, 'answer': answer, 'order': order, 'createdAt': Timestamp.fromDate(createdAt)};
  }

  bool matchesSearch(String query) {
    final lowerQuery = query.toLowerCase();
    return question.toLowerCase().contains(lowerQuery) || answer.toLowerCase().contains(lowerQuery);
  }
}
