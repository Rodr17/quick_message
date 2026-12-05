import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/analytics_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  User? _firebaseUser;
  AppUser? _appUser;
  bool _isLoading = false;
  String? _errorMessage;

  User? get firebaseUser => _firebaseUser;
  AppUser? get appUser => _appUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _firebaseUser != null;

  AuthProvider() {
    _initializeAuthListener();
  }

  // Inicializar listener de auth solo cuando Firebase esté listo
  Future<void> _initializeAuthListener() async {
    try {
      // Verificar si Firebase ya está inicializado
      try {
        FirebaseAuth.instance; // Test si funciona
      } catch (e) {
        // Si no está inicializado, esperar un poco
        await Future.delayed(const Duration(seconds: 1));
      }

      // Ahora escuchar cambios de auth
      _authService.authStateChanges.listen((user) {
        _firebaseUser = user;
        if (user != null) {
          _loadUserData(user.uid);
        } else {
          _appUser = null;
        }
        notifyListeners();
      });
    } catch (e) {
      debugPrint('⚠️ AuthProvider: Firebase no disponible - $e');
      // Si Firebase no está disponible, la app funcionará sin auth
    }
  }

  /// Vuelve a leer el perfil (p. ej. después de que el servidor lo modificó).
  Future<void> reloadUser() async {
    if (_firebaseUser != null) await _loadUserData(_firebaseUser!.uid);
  }

  Future<void> _loadUserData(String userId) async {
    try {
      _appUser = await _authService.getUserDocument(userId);
      AnalyticsService.instance.setUserId(userId);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.signInWithEmailPassword(email, password);
      _isLoading = false;
      notifyListeners();
      AnalyticsService.instance.logLogin(method: 'email');
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> register(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await _authService.registerWithEmailPassword(email, password);
      _firebaseUser = credential.user;
      _isLoading = false;
      notifyListeners();
      AnalyticsService.instance.logSignUp(method: 'email');
      return true;
    } catch (e) {
      _isLoading = false;
      final msg = e.toString();
      // Si la cuenta ya fue creada en un intento anterior pero el perfil
      // en Firestore falló, permitimos continuar usando la sesión actual.
      if (msg.contains('email-already-in-use') && _authService.currentUser != null) {
        _firebaseUser = _authService.currentUser;
        _errorMessage = null;
        notifyListeners();
        return true;
      }
      _errorMessage = msg;
      notifyListeners();
      return false;
    }
  }

  Future<bool> createUserProfile(AppUser user) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.createUserDocument(user)
          .timeout(const Duration(seconds: 15), onTimeout: () {
        throw TimeoutException(
          'No se pudo guardar el perfil en Firestore. Verifica que la base de datos exista en Firebase Console y que tu conexión sea estable.',
        );
      });
      _appUser = user;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateUserProfile(Map<String, dynamic> data) async {
    if (_firebaseUser == null) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.updateUserDocument(_firebaseUser!.uid, data);
      await _loadUserData(_firebaseUser!.uid);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email);
      _isLoading = false;
      notifyListeners();
      AnalyticsService.instance.logPasswordReset();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    AnalyticsService.instance.logLogout();
    AnalyticsService.instance.setUserId(null);
    await _authService.signOut();
    _appUser = null;
    _firebaseUser = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
