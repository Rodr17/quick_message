import 'package:flutter/material.dart';
import '../data/faq_repository.dart';
import '../models/faq_item.dart';

class FaqProvider extends ChangeNotifier {
  FaqProvider({FaqRepository? repository}) : _repository = repository ?? FaqRepository() {
    _loadFaqsSafely();
  }

  final FaqRepository _repository;

  List<FaqItem> _faqs = [];
  List<FaqItem> _filteredFaqs = [];
  bool _isLoading = false;
  String _searchQuery = '';

  List<FaqItem> get faqs => _filteredFaqs;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;

  // Cargar FAQs de forma segura, esperando Firebase si es necesario
  Future<void> _loadFaqsSafely() async {
    try {
      // Pequeño delay para dar tiempo a Firebase
      await Future.delayed(const Duration(milliseconds: 500));
      await loadFaqs();
    } catch (e) {
      debugPrint('⚠️ FaqProvider: Error al cargar FAQs - $e');
      // Si falla, los FAQs estarán vacíos pero la app funciona
    }
  }

  Future<void> loadFaqs() async {
    _isLoading = true;
    notifyListeners();

    try {
      _faqs = await _repository.fetchAll();
      _filteredFaqs = _faqs;
    } catch (e) {
      debugPrint('Error loading FAQs: $e');
      _faqs = [];
      _filteredFaqs = [];
    }

    _isLoading = false;
    notifyListeners();
  }

  void searchFaqs(String query) {
    _searchQuery = query;

    if (query.isEmpty) {
      _filteredFaqs = _faqs;
    } else {
      _filteredFaqs = _faqs.where((faq) => faq.matchesSearch(query)).toList();
    }

    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    _filteredFaqs = _faqs;
    notifyListeners();
  }

}
