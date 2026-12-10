import 'package:material_ui/material_ui.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../domain/item_request_entry.dart';
import '../../domain/item_request_stock_option.dart';
import 'item_request_action_button.dart';

/// Hasil dialog Approve: verifier menekan Approve.
class ItemRequestApproval {
  const ItemRequestApproval({this.store});

  /// Store asal barang yang dikirim ke server; null = tidak dikirim.
  final ItemRequestLocation? store;
}

/// Dialog konfirmasi Approve di tab Verification. Mengembalikan
/// [ItemRequestApproval] bila verifier menekan Approve, null bila dibatalkan.
///
/// Line yang belum punya `location` perlu asal stok. [stores] = lokasi
/// barang ini dari options (sudah disaring per ukuran untuk seragam):
/// - lebih dari satu: verifier wajib memilih dulu;
/// - satu: dipakai langsung, cukup ditampilkan;
/// - kosong: tidak ada stok di mana pun, approve kemungkinan besar ditolak;
/// - null: barang tidak ada di options user ini (mis. Admin, barang
///   departemen lain), server yang menentukan store-nya.
Future<ItemRequestApproval?> showItemRequestApproveDialog(
  BuildContext context,
  ItemRequestEntry item, {
  List<ItemRequestLocation>? stores,
}) {
  return showDialog<ItemRequestApproval>(
    context: context,
    builder: (_) => _ApproveDialog(item: item, stores: stores),
  );
}

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.item, required this.stores});

  final ItemRequestEntry item;
  final List<ItemRequestLocation>? stores;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> {
  ItemRequestLocation? _selected;

  ItemRequestEntry get _item => widget.item;

  /// Verifier harus memilih sendiri: line belum punya store dan barangnya
  /// ada di lebih dari satu store.
  bool get _mustChoose =>
      _item.location == null && (widget.stores?.length ?? 0) > 1;

  /// Store yang dikirim ke server.
  ItemRequestLocation? get _store {
    if (_item.location != null) return null;
    final stores = widget.stores;
    if (stores == null || stores.isEmpty) return null;
    return stores.length == 1 ? stores.single : _selected;
  }

  String _stockText(num? stock) {
    if (stock == null) return '';
    final unit = _item.unit;
    return 'Stock ${formatInventoryQuantity(stock)}${unit.isEmpty ? '' : ' $unit'}';
  }

  Widget _storeInfo() {
    final location = _item.location;
    final stores = widget.stores;

    if (location != null) {
      return _StoreNote(
        icon: Icons.store_mall_directory_outlined,
        text: 'Taken from ${location.label}',
      );
    }
    if (stores == null) {
      return const _StoreNote(
        icon: Icons.info_outline_rounded,
        text: 'The store will be chosen by the server.',
      );
    }
    if (stores.isEmpty) {
      return _StoreNote(
        icon: Icons.warning_amber_rounded,
        text: 'This item has no stock in any store. Approval will likely fail.',
        color: AppColors.rejected,
      );
    }
    if (stores.length == 1) {
      final store = stores.single;
      final stock = _stockText(store.stock);
      return _StoreNote(
        icon: Icons.store_mall_directory_outlined,
        text: 'Taken from ${store.label}${stock.isEmpty ? '' : ' · $stock'}',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Take from store',
          style: AppTextStyles.caption.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.textMid,
          ),
        ),
        const SizedBox(height: 6),
        for (final store in stores) ...[
          _StoreTile(
            label: store.label,
            stock: _stockText(store.stock),
            short: store.stock != null && store.stock! < _item.quantity,
            selected: _selected != null && _selected!.sameStoreAs(store),
            onTap: () => setState(() => _selected = store),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _DecisionDialog(
      item: _item,
      title: 'Approve request?',
      icon: Icons.check,
      color: AppColors.present,
      background: AppColors.presentBg,
      confirmLabel: 'Approve',
      confirmFilled: true,
      confirmEnabled: !_mustChoose || _selected != null,
      extra: _storeInfo(),
      result: () => ItemRequestApproval(store: _store),
    );
  }
}

/// Satu baris keterangan store di dialog Approve.
class _StoreNote extends StatelessWidget {
  const _StoreNote({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textMid;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: c),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.caption.copyWith(color: c, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// Pilihan store (gaya radio) di dialog Approve.
class _StoreTile extends StatelessWidget {
  const _StoreTile({
    required this.label,
    required this.stock,
    required this.short,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String stock;

  /// Stok di store ini kurang dari jumlah yang diminta.
  final bool short;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.presentBg : AppColors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected ? AppColors.present : AppColors.border,
        ),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: selected ? AppColors.present : AppColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (stock.isNotEmpty)
                Text(
                  short ? '$stock · not enough' : stock,
                  style: AppTextStyles.caption.copyWith(
                    color: short ? AppColors.rejected : AppColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog konfirmasi Reject. Server tidak menyimpan alasan penolakan, jadi
/// tidak ada kolom alasan. Mengembalikan true bila verifier menekan Reject,
/// false bila dibatalkan.
Future<bool> showItemRequestRejectDialog(
  BuildContext context,
  ItemRequestEntry item,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _DecisionDialog(
      item: item,
      title: 'Reject request?',
      icon: Icons.close,
      color: AppColors.rejected,
      background: AppColors.rejectedBg,
      confirmLabel: 'Reject',
      confirmFilled: false,
      result: () => true,
    ),
  );
  return confirmed == true;
}

/// Dialog konfirmasi keputusan HOD atas seragam HR & GA. Tanpa pilihan store:
/// stok baru dipotong saat Inventory Admin meng-approve. Mengembalikan true
/// bila HOD menekan tombol konfirmasi.
Future<bool> showItemRequestHodDecisionDialog(
  BuildContext context,
  ItemRequestEntry item, {
  required bool approve,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _DecisionDialog(
      item: item,
      title: approve ? 'Approve as HOD?' : 'Reject as HOD?',
      icon: approve ? Icons.check : Icons.close,
      color: approve ? AppColors.present : AppColors.rejected,
      background: approve ? AppColors.presentBg : AppColors.rejectedBg,
      confirmLabel: approve ? 'Approve' : 'Reject',
      confirmFilled: approve,
      result: () => true,
      extra: _StoreNote(
        icon: Icons.info_outline_rounded,
        text: approve
            ? 'It moves on to the Inventory Admins of HR & GA for '
                'verification.'
            : 'The request is rejected and the Inventory Admins will not '
                'see it.',
      ),
    ),
  );
  return confirmed == true;
}

/// Kerangka dialog: ikon bulat + judul, ringkasan request, [extra] opsional,
/// lalu tombol Cancel dan konfirmasi. [result] dipanggil saat konfirmasi
/// ditekan dan nilainya jadi hasil `showDialog`; Cancel / ketuk di luar
/// dialog = pop tanpa nilai (null).
class _DecisionDialog extends StatelessWidget {
  const _DecisionDialog({
    required this.item,
    required this.title,
    required this.icon,
    required this.color,
    required this.background,
    required this.confirmLabel,
    required this.confirmFilled,
    required this.result,
    this.extra,
    this.confirmEnabled = true,
  });

  final ItemRequestEntry item;
  final String title;
  final IconData icon;
  final Color color;
  final Color background;
  final String confirmLabel;
  final bool confirmFilled;
  final Object? Function() result;
  final Widget? extra;

  /// False = tombol konfirmasi nonaktif (mis. store belum dipilih).
  final bool confirmEnabled;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: background, shape: BoxShape.circle),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: AppTextStyles.sectionTitle)),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${item.code} · ${item.requesterName}',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '${item.itemLabel} — ${item.quantityLabel}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(height: 1.4),
            ),
            if (extra != null) ...[
              const SizedBox(height: 14),
              extra!,
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.text,
                        side: BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.buttonText
                            .copyWith(color: AppColors.text, fontSize: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ItemRequestActionButton(
                    label: confirmLabel,
                    icon: icon,
                    filled: confirmFilled,
                    onPressed: confirmEnabled
                        ? () => Navigator.of(context).pop(result())
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
