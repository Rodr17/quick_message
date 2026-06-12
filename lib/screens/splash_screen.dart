import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
// import 'package:flutter_native_splash/flutter_native_splash.dart';
import '../config/app_colors.dart';
import '../config/app_text_styles.dart';
import '../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Remover el splash nativo y mostrar nuestro splash personalizado
    // FlutterNativeSplash.remove();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    // Esperar un momento para que Firebase Auth inicialice completamente
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    final authProvider = context.read<AuthProvider>();

    // Verificar si hay un usuario autenticado
    if (authProvider.isAuthenticated && authProvider.appUser != null) {
      // Usuario autenticado, ir al home
      context.goNamed('home');
    } else {
      // No hay usuario autenticado, ir al login
      context.goNamed('login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo
            Image.asset(
              'assets/images/logo.png',
              width: 269.w,
              height: 179.h,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 269.w,
                  height: 179.h,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.local_shipping, size: 60.sp, color: AppColors.textSecondary),
                      
                      SizedBox(height: 8.h),
                      
                      Text(
                        'Quick Message\nD2D',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.heading3.copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                );
              },
            ),
            
            SizedBox(height: 32.h),
            
            // Loading indicator
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
            ),
            
            SizedBox(height: 16.h),
            
            Text(
              'Conectando...',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
