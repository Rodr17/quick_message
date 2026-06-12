import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../config/app_colors.dart';
import '../../../../config/app_text_styles.dart';
import '../../../../config/app_spacing.dart';
import '../../../../widgets/common/gradient_button.dart';

class Step3Documents extends StatefulWidget {
  final String userId;
  final Function(Map<String, dynamic>) onNext;

  const Step3Documents({super.key, required this.userId, required this.onNext});

  @override
  State<Step3Documents> createState() => _Step3DocumentsState();
}

class _Step3DocumentsState extends State<Step3Documents> {
  final Map<String, File?> _documents = {
    'ine_front': null,
    'ine_back': null,
    'proof_address': null,
    'curp': null,
    'rfc': null,
    'repuve': null,
  };

  Future<void> _pickDocument(String key) async {
    // Mostrar diálogo para elegir fuente
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 30.h),

            Center(child: Text('Cargar documento', style: AppTextStyles.heading3)),

            Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: Text('Tomar foto', style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter')),
                  onTap: () => Navigator.pop(context, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: Text('Seleccionar de galería', style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter')),
                  onTap: () => Navigator.pop(context, ImageSource.gallery),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source);
      if (pickedFile != null) {
        setState(() => _documents[key] = File(pickedFile.path));
      }
    } catch (e) {
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleNext() async {
    // Validar documentos obligatorios
    if (_documents['ine_front'] == null || _documents['ine_back'] == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('INE frontal y trasera son obligatorios')));
      return;
    }

    // Don't upload now, just pass the File objects
    // They will be uploaded after user registration with proper userId
    final Map<String, File> documentFiles = {};
    for (var entry in _documents.entries) {
      if (entry.value != null) {
        documentFiles[entry.key] = entry.value!;
      }
    }

    widget.onNext({'documentFiles': documentFiles});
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
                      child: Image.asset('assets/icons/steps/step3_icon.png', fit: BoxFit.contain),
                    ),

                    SizedBox(width: 15.w),

                    Text('Carga de documentos', style: AppTextStyles.heading2),
                  ],
                ),

                SizedBox(height: AppSpacing.xs),

                Text(
                  'Introduce tu correo electrónico y contraseña. Si la olvidas, debes usar la opción "Olvidé mi contraseña".',
                  style: AppTextStyles.bodyMedium,
                ),

                SizedBox(height: AppSpacing.xxl),

                // Sección de INE
                Text(
                  'Identificación Oficial (INE)',
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF171717),
                    height: 0,
                  ),
                ),
                Text(
                  'Tenga lista su cámara para escanear su documento',
                  style: AppTextStyles.bodySmall.copyWith(height: 0, color: AppColors.textSecondary),
                ),

                _buildDocumentTile('Por delante', 'ine_front'),
                _buildDocumentTile('Por detrás', 'ine_back'),

                SizedBox(height: 40.h),

                // Sección de documentos personales
                Text('Documentos Personales', style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  'Suba una foto clara o pdf de su documento',
                  style: AppTextStyles.bodySmall.copyWith(height: 0, color: AppColors.textSecondary),
                ),

                _buildDocumentTile('Comprobante de domicilio', 'proof_address'),
                _buildDocumentTile('Clave Única de Registro de Población (CURP)', 'curp'),
                _buildDocumentTile('Registro Federal de Contribuyentes (RFC)', 'rfc'),

                SizedBox(height: 40.h),

                // Sección REPUVE
                Text(
                  'Registro Público Vehicular (REPUVE)',
                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Suba una foto clara de su documento',
                  style: AppTextStyles.bodySmall.copyWith(height: 0, color: AppColors.textSecondary),
                ),

                _buildDocumentTile('Registro Público Vehicular (REPUVE)', 'repuve'),

                SizedBox(height: AppSpacing.xxxl),
              ],
            ),
          ),
        ),
        // Botón al final de la pantalla
        Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              GradientButton(text: 'Continuar', onPressed: _handleNext),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentTile(String label, String key) {
    final hasFile = _documents[key] != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: AppSpacing.xl),

        // Label del documento
        Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717), fontWeight: FontWeight.w400),
        ),

        SizedBox(height: 8.h),

        // Área de carga con diseño de Figma
        GestureDetector(
          onTap: () => _pickDocument(key),
          child: hasFile
              ? Container(
                  width: double.infinity,
                  height: 160.h,
                  decoration: BoxDecoration(
                    color: AppColors.primaryGreen.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: AppColors.primaryGreen, width: 2),
                  ),
                  child: Stack(
                    children: [
                      // Imagen del documento
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: Image.file(
                          _documents[key]!,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      // Overlay con check
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.primaryGreen.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Center(
                          child: Icon(Icons.check_circle, size: 48.sp, color: AppColors.primaryGreen),
                        ),
                      ),
                    ],
                  ),
                )
              : CustomPaint(
                  painter: _DashedBorderPainter(
                    color: const Color(0xFFA3A3A3),
                    strokeWidth: 2,
                    dashWidth: 2,
                    dashSpace: 2,
                    radius: 10,
                  ),
                  child: Container(
                    width: double.infinity,
                    height: 160.h,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Icono de cámara
                          Icon(Icons.camera_alt, size: 45.sp, color: const Color(0xFFA3A3A3)),
                          SizedBox(height: 3.h),
                          // Texto
                          Text(
                            'Toca para escanear\nó cargar el documento',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// Painter para el borde punteado
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double radius;

  _DashedBorderPainter({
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
