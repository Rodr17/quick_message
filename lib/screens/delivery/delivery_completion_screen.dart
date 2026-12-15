import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/delivery_provider.dart';
import '../../services/storage_service.dart';
import '../../models/delivery.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_input_field.dart';
import '../../utils/user_facing_error.dart';
import '../../providers/update_controller.dart';

class DeliveryCompletionScreen extends StatefulWidget {
  final String deliveryId;

  const DeliveryCompletionScreen({super.key, required this.deliveryId});

  @override
  State<DeliveryCompletionScreen> createState() => _DeliveryCompletionScreenState();
}

class _DeliveryCompletionScreenState extends State<DeliveryCompletionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();
  final _storageService = StorageService();

  File? _evidencePhoto;
  String? _qrScanned;
  bool _isSubmitting = false;

  Future<void> _takePicture() async {
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() => _evidencePhoto = File(photo.path));
      }
    } catch (e, st) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(UserFacingError.report(e, st, AppAction.camara))));
    }
  }

  Future<void> _scanQR() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Escanear QR')),
          body: MobileScanner(
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  setState(() => _qrScanned = barcode.rawValue);
                  Navigator.pop(context);
                  break;
                }
              }
            },
          ),
        ),
      ),
    );
  }

  /// Mientras se guarda, una actualización obligatoria espera.
  Future<void> _completeDelivery() => context.read<UpdateController>().protect(_saveVisit);

  Future<void> _saveVisit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_evidencePhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Por favor toma una foto de evidencia')));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload evidence photo
      final photoUrl = await _storageService.uploadDeliveryEvidence(_evidencePhoto!, widget.deliveryId);

      // Create completion data
      final completion = DeliveryCompletion(
        attendedBy: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        notes: _notesController.text.trim(),
        photoEvidenceUrl: photoUrl,
        qrScanned: _qrScanned,
      );

      if (!mounted) return;

      // Complete delivery
      final deliveryProvider = context.read<DeliveryProvider>();
      final success = await deliveryProvider.completeDelivery(widget.deliveryId, completion);

      if (!mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Entrega completada exitosamente'), backgroundColor: AppColors.primaryGreen),
        );
        context.goNamed('home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(deliveryProvider.errorMessage ?? 'No se pudo guardar la visita. Intenta de nuevo.'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    } catch (e, st) {
      final message = UserFacingError.report(e, st, AppAction.subirFoto);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.errorRed, duration: const Duration(seconds: 6)),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Completar Entrega')),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Información de quien atendió', style: AppTextStyles.heading3),
              SizedBox(height: AppSpacing.xl),

              CustomInputField(
                label: 'Nombre',
                controller: _nameController,
                hintText: 'Nombre de quien atendió',
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Por favor ingresa el nombre';
                  }
                  return null;
                },
              ),

              SizedBox(height: AppSpacing.xl),

              CustomInputField(
                label: 'Teléfono',
                controller: _phoneController,
                hintText: 'Número de contacto',
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Por favor ingresa el teléfono';
                  }
                  return null;
                },
              ),

              SizedBox(height: AppSpacing.xl),

              CustomInputField(
                label: 'Notas',
                controller: _notesController,
                hintText: 'Observaciones o comentarios',
                maxLines: 3,
              ),

              SizedBox(height: AppSpacing.xxxl),

              // QR Scanner
              Card(
                child: ListTile(
                  leading: Icon(
                    _qrScanned != null ? Icons.check_circle : Icons.qr_code_scanner,
                    color: _qrScanned != null ? AppColors.primaryGreen : AppColors.textHint,
                  ),
                  title: const Text('Escanear código QR'),
                  subtitle: _qrScanned != null ? Text('QR: $_qrScanned') : null,
                  trailing: const Icon(Icons.camera_alt),
                  onTap: _scanQR,
                ),
              ),

              SizedBox(height: AppSpacing.xl),

              // Photo evidence
              Card(
                child: ListTile(
                  leading: Icon(
                    _evidencePhoto != null ? Icons.check_circle : Icons.photo_camera,
                    color: _evidencePhoto != null ? AppColors.primaryGreen : AppColors.textHint,
                  ),
                  title: const Text('Foto de evidencia *'),
                  subtitle: _evidencePhoto != null ? const Text('Foto capturada') : null,
                  trailing: const Icon(Icons.camera_alt),
                  onTap: _takePicture,
                ),
              ),

              if (_evidencePhoto != null) ...[
                SizedBox(height: AppSpacing.lg),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(_evidencePhoto!, height: 200, width: double.infinity, fit: BoxFit.cover),
                ),
              ],

              SizedBox(height: AppSpacing.huge),

              CustomButton(text: 'Finalizar Visita', onPressed: _completeDelivery, isLoading: _isSubmitting),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }
}
