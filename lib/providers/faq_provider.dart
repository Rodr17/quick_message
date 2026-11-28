import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/faq_item.dart';
import '../utils/firestore_client.dart';

class FaqProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirestoreClient.instance;

  List<FaqItem> _faqs = [];
  List<FaqItem> _filteredFaqs = [];
  bool _isLoading = false;
  String _searchQuery = '';

  List<FaqItem> get faqs => _filteredFaqs;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;

  FaqProvider() {
    _loadFaqsSafely();
  }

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
      final snapshot = await _firestore.collection('faqs').orderBy('order').get().timeout(const Duration(seconds: 5));

      _faqs = snapshot.docs.map((doc) => FaqItem.fromFirestore(doc)).toList();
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

  /// Agrega FAQs de ejemplo a Firestore (solo usar una vez para inicializar)
  Future<void> addSampleFaqs() async {
    try {
      final faqsCollection = _firestore.collection('faqs');

      final sampleFaqs = [
        {
          'question': '¿Cómo puedo aceptar una entrega?',
          'answer':
              'Para aceptar una entrega, ve al menú principal donde verás las entregas disponibles. Presiona el botón "Aceptar entrega" en la tarjeta de la entrega que desees. Una vez aceptada, aparecerá en tu sección de entregas activas.',
          'order': 1,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Qué hago si no puedo encontrar la dirección de entrega?',
          'answer':
              'Si tienes problemas para localizar la dirección, puedes utilizar el mapa integrado en la app presionando el botón de ubicación. También puedes contactar al deudor directamente usando los datos de contacto proporcionados en los detalles de la entrega.',
          'order': 2,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Cómo reporto una entrega como completada?',
          'answer':
              'Cuando llegues a la dirección, abre los detalles de la entrega activa. Toma una foto como evidencia de la entrega presionando el botón de cámara. Luego, completa la información requerida y presiona "Completar entrega". El sistema registrará automáticamente la fecha y hora de finalización.',
          'order': 3,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Cuándo recibo el pago por mis entregas?',
          'answer':
              'Los pagos se procesan semanalmente todos los viernes. Puedes revisar tu historial de pagos y entregas completadas en la sección "Pagos" del menú de perfil. Los pagos se transfieren directamente a la cuenta bancaria que registraste.',
          'order': 4,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Qué hago si el deudor no está en la dirección?',
          'answer':
              'Si el deudor no se encuentra, puedes marcar la entrega como "Pendiente" e intentar nuevamente más tarde. También tienes la opción de dejar una notificación o contactar al deudor por teléfono. El sistema te permitirá reagendar la entrega.',
          'order': 5,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Cómo actualizo mi información de perfil?',
          'answer':
              'Ve a la sección "Perfil" en el menú principal. Allí encontrarás la opción "Editar datos de perfil" donde podrás actualizar tu nombre, foto, número de teléfono y datos de contacto. No olvides guardar los cambios antes de salir.',
          'order': 6,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Puedo cancelar una entrega después de aceptarla?',
          'answer':
              'Sí, puedes cancelar una entrega aceptada, pero te recomendamos hacerlo solo en caso necesario. Para cancelar, abre los detalles de la entrega activa y selecciona "Cancelar entrega". Ten en cuenta que cancelaciones frecuentes pueden afectar tu reputación en el sistema.',
          'order': 7,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿La app funciona sin conexión a internet?',
          'answer':
              'La app requiere conexión a internet para funcionar correctamente, ya que necesita sincronizar las entregas en tiempo real con el servidor. Sin embargo, algunas funciones básicas como ver entregas ya cargadas pueden funcionar temporalmente sin conexión.',
          'order': 8,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Cómo contacto con soporte técnico?',
          'answer':
              'Puedes contactar con nuestro equipo de soporte a través del correo soporte@quickmessage.com o llamando al teléfono de atención (555) 123-4567 en horario de 9:00 AM a 6:00 PM de lunes a viernes. También puedes enviar tus consultas desde la sección "Ayuda y Soporte".',
          'order': 9,
          'createdAt': Timestamp.now(),
        },
        {
          'question': '¿Qué significan los diferentes estados de entrega?',
          'answer':
              'Los estados son: "Pendiente" (entrega asignada pero no iniciada), "En progreso" (estás en camino o en proceso de entrega), "Entregado" (completada exitosamente), y "Cancelada" (entrega no completada). Puedes filtrar tus entregas por estado en el historial.',
          'order': 10,
          'createdAt': Timestamp.now(),
        },
      ];

      for (var faq in sampleFaqs) {
        await faqsCollection.add(faq);
        debugPrint('✅ FAQ agregada: ${faq['question']}');
      }

      debugPrint('✨ Todas las FAQs han sido agregadas exitosamente!');

      // Recargar las FAQs
      await loadFaqs();
    } catch (e) {
      debugPrint('❌ Error agregando FAQs: $e');
      rethrow;
    }
  }
}
