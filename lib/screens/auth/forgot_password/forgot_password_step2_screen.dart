import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:pinput/pinput.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_text_styles.dart';
import '../../../config/app_spacing.dart';
import '../../../widgets/common/gradient_button.dart';
import '../../../services/password_reset_service.dart';
import 'forgot_password_step3_screen.dart' show ForgotPasswordStep3Args;

class ForgotPasswordStep2Screen extends StatefulWidget {
  final String email;

  const ForgotPasswordStep2Screen({super.key, required this.email});

  @override
  State<ForgotPasswordStep2Screen> createState() => _ForgotPasswordStep2ScreenState();
}

class _ForgotPasswordStep2ScreenState extends State<ForgotPasswordStep2Screen> {
  final _pinController = TextEditingController();
  final _passwordResetService = PasswordResetService();
  int _resendCountdown = 55;
  Timer? _timer;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _handleConfirm() async {
    if (_pinController.text.length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor ingresa el código completo'), backgroundColor: AppColors.errorRed),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Verificar el código: el servidor devuelve un token de un solo uso
      final resetToken = await _passwordResetService.verifyCode(widget.email, _pinController.text);

      if (!mounted) return;

      // Navegar al paso 3
      context.pushNamed(
        'forgot-password-step3',
        extra: ForgotPasswordStep3Args(email: widget.email, resetToken: resetToken),
      );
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

  Future<void> _resendCode() async {
    if (_resendCountdown > 0) return;

    setState(() => _isLoading = true);

    try {
      await _passwordResetService.resendVerificationCode(widget.email);

      if (!mounted) return;

      setState(() => _resendCountdown = 55);
      _startTimer();

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Código reenviado'), backgroundColor: AppColors.primaryGreen));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al reenviar código: ${e.toString()}'), backgroundColor: AppColors.errorRed),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultPinTheme = PinTheme(
      width: 50.w,
      height: 50.h,
      textStyle: TextStyle(fontSize: 20.sp, fontFamily: 'Inter', fontWeight: FontWeight.w600, color: Colors.black),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFE5E5E5)),
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyWith(
      decoration: defaultPinTheme.decoration!.copyWith(border: Border.all(color: AppColors.primaryGreen)),
    );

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
                      widthFactor: 0.66,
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
                      'Paso 2 de 3',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary, fontSize: 12.sp),
                    ),
                    Text(
                      '66%',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Título con icono
                  Row(
                    children: [
                      SizedBox(
                        width: 30.w,
                        height: 30.h,
                        child: Image.asset('assets/icons/forgot_password/step2_icon.png', fit: BoxFit.contain),
                      ),

                      SizedBox(width: 15.w),

                      Text('Código de verificación', style: AppTextStyles.heading2),
                    ],
                  ),

                  SizedBox(height: AppSpacing.sm),

                  Text(
                    'Hemos enviado el código de verificación a tu email. Revisa tu correo electrónico e introduce el código a continuación.',
                    style: AppTextStyles.bodyMedium,
                  ),

                  SizedBox(height: 30.h),

                  // PIN Input
                  Center(
                    child: Pinput(
                      controller: _pinController,
                      length: 4,
                      defaultPinTheme: defaultPinTheme,
                      focusedPinTheme: focusedPinTheme,
                      onCompleted: (pin) => _handleConfirm(),
                    ),
                  ),

                  SizedBox(height: 43.h),

                  // Resend section
                  Center(
                    child: Column(
                      children: [
                        Text('¿No recibiste un email?', style: AppTextStyles.bodyMedium.copyWith(fontSize: 12.sp)),

                        SizedBox(height: AppSpacing.md),

                        if (_resendCountdown > 0)
                          Text.rich(
                            TextSpan(
                              text: 'Se reenviará un código de verificación en\n',
                              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary),
                              children: [
                                TextSpan(
                                  text: '$_resendCountdown segundos',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.accentBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          )
                        else
                          GestureDetector(
                            onTap: _resendCode,
                            child: Text(
                              'Reenviar código',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.primaryGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Botón al final de la pantalla
          Padding(
            padding: AppSpacing.pagePadding,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : GradientButton(text: 'Confirmar', onPressed: _handleConfirm),
          ),
        ],
      ),
    );
  }
}
