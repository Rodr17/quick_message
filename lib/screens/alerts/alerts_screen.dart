import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:quick_message/config/app_colors.dart';
import 'package:quick_message/config/app_spacing.dart';
import '../../config/app_text_styles.dart';
import '../../models/delivery.dart';
import '../../providers/auth_provider.dart';
import '../../providers/delivery_provider.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String? _debtorFilter;
  DeliveryType? _deliveryTypeFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = context.read<AuthProvider>();
      if (authProvider.firebaseUser != null) {
        context.read<DeliveryProvider>().listenToAllDriverDeliveries(authProvider.firebaseUser!.uid);
      }
    });
  }

  List<Delivery> _applyFilters(List<Delivery> deliveries) {
    return deliveries.where((d) {
      if (_deliveryTypeFilter != null && d.deliveryType != _deliveryTypeFilter) return false;
      if (_debtorFilter != null &&
          _debtorFilter!.isNotEmpty &&
          !d.debtorName.toLowerCase().contains(_debtorFilter!.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  void _showDebtorFilter(List<Delivery> deliveries) {
    final uniqueNames = deliveries.map((d) => d.debtorName).toSet().toList()..sort();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (ctx) => _DebtorFilterSheet(
        debtorNames: uniqueNames,
        selected: _debtorFilter,
        onSelected: (name) {
          setState(() => _debtorFilter = name);
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showDeliveryTypeFilter() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tipo de entrega', style: AppTextStyles.heading2),
              SizedBox(height: 8.h),
              ...[null, DeliveryType.visita, DeliveryType.cobranza].map((type) {
                final label = type == null ? 'Todos' : type.label;
                final isSelected = _deliveryTypeFilter == type;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(label, style: AppTextStyles.bodyLarge),
                  trailing: isSelected ? Icon(Icons.check, color: AppColors.primaryGreen) : null,
                  onTap: () {
                    setState(() => _deliveryTypeFilter = type);
                    Navigator.pop(ctx);
                  },
                );
              }),
              SizedBox(height: 8.h),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final period = date.hour >= 12 ? 'PM' : 'AM';
    final minute = date.minute.toString().padLeft(2, '0');
    return '${months[date.month - 1]} ${date.day.toString().padLeft(2, '0')}, ${date.year} at $hour:$minute $period';
  }

  String _statusLabel(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.entregada:
        return 'Entregado';
      case DeliveryStatus.enRuta:
        return 'En progreso';
      case DeliveryStatus.pendiente:
        return 'Pendiente';
      case DeliveryStatus.disponible:
        return 'Disponible';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        backgroundColor: AppColors.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        title: Text('Historial de entregas'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp, height: 1.56.h),
        shape: Border(
          bottom: BorderSide(color: AppColors.dividerGray, width: AppSpacing.borderWidthThin),
        ),
      ),
      body: Consumer<DeliveryProvider>(
        builder: (context, deliveryProvider, child) {
          final filtered = _applyFilters(deliveryProvider.allDriverDeliveries);

          return Column(
            children: [
              // Filter buttons section
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.pagePaddingHorizontal + 5.w,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  border: Border(
                    bottom: BorderSide(color: AppColors.backgroundDisabled, width: AppSpacing.borderWidthThin),
                  ),
                ),
                child: Column(
                  children: [
                    // First row
                    Row(
                      children: [
                        Expanded(child: _buildFilterButton('Vencimiento', null, null)),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: _buildFilterButton(
                            'Deudor',
                            _debtorFilter,
                            () => _showDebtorFilter(deliveryProvider.allDriverDeliveries),
                            onClear: () => setState(() => _debtorFilter = null),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.md),
                    // Second row
                    Row(
                      children: [
                        Expanded(
                          child: _buildFilterButton(
                            'Tipo de entrega',
                            _deliveryTypeFilter?.label,
                            _showDeliveryTypeFilter,
                            onClear: () => setState(() => _deliveryTypeFilter = null),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          width: 50.w,
                          height: 38.h,
                          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: AppColors.borderGray),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Image.asset('assets/icons/common/filter.png', width: 25.w, height: 25.h),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Delivery history list
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history, size: 64.sp, color: AppColors.textHint),
                            SizedBox(height: 16.h),
                            Text('No hay entregas registradas', style: AppTextStyles.bodyLarge),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.pagePaddingHorizontal + 5.w,
                          vertical: AppSpacing.sm,
                        ),
                        separatorBuilder: (context, index) => SizedBox(height: 12.h),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final delivery = filtered[index];
                          final date = delivery.completedAt ?? delivery.deadline;
                          return _buildDeliveryCard(
                            name: delivery.debtorName,
                            type: delivery.deliveryType.label,
                            date: _formatDate(date),
                            status: _statusLabel(delivery.status),
                            showPDFButton: false,
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterButton(String label, String? activeValue, VoidCallback? onTap, {VoidCallback? onClear}) {
    final isActive = activeValue != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38.h,
        padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: isActive ? AppColors.primaryGreen : AppColors.borderGray),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isActive ? activeValue : label,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.inputLabel.copyWith(
                  color: isActive ? AppColors.primaryGreen : const Color(0xFF404040),
                ),
              ),
            ),
            if (isActive && onClear != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close, size: 14.sp, color: AppColors.primaryGreen),
              )
            else
              Icon(Icons.keyboard_arrow_down, size: 16.sp, color: const Color(0xFF404040)),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryCard({
    required String name,
    required String type,
    required String date,
    required String status,
    required bool showPDFButton,
  }) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.dividerGray),
        borderRadius: BorderRadius.circular(8.r),
        boxShadow: const [BoxShadow(color: Color(0x0C000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with name, type and status
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                    ),
                    SizedBox(height: 4.h),
                    Text(type, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              _buildStatusBadge(status),
            ],
          ),
          SizedBox(height: 6.h),
          // Date with icon
          Row(
            spacing: 4.w,
            children: [
              Icon(Icons.schedule, size: 12.sp, color: const Color(0xFF737373)),
              Text(
                date,
                style: AppTextStyles.bodySmall.copyWith(color: const Color(0xFF737373), height: 1.33.h),
              ),
            ],
          ),
          // PDF download button if needed
          if (showPDFButton) ...[
            SizedBox(height: 10.h),
            GestureDetector(
              onTap: () {},
              child: Text(
                'Descargar el PDF',
                style: AppTextStyles.link.copyWith(color: const Color(0xFF0779BE), decoration: TextDecoration.none),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color startColor, endColor;
    Color? mediumColor;

    switch (status) {
      case 'Entregado':
        startColor = AppColors.primaryGreen;
        endColor = AppColors.secondaryYellow;
        break;
      case 'En progreso':
        startColor = const Color(0xFF0779BE);
        mediumColor = AppColors.accentBlue;
        endColor = const Color(0xFF99E6FF);
        break;
      case 'Pendiente':
        startColor = AppColors.errorRed;
        endColor = const Color(0xFFFF0000);
        break;
      default:
        startColor = Colors.grey;
        endColor = Colors.grey;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: AppSpacing.xs),
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          colors: (mediumColor != null) ? [startColor, mediumColor, endColor] : [startColor, endColor],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      ),
      child: Text(status, style: AppTextStyles.badge.copyWith(color: Colors.white)),
    );
  }
}

// Widget separado para el filtro de Deudor (necesita estado propio para el buscador)
class _DebtorFilterSheet extends StatefulWidget {
  final List<String> debtorNames;
  final String? selected;
  final ValueChanged<String?> onSelected;

  const _DebtorFilterSheet({required this.debtorNames, required this.selected, required this.onSelected});

  @override
  State<_DebtorFilterSheet> createState() => _DebtorFilterSheetState();
}

class _DebtorFilterSheetState extends State<_DebtorFilterSheet> {
  late List<String> _filtered;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filtered = widget.debtorNames;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    setState(() {
      _filtered = widget.debtorNames.where((n) => n.toLowerCase().contains(query.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, scrollController) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w).copyWith(top: 20.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filtrar por Deudor', style: AppTextStyles.heading2),
              SizedBox(height: 12.h),
              TextField(
                controller: _controller,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  hintText: 'Buscar deudor...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                ),
              ),
              SizedBox(height: 8.h),
              if (widget.selected != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Todos', style: AppTextStyles.bodyLarge),
                  onTap: () => widget.onSelected(null),
                ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: _filtered.length,
                  itemBuilder: (ctx, i) {
                    final name = _filtered[i];
                    final isSelected = widget.selected == name;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(name, style: AppTextStyles.bodyLarge),
                      trailing: isSelected ? Icon(Icons.check, color: AppColors.primaryGreen) : null,
                      onTap: () => widget.onSelected(name),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
