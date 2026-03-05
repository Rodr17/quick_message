import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../config/app_colors.dart';
import '../../../../config/app_text_styles.dart';
import '../../../../config/app_spacing.dart';
import '../../../../widgets/common/gradient_button.dart';
import '../../../../widgets/common/custom_input_field.dart';
import '../../../../models/user.dart';

class Step4BankCard extends StatefulWidget {
  final String userId;
  final Function(Map<String, dynamic>) onNext;

  const Step4BankCard({super.key, required this.userId, required this.onNext});

  @override
  State<Step4BankCard> createState() => _Step4BankCardState();
}

class _Step4BankCardState extends State<Step4BankCard> {
  final _formKey = GlobalKey<FormState>();
  final _holderNameController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _bankNameController = TextEditingController();

  void _handleNext() {
    if (!_formKey.currentState!.validate()) return;

    final bankCard = BankCard(
      holderName: _holderNameController.text.trim(),
      cardNumber: _cardNumberController.text.trim(),
      bankName: _bankNameController.text.trim(),
      signatureUrl: '', // Will be filled after signature in step 5
    );

    widget.onNext({'bankCard': bankCard});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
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
                        child: Image.asset('assets/icons/steps/step4_icon.png', fit: BoxFit.contain),
                      ),

                      SizedBox(width: 15.w),

                      Text('Tarjeta bancaria', style: AppTextStyles.heading2),
                    ],
                  ),

                  SizedBox(height: AppSpacing.xs),

                  Text(
                    'Agrega tu tarjeta a donde te depositaremos el pago de entregas. Datos meramente informativos, no se le realizara ningún cargo.',
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
                  ),

                  SizedBox(height: AppSpacing.xl),

                  CustomInputField(
                    label: 'Nombre del titular',
                    controller: _holderNameController,
                    hintText: 'Escribe el nombre completo del titular',
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa el nombre del titular';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.xl),

                  CustomInputField(
                    label: 'Número de tarjeta',
                    controller: _cardNumberController,
                    hintText: '0000 0000 0000 0000',
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa el número';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.xl),

                  CustomInputField(
                    label: 'Banco',
                    controller: _bankNameController,
                    hintText: 'Nombre del banco',
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa el banco';
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _handleNext(),
                  ),

                  SizedBox(height: 7.h),
                ],
              ),
            ),
          ),
        ),

        // Botón al final de la pantalla
        Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            children: [
              GradientButton(text: 'Continuar', onPressed: _handleNext),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _holderNameController.dispose();
    _cardNumberController.dispose();
    _bankNameController.dispose();
    super.dispose();
  }
}
