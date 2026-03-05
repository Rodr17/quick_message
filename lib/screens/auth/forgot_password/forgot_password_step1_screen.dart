import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_text_styles.dart';
import '../../../config/app_spacing.dart';
import '../../../widgets/common/gradient_button.dart';
import '../../../widgets/common/custom_input_field.dart';
import '../../../services/password_reset_service.dart';

class ForgotPasswordStep1Screen extends StatefulWidget {
  const ForgotPasswordStep1Screen({super.key});

  @override
  State<ForgotPasswordStep1Screen> createState() => _ForgotPasswordStep1ScreenState();
}

class _ForgotPasswordStep1ScreenState extends State<ForgotPasswordStep1Screen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordResetService = PasswordResetService();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Enviar código de verificación
      await _passwordResetService.sendVerificationCode(_emailController.text.trim());

      if (!mounted) return;

      // Mostrar mensaje de éxito
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Código enviado a ${_emailController.text.trim()}'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );

      // Navegar al paso 2
      context.pushNamed('forgot-password-step2', extra: _emailController.text.trim());
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.errorRed),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        title: Text('Recuperar contraseña', style: AppTextStyles.appBarTitle),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => context.pop(),
        ),
        leadingWidth: 56.w,
      ),
      body: Column(
        children: [
          // Progress indicator con márgenes iguales al contenido
          Container(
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

                    FractionallySizedBox(
                      widthFactor: 0.33,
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

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Paso 1 de 3',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                    Text(
                      '33%',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                  ],
                ),
              ],
            ),
          ),

          SizedBox(height: AppSpacing.xl),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Título con icono
                    Row(
                      children: [
                        SizedBox(
                          width: 30.w,
                          height: 30.h,
                          child: Image.asset('assets/icons/forgot_password/step1_icon.png', fit: BoxFit.contain),
                        ),

                        SizedBox(width: 15.w),

                        Text('Olvidé la contraseña', style: AppTextStyles.heading2),
                      ],
                    ),

                    SizedBox(height: AppSpacing.sm),

                    Text(
                      'Introduce tu correo. Te enviaremos un código de autentificación para la verificación en el siguiente paso.',
                      style: AppTextStyles.bodyMedium,
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Email Input
                    CustomInputField(
                      label: 'Correo',
                      controller: _emailController,
                      hintText: 'Escribe tu correo',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa tu correo';
                        }
                        // Validación robusta de email
                        final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
                        if (!emailRegex.hasMatch(value.trim())) {
                          return 'Ingresa un correo válido (ejemplo@dominio.com)';
                        }
                        
                        return null;
                      },
                      onFieldSubmitted: (_) => _handleContinue(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Botón al final de la pantalla
          Padding(
            padding: AppSpacing.pagePadding,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : GradientButton(text: 'Continuar', onPressed: _handleContinue),
          ),
        ],
      ),
    );
  }
}
