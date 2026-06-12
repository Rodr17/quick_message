import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../widgets/common/gradient_button.dart';

/// Pantalla para escanear el código QR del documento de la entrega.
///
/// Retorna el valor del QR escaneado (String) vía [context.pop(qrCode)]
/// o null si el usuario cancela.
class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  MobileScannerController _scannerController = MobileScannerController(autoStart: false);
  String? _scannedCode;
  bool _isConfirmed = false;
  bool _isScanning = false;
  final TextEditingController _manualController = TextEditingController();

  @override
  void dispose() {
    _scannerController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isConfirmed) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null) return;

    _scannerController.stop();
    setState(() {
      _scannedCode = barcode!.rawValue;
    });
  }

  void _confirm() {
    final code = _scannedCode ?? _manualController.text.trim();
    if (code.isEmpty) return;
    setState(() => _isConfirmed = true);

    context.pop(code);
  }

  void _rescan() {
    _scannerController.dispose();
    _scannerController = MobileScannerController(autoStart: false);
    setState(() {
      _scannedCode = null;
      _isScanning = false;
      _manualController.clear();
    });
  }

  void _startScanning() {
    setState(() => _isScanning = true);
    _scannerController.start();
  }

  void _openManualEntry() {
    _manualController.clear();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.pagePaddingHorizontal,
            right: AppSpacing.pagePaddingHorizontal,
            top: AppSpacing.pagePaddingVertical,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.pagePaddingVertical,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Divisor
              Center(
                child: Container(
                  width: 100.w,
                  height: 5.h,
                  decoration: BoxDecoration(color: AppColors.dividerGray, borderRadius: BorderRadius.circular(5.r)),
                ),
              ),

              SizedBox(height: 30.h),
              Text('Número de código QR', style: AppTextStyles.bodyMedium),
              SizedBox(height: 5.h),
              TextField(
                controller: _manualController,
                autofocus: true,
                onChanged: (_) => setModalState(() {}),
                decoration: InputDecoration(
                  hintText: 'Ingresa el número de código QR',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r)),
                ),
              ),
              SizedBox(height: 27.h),
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  text: 'Capturar',
                  onPressed: () {
                    final text = _manualController.text.trim();
                    if (text.isEmpty) return;
                    ctx.pop();
                    setState(() => _scannedCode = text);
                  },
                ),
              ),
              SizedBox(height: 27.h),
            ],
          ),
        ),
      ),
    );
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
              // Visor del scanner con borde de gradiente azul angular
              Expanded(
                child: _QrScannerBorder(
                  child: _scannedCode != null
                      ? _ScannedResult(code: _scannedCode!, onRescan: _rescan)
                      : _isScanning
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10.r),
                          child: MobileScanner(controller: _scannerController, onDetect: _onDetect),
                        )
                      : const _QrPlaceholder(),
                ),
              ),

              SizedBox(height: 24.h),

              // Enlace para ingreso manual
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary),
                  children: [
                    const TextSpan(text: 'Si no te funciona la cámara ingresa\nel '),
                    TextSpan(
                      text: 'número de código QR',
                      style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700),
                      recognizer: TapGestureRecognizer()..onTap = _openManualEntry,
                    ),
                  ],
                ),
              ),

              SizedBox(height: 36.h),

              // Botón principal
              SizedBox(
                width: double.infinity,
                height: 47.h,
                child: GradientButton(
                  text: _scannedCode != null ? 'Confirmar QR' : 'Escanear',
                  onPressed: _scannedCode != null ? _confirm : (_isScanning ? null : _startScanning),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Borde con gradiente azul angular alrededor del visor
class _QrScannerBorder extends StatelessWidget {
  final Widget child;

  const _QrScannerBorder({required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GradientBorderPainter(),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(8.5.r),
            child: ClipRRect(child: child),
          ),

          // Navegación anterior
          Positioned(
            top: 15.h,
            left: 15.w,
            child: _BackButton(onTap: () => context.pop()),
          ),
        ],
      ),
    );
  }
}

/// Placeholder inicial: fondo gris + icóno QR + instrucciones (antes de activar cámara)
class _QrPlaceholder extends StatelessWidget {
  const _QrPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.backgroundDisabled, borderRadius: BorderRadius.circular(8.r)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/icons/common/qr.png', fit: BoxFit.contain, width: 48.w, height: 48.h),
          SizedBox(height: 10.h),
          Text('Escanee código\nQR de la carta.', style: AppTextStyles.bodyLarge, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Painter para borde con gradiente azul angular (simulando sweep gradient)
class _GradientBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = 10.0.w;
    final rect = Rect.fromLTWH(strokeWidth / 2, strokeWidth / 2, size.width - strokeWidth, size.height - strokeWidth);
    final radius = Radius.circular(10.r);
    final rrect = RRect.fromRectAndRadius(rect, radius);

    final paint = Paint()
      ..shader = SweepGradient(
        colors: const [AppColors.accentBlue, Color(0xFF106B88)],
        transform: GradientRotation(.83.r),
        stops: const [.3, 1],
        startAngle: 1.r,
      ).createShader(rect)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Widget para mostrar el resultado del escaneo con opción de volver a escanear
class _ScannedResult extends StatelessWidget {
  final String code;
  final VoidCallback onRescan;

  const _ScannedResult({required this.code, required this.onRescan});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8.r)),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/icons/common/qr.png',
              fit: BoxFit.contain,
              width: 48.w,
              height: 48.h,
              color: AppColors.primaryGreen,
            ),
            SizedBox(height: 10.h),
            Text('QR escaneado', style: AppTextStyles.heading4.copyWith(color: AppColors.primaryGreen)),
            SizedBox(height: 10.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Text(
                code,
                style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(height: 20.h),
            GestureDetector(
              onTap: onRescan,
              child: Text(
                'Volver a escanear',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.accentBlue,
                  decorationColor: AppColors.accentBlue,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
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
