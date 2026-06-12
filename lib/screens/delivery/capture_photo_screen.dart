import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../widgets/common/gradient_button.dart';

/// Pantalla para capturar una fotografía del domicilio como evidencia de entrega.
///
/// Retorna el [File] de la foto capturada vía [context.pop(photoFile)]
/// o null si el usuario cancela.
class CapturePhotoScreen extends StatefulWidget {
  const CapturePhotoScreen({super.key});

  @override
  State<CapturePhotoScreen> createState() => _CapturePhotoScreenState();
}

class _CapturePhotoScreenState extends State<CapturePhotoScreen> {
  File? _capturedPhoto;
  bool _isCapturing = false;

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);

    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (pickedFile != null && mounted) {
        setState(() => _capturedPhoto = File(pickedFile.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al acceder a la cámara: $e'), backgroundColor: AppColors.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  void _confirm() {
    context.pop(_capturedPhoto);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Container(
          padding: AppSpacing.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Área de la foto (previsualización o placeholder)
              Expanded(
                child: Stack(
                  children: [
                    _capturedPhoto != null
                        ? _PhotoPreview(photo: _capturedPhoto!, onRetake: _capturePhoto)
                        : _PhotoPlaceholder(onTap: _capturePhoto, isLoading: _isCapturing),

                    // Navegación anterior
                    Positioned(
                      top: 15.h,
                      left: 15.w,
                      child: _BackButton(onTap: () => context.pop()),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              // Botón principal
              SizedBox(
                width: double.infinity,
                height: 47.h,
                child: GradientButton(
                  text: _capturedPhoto != null ? 'Confirmar' : 'Tomar fotografía',
                  onPressed: _isCapturing ? null : (_capturedPhoto != null ? _confirm : _capturePhoto),
                  isLoading: _isCapturing,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder cuando aún no se captura la foto
class _PhotoPlaceholder extends StatelessWidget {
  final VoidCallback onTap;
  final bool isLoading;

  const _PhotoPlaceholder({required this.onTap, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.backgroundDisabled,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: AppColors.borderGray, width: 2.w),
        ),
        child: isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/icons/common/camera-1.png', fit: BoxFit.contain, width: 50.w, height: 50.h),
                  SizedBox(height: 10.h),
                  Text(
                    'Tome fotografía al domicilio,\ncomo evidencia.',
                    style: AppTextStyles.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Previsualización de la foto capturada con opción de volver a tomar
class _PhotoPreview extends StatelessWidget {
  final File photo;
  final VoidCallback onRetake;

  const _PhotoPreview({required this.photo, required this.onRetake});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: Image.file(photo, fit: BoxFit.cover),
            ),
          ),
          Positioned(
            bottom: 12.h,
            right: 12.w,
            child: GestureDetector(
              onTap: onRetake,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20.r)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4.w,
                  children: [
                    Icon(Icons.refresh, color: Colors.white, size: 16.r),
                    Text('Retomar', style: AppTextStyles.bodyMedium.copyWith(color: Colors.white, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36.w,
        height: 36.h,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6.r)],
        ),
        child: Icon(Icons.arrow_back_rounded, size: 20.r, fontWeight: FontWeight.bold),
      ),
    );
  }
}