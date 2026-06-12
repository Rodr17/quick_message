import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:signature/signature.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../config/app_colors.dart';
import '../../../../config/app_text_styles.dart';
import '../../../../config/app_spacing.dart';
import '../../../../widgets/common/gradient_button.dart';

class Step5Terms extends StatefulWidget {
  final Function(Map<String, dynamic>) onFinish;

  const Step5Terms({super.key, required this.onFinish});

  @override
  State<Step5Terms> createState() => _Step5TermsState();
}

class _Step5TermsState extends State<Step5Terms> {
  bool _termsAccepted = false;
  bool _isProcessing = false;
  final _signatureController = SignatureController(penStrokeWidth: 3, penColor: Colors.black);

  Future<void> _handleFinish() async {
    if (_isProcessing) return; // Prevent double submission

    if (!_termsAccepted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Debes aceptar los términos para continuar')));
      return;
    }

    if (_signatureController.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor firma en el recuadro')));
      return;
    }

    setState(() => _isProcessing = true);

    try {
      // Convert signature to image
      final signatureImage = await _signatureController.toPngBytes();
      if (signatureImage == null) throw Exception('Error al generar firma');

      // Save to temp file (will be uploaded after registration)
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(signatureImage);

      widget.onFinish({'signatureFile': file});
    } catch (e) {
      setState(() => _isProcessing = false);

      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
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
                      child: Image.asset('assets/icons/steps/step5_icon.png', fit: BoxFit.contain),
                    ),

                    SizedBox(width: 15.w),

                    Text('Términos y condiciones', style: AppTextStyles.heading2),
                  ],
                ),

                SizedBox(height: AppSpacing.sm),

                Text(
                  'Ultima actualización: 12 de Diciembre de 2025',
                  style: AppTextStyles.bodySmall.copyWith(fontSize: 14.sp, color: AppColors.textPrimary),
                ),

                SizedBox(height: AppSpacing.xl),

                // Terms content with sections
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section 1: Aceptación de los Términos
                    Text(
                      '1. Aceptación de los Términos',
                      style: AppTextStyles.heading3.copyWith(fontSize: 18.sp),
                    ),

                    SizedBox(height: AppSpacing.xs),

                    Padding(
                      padding: EdgeInsets.only(left: 20.w),
                      child: Text(
                        'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),

                    SizedBox(height: AppSpacing.md),

                    // Section 2: Licencia de uso
                    Text(
                      '2. Licencia de uso',
                      style: AppTextStyles.heading3.copyWith(fontSize: 18.sp),
                    ),

                    SizedBox(height: AppSpacing.xs),

                    Padding(
                      padding: EdgeInsets.only(left: 20.w),
                      child: Text(
                        'Sed ut perspiciatis unde omnis iste natus error sit voluptatem accusantium doloremque laudantium, totam rem aperiam, eaque ipsa quae ab illo inventore veritatis et quasi architecto beatae vitae dicta sunt explicabo. Nemo enim ipsam voluptatem quia voluptas sit aspernatur aut odit aut fugit, sed quia consequuntur magni dolores eos qui ratione voluptatem sequi nesciunt. Neque porro quisquam est, qui dolorem ipsum quia dolor sit amet, consectetur, adipisci velit, sed quia non numquam eius modi tempora incidunt ut labore et dolore magnam aliquam quaerat voluptatem. Ut enim ad minima veniam, quis nostrum exercitationem ullam corporis suscipit laboriosam, nisi ut aliquid ex ea commodi consequatur? Quis autem vel eum iure reprehenderit qui in ea voluptate velit ',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: AppSpacing.xl),

                // Checkbox
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  checkboxScaleFactor: .8.sp,
                  value: _termsAccepted,
                  onChanged: (value) {
                    setState(() => _termsAccepted = value ?? false);
                  },
                  title: Text(
                    'Acepto los terminos y condiciones',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primaryGreen,
                ),

                if (!_termsAccepted)
                  Text(
                    'Debes aceptar los términos para continuar',
                    style: AppTextStyles.caption.copyWith(color: AppColors.errorRed),
                  ),

                SizedBox(height: AppSpacing.xxl),

                // Signature section
                Text('Firma digital', style: AppTextStyles.inputLabel),

                SizedBox(height: AppSpacing.xs),

                Text(
                  'Tu firma confirma la aceptación de los términos y condiciones',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),

                SizedBox(height: AppSpacing.sm),

                // Contenedor con borde punteado
                CustomPaint(
                  painter: _SignatureBorderPainter(
                    color: const Color(0xFFA3A3A3),
                    strokeWidth: 2.w,
                    dashWidth: 2.w,
                    dashSpace: 2.w,
                    radius: 10.r,
                  ),
                  child: Container(
                    height: 160.h,
                    // padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10.r),
                      child: Signature(controller: _signatureController, backgroundColor: const Color(0xFFF5F5F5)),
                    ),
                  ),
                ),

                SizedBox(height: AppSpacing.lg),

                // Botón "Repetir firma" con degradado azul
                Center(
                  child: SizedBox(
                    width: 250.w,
                    height: 40.h,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Color(0xFF0779BE), Color(0xFF1CBCEE)],
                        ),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _signatureController.clear(),
                          borderRadius: BorderRadius.circular(10.r),
                          child: Center(
                            child: Text(
                              'Repetir firma',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16.sp,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Botón al final de la pantalla
        Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            children: [
              GradientButton(
                text: _isProcessing ? 'Procesando...' : 'Finalizar registro',
                onPressed: _isProcessing ? null : _handleFinish,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _signatureController.dispose();
    super.dispose();
  }
}

// Painter para el borde punteado del contenedor de firma
class _SignatureBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  _SignatureBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashSpace,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(strokeWidth / 2, strokeWidth / 2, size.width - strokeWidth, size.height - strokeWidth),
          Radius.circular(radius),
        ),
      );

    final dashPath = _createDashedPath(path, dashWidth, dashSpace);
    canvas.drawPath(dashPath, paint);
  }

  Path _createDashedPath(Path source, double dashWidth, double dashSpace) {
    final dashedPath = Path();
    for (final metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final nextDistance = distance + dashWidth;
        final segment = metric.extractPath(distance, nextDistance);
        dashedPath.addPath(segment, Offset.zero);
        distance = nextDistance + dashSpace;
      }
    }
    return dashedPath;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
