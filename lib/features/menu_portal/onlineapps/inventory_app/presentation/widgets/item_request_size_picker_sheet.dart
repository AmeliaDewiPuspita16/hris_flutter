import 'package:material_ui/material_ui.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../domain/item_request_stock_option.dart';

/// Bottom sheet "Select Size" untuk barang seragam (`uses_sizes`). Isinya
/// `sizes` dari options: ukuran yang masih ada stoknya.
///
/// Mengembalikan [ItemRequestSize] yang dipilih lewat Navigator.pop, atau
/// null bila ditutup tanpa memilih.
class ItemRequestSizePickerSheet extends StatelessWidget {
  const ItemRequestSizePickerSheet({
    super.key,
    required this.item,
    this.selectedId,
    this.takenIds = const {},
  });

  final ItemRequestStockOption item;
  final int? selectedId;

  /// Ukuran barang ini yang sudah dipakai di baris lain: server menolak
  /// barang + ukuran yang sama dua kali dalam satu request.
  final Set<int> takenIds;

  static Future<ItemRequestSize?> show(
    BuildContext context, {
    required ItemRequestStockOption item,
    int? selectedId,
    Set<int> takenIds = const {},
  }) {
    return showModalBottomSheet<ItemRequestSize>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ItemRequestSizePickerSheet(
        item: item,
        selectedId: selectedId,
        takenIds: takenIds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = item.unit;

    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text('Select Size', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 2),
            Text(
              item.name,
              style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: item.sizes.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: AppColors.border),
                itemBuilder: (context, index) {
                  final size = item.sizes[index];
                  final selected = size.id == selectedId;
                  final taken = takenIds.contains(size.id);
                  final stock = size.stock;

                  return InkWell(
                    onTap: taken ? null : () => Navigator.of(context).pop(size),
                    child: Opacity(
                      opacity: taken ? 0.45 : 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                size.name,
                                style: AppTextStyles.body.copyWith(
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              [
                                if (stock != null)
                                  'Stock: ${formatInventoryQuantity(stock)}'
                                      '${unit.isEmpty ? '' : ' $unit'}',
                                if (taken) 'Already added',
                              ].join(' · '),
                              style: AppTextStyles.caption
                                  .copyWith(color: AppColors.textMuted),
                            ),
                            if (selected) ...[
                              const SizedBox(width: 8),
                              Icon(Icons.check,
                                  size: 18, color: AppColors.primaryText),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
