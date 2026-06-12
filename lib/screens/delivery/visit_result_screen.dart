import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../models/delivery.dart';

class VisitResultScreen extends StatefulWidget {
  const VisitResultScreen({super.key});

  @override
  State<VisitResultScreen> createState() => _VisitResultScreenState();
}

class _VisitResultScreenState extends State<VisitResultScreen> {
  static const _mainOptions = [
    'SI VIVE',
    'NO VIVE',
    'NO SE PUDO COMPROBAR',
    'CALLE NO EXISTE',
    'NUMERO NO EXISTE',
    'ZONA DE RIESGO',
  ];

  static const Map<String, List<String>> _subOptions = {
    'SI VIVE': [
      'AVISO BAJO PUERTA',
      'MENSAJE CON FAMILIAR',
      'NEGATIVA DE PAGO',
      'SEGUIMIENTO',
      'PROMESA DE PAGO',
      'COL. PRIVADA SIN ACCESO',
    ],
    'NO VIVE': ['NO LO CONOCEN', 'VIVÍA ANTES', 'RENTABA', 'CASA DESHABITADA', 'CASA ABANDONADA'],
    'NO SE PUDO COMPROBAR': ['COL. PRIVADA SIN ACCESO', 'AVISO BAJO PUERTA'],
  };

  String? _mainResult;
  String? _subResult;
  final _altPhoneController = TextEditingController();
  DateTime? _paymentDate;
  final _paymentAmountController = TextEditingController();

  bool get _showSubDropdown => _subOptions.containsKey(_mainResult);
  bool get _showAltPhone => _mainResult == 'SI VIVE' || _mainResult == 'NO VIVE';
  bool get _showPaymentFields => _mainResult == 'SI VIVE' && _subResult == 'PROMESA DE PAGO';

  bool get _isValid {
    if (_mainResult == null) return false;
    if (_showSubDropdown && _subResult == null) return false;
    return true;
  }

  @override
  void dispose() {
    _altPhoneController.dispose();
    _paymentAmountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_isValid) return;
    context.pop(
      VisitResult(
        mainResult: _mainResult!,
        subResult: _subResult,
        alternatePhone: _altPhoneController.text.trim().isEmpty ? null : _altPhoneController.text.trim(),
        paymentDate: _paymentDate,
        paymentAmount: double.tryParse(_paymentAmountController.text.trim()),
      ),
    );
  }

  Future<void> _pickPaymentDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _paymentDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color.fromARGB(0, 236, 208, 208),
        elevation: 0,
        centerTitle: true,
        leadingWidth: AppSpacing.pagePaddingHorizontal + 50.w,
        titleSpacing: 0,
        leading: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 20.w),
            child: IconButton(
              icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
              onPressed: () => context.pop(),
              splashRadius: 24.r,
            ),
          ),
        ),
        title: const Text('Formulario'),
        titleTextStyle: AppTextStyles.appBarTitle,
        shape: Border(
          bottom: BorderSide(color: AppColors.textHint, width: .5.w),
        ),
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Resultado principal ───────────────────────────────────────
            Text('Resultado', style: AppTextStyles.bodyMedium),
            SizedBox(height: AppSpacing.sm),
            _buildDropdown(
              value: _mainResult,
              hint: 'Seleccionar resultado',
              items: _mainOptions,
              onChanged: (v) => setState(() {
                _mainResult = v;
                _subResult = null;
              }),
            ),

            // ── Sub-resultado ─────────────────────────────────────────────
            if (_showSubDropdown) ...[
              SizedBox(height: AppSpacing.lg),
              Text('Detalle', style: AppTextStyles.bodyMedium),
              SizedBox(height: AppSpacing.sm),
              _buildDropdown(
                value: _subResult,
                hint: 'Seleccionar detalle',
                items: _subOptions[_mainResult]!,
                onChanged: (v) => setState(() => _subResult = v),
              ),
            ],

            // ── Teléfono alterno (SI VIVE o NO VIVE) ─────────────────────
            if (_showAltPhone) ...[
              SizedBox(height: AppSpacing.lg),
              Text('Teléfono alterno', style: AppTextStyles.bodyMedium),
              SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _altPhoneController,
                keyboardType: TextInputType.phone,
                style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                decoration: _inputDecoration('Número de teléfono alterno'),
              ),
            ],

            // ── Promesa de pago (SI VIVE + PROMESA DE PAGO) ──────────────
            if (_showPaymentFields) ...[
              SizedBox(height: AppSpacing.lg),
              Text('Fecha de pago', style: AppTextStyles.bodyMedium),
              SizedBox(height: AppSpacing.sm),
              GestureDetector(
                onTap: _pickPaymentDate,
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _paymentDate != null
                            ? '${_paymentDate!.day.toString().padLeft(2, '0')}/'
                                  '${_paymentDate!.month.toString().padLeft(2, '0')}/'
                                  '${_paymentDate!.year}'
                            : 'Seleccionar fecha',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: _paymentDate != null ? const Color(0xFF171717) : const Color(0xFF6D6E71),
                        ),
                      ),
                      Icon(Icons.calendar_today_outlined, size: 18.sp, color: const Color(0xFF404040)),
                    ],
                  ),
                ),
              ),
              SizedBox(height: AppSpacing.lg),
              Text('Monto de pago', style: AppTextStyles.bodyMedium),
              SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _paymentAmountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                decoration: _inputDecoration('Ej. 500.00'),
              ),
            ],

            SizedBox(height: AppSpacing.xxxl),

            // ── Botón guardar ─────────────────────────────────────────────
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: _isValid
                    ? const LinearGradient(
                        colors: [AppColors.primaryGreen, AppColors.secondaryYellow],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      )
                    : const LinearGradient(colors: [Colors.grey, Colors.grey]),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: ElevatedButton(
                onPressed: _isValid ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                child: Text('Guardar y continuar', style: AppTextStyles.buttonLarge.copyWith(fontSize: 18.sp)),
              ),
            ),

            SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String? value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownMenuFormField<String>(
      expandedInsets: EdgeInsets.zero,
      hintText: hint,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10.r),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10.r),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10.r),
          borderSide: const BorderSide(color: Color(0xFF0779BE), width: 2),
        ),
      ),
      dropdownMenuEntries: items
          .map(
            (item) => DropdownMenuEntry<String>(
              label: item,
              value: item,
              style: ButtonStyle(textStyle: WidgetStateProperty.all(AppTextStyles.bodySmall)),
            ),
          )
          .toList(),
      onSelected: onChanged,
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF6D6E71)),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: const BorderSide(color: Color(0xFF0779BE), width: 2),
      ),
    );
  }
}
