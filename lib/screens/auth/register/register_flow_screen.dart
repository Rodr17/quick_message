import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_text_styles.dart';
import '../../../config/app_spacing.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/bank_card_service.dart';
import '../../../services/storage_service.dart';
import '../../../models/user.dart';
import 'steps/step1_account.dart';
import 'steps/step2_profile.dart';
import 'steps/step3_documents.dart';
import 'steps/step4_bank_card.dart';
import 'steps/step5_terms.dart';

class RegisterFlowScreen extends StatefulWidget {
  const RegisterFlowScreen({super.key});

  @override
  State<RegisterFlowScreen> createState() => _RegisterFlowScreenState();
}

class _RegisterFlowScreenState extends State<RegisterFlowScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  bool _isRegistering = false;

  // Registration data
  final Map<String, dynamic> _registrationData = {};

  void _nextStep() {
    if (_currentStep < 4) {
      setState(() => _currentStep++);
      _pageController.animateToPage(_currentStep, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
      _pageController.animateToPage(_currentStep, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _updateData(Map<String, dynamic> data) {
    _registrationData.addAll(data);
  }

  Future<void> _completeRegistration() async {
    if (_isRegistering) return; // Prevent double submission

    setState(() => _isRegistering = true);

    try {
      final authProvider = context.read<AuthProvider>();

      // Show loading dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Create user with Firebase Auth
      final success = await authProvider.register(_registrationData['email'], _registrationData['password']);

      if (!success || authProvider.firebaseUser == null) {
        if (!mounted) return;
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage ?? 'Error al crear cuenta'),
            backgroundColor: AppColors.errorRed,
          ),
        );
        setState(() => _isRegistering = false);
        return;
      }

      // Get the user ID
      final userId = authProvider.firebaseUser!.uid;

      final storageService = StorageService();

      // Upload avatar if exists (NOW we have the userId)
      String? avatarUrl;
      if (_registrationData['avatarFile'] != null) {
        avatarUrl = await storageService.uploadAvatar(_registrationData['avatarFile'] as File, userId);
      }

      // Upload documents if exists
      Map<String, String>? documentsUrls;
      if (_registrationData['documentFiles'] != null) {
        final files = _registrationData['documentFiles'] as Map<String, File>;
        documentsUrls = {};
        for (var entry in files.entries) {
          documentsUrls[entry.key] = await storageService.uploadDocument(entry.value, userId, entry.key);
        }
      }

      // Upload signature if exists
      String? signatureUrl;
      if (_registrationData['signatureFile'] != null) {
        signatureUrl = await storageService.uploadSignature(_registrationData['signatureFile'] as File, userId);
      }

      // Tarjeta capturada en el paso 4. El perfil se crea SIN el número; el
      // número se cifra en el servidor (guardarTarjeta) justo después.
      final BankCard? captured = _registrationData['bankCard'];
      final digits = (captured?.cardNumber ?? '').replaceAll(RegExp(r'\D'), '');
      final BankCard? bankCard = captured == null
          ? null
          : BankCard(
              holderName: captured.holderName,
              bankName: captured.bankName,
              signatureUrl: signatureUrl,
              last4: digits.length >= 4 ? digits.substring(digits.length - 4) : null,
            );

      // Create user document
      final user = AppUser(
        id: userId,
        email: _registrationData['email'],
        fullName: _registrationData['fullName'],
        phoneNumber: _registrationData['phoneNumber'],
        gender: _registrationData['gender'],
        dateOfBirth: _registrationData['dateOfBirth'],
        avatarUrl: avatarUrl,
        documents: documentsUrls ?? {},
        bankCard: bankCard,
        termsAccepted: true,
        createdAt: DateTime.now(),
      );

      final profileSuccess = await authProvider.createUserProfile(user);

      // Guardar el número de la tarjeta cifrado en el servidor. Si falla, el
      // registro sigue y el conductor puede completarla en Perfil > Tarjeta.
      String? cardWarning;
      if (profileSuccess && captured != null && digits.isNotEmpty) {
        try {
          await BankCardService().save(
            holderName: captured.holderName,
            bankName: captured.bankName,
            cardNumber: digits,
            signatureUrl: signatureUrl,
          );
        } on BankCardException catch (e) {
          cardWarning = '${e.message} Puedes capturarla después en Perfil > Tarjeta.';
        }
      }

      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog

      if (profileSuccess) {
        if (cardWarning != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(cardWarning)));
        }
        context.goNamed('home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage ?? 'Error al crear perfil'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog

      String errorMessage = 'Error durante el registro: $e';

      // Check for specific Firebase Storage error
      if (e.toString().contains('firebase_storage/unauthorized')) {
        errorMessage =
            '⚠️ Error de configuración:\n\n'
            'Las reglas de Firebase Storage no están configuradas.\n\n'
            'Por favor contacta al administrador o configura las reglas en:\n'
            'Firebase Console > Storage > Rules\n\n'
            'Tu cuenta fue creada pero no se pudieron subir los archivos.';
      } else if (e.toString().contains('email-already-in-use')) {
        errorMessage = 'Este email ya está registrado. Intenta iniciar sesión.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: AppColors.errorRed,
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      setState(() => _isRegistering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Porcentajes según Figma: 20%, 40%, 60%, 80%, 99%
    final progressPercentages = ['20%', '40%', '60%', '80%', '99%'];
    final progressValue = (_currentStep + 1) / 5;

    return Scaffold(
      appBar: AppBar(
        title: Text('Registro', style: AppTextStyles.appBarTitle),
        leading: _currentStep > 0 ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _previousStep) : null,
        leadingWidth: 56.w,
      ),
      body: Column(
        children: [
          // Progress indicator con márgenes iguales al contenido
          Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 8.h),

                // Barra de progreso con degradado invertido
                Stack(
                  children: [
                    // Fondo gris
                    Container(
                      height: 10.h,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9D9D9),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),

                    // Progreso con degradado invertido (derecha a izquierda)
                    FractionallySizedBox(
                      widthFactor: progressValue,
                      child: Container(
                        height: 10.h,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [AppColors.primaryGreen, AppColors.secondaryYellow],
                          ),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 5.h),

                // Texto de paso y porcentaje
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Paso ${_currentStep + 1} de 5',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                    Text(
                      progressPercentages[_currentStep],
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22.5),

          // Steps
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                Step1Account(
                  onNext: (data) {
                    _updateData(data);
                    _nextStep();
                  },
                ),
                Step2Profile(
                  onNext: (data) {
                    _updateData(data);
                    _nextStep();
                  },
                ),
                Step3Documents(
                  userId: _registrationData['email'] ?? 'temp',
                  onNext: (data) {
                    _updateData(data);
                    _nextStep();
                  },
                ),
                Step4BankCard(
                  userId: _registrationData['email'] ?? 'temp',
                  onNext: (data) {
                    _updateData(data);
                    _nextStep();
                  },
                ),
                Step5Terms(
                  onFinish: (data) {
                    _updateData(data);
                    _completeRegistration();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}
