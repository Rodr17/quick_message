import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_text_styles.dart';
import '../../../config/app_spacing.dart';
import '../../../widgets/common/gradient_button.dart';
import '../../../widgets/common/custom_input_field.dart';
import '../../../services/password_reset_service.dart';

/// Datos que el paso 2 entrega al paso 3 tras verificar el código.
class ForgotPasswordStep3Args {
  final String email;
  final String resetToken;

  const ForgotPasswordStep3Args({required this.email, required this.resetToken});
}

class ForgotPasswordStep3Screen extends StatefulWidget {
  final String email;
  final String resetToken;

  const ForgotPasswordStep3Screen({super.key, required this.email, required this.resetToken});

  @override
  State<ForgotPasswordStep3Screen> createState() => _ForgotPasswordStep3ScreenState();
}

class _ForgotPasswordStep3ScreenState extends State<ForgotPasswordStep3Screen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordResetService = PasswordResetService();
  bool _isLoading = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Cambiar contraseña usando Cloud Functions (regresa cuando ya se aplicó)
      await _passwordResetService.changePassword(
        email: widget.email,
        resetToken: widget.resetToken,
        newPassword: _passwordController.text,
      );

      if (!mounted) return;

      // Apagar el indicador de carga antes de mostrar el diálogo de éxito
      setState(() => _isLoading = false);
      _showSuccessDialog();
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.errorRed),
      );
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ícono de éxito
              SizedBox(
                width: 100.w,
                height: 100.h,
                child: Image.asset('assets/icons/forgot_password/success_icon.png', fit: BoxFit.contain),
              ),

              SizedBox(height: AppSpacing.xs),

              Text(
                '¡Restablecimiento de contraseña exitoso!',
                style: AppTextStyles.heading3.copyWith(color: AppColors.primaryGreen),
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 5.h),

              Text(
                'Tu contraseña ha sido cambiada\nexitosamente.',
                style: AppTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 15.h),

              GradientButton(text: 'Iniciar sesión', onPressed: () => context.goNamed('login')),
            ],
          ),
        ),
      ),
    );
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
          // Progress header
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
                      widthFactor: 0.99,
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
                      'Paso 3 de 3',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                    Text(
                      '99%',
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
                          child: Image.asset('assets/icons/forgot_password/step3_icon.png', fit: BoxFit.contain),
                        ),

                        SizedBox(width: 15.w),

                        Text('Crea una nueva contraseña', style: AppTextStyles.heading2),
                      ],
                    ),

                    SizedBox(height: AppSpacing.sm),

                    Text(
                      'Introduce tu nueva contraseña. Si la olvidas, debes usar la opción "Olvidé mi contraseña".',
                      style: AppTextStyles.bodyMedium,
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Password Input
                    CustomInputField(
                      label: 'Contraseña',
                      controller: _passwordController,
                      hintText: 'Crea una contraseña segura',
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor ingresa tu contraseña';
                        }
                        if (value.length < 6) {
                          return 'La contraseña debe tener al menos 6 caracteres';
                        }
                        return null;
                      },
                    ),

                    SizedBox(height: AppSpacing.xl),

                    // Confirm Password Input
                    CustomInputField(
                      label: 'Confirmar contraseña',
                      controller: _confirmPasswordController,
                      hintText: 'Confirmar contraseña',
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Por favor confirma tu contraseña';
                        }
                        if (value != _passwordController.text) {
                          return 'Las contraseñas no coinciden';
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
