import 'package:material_ui/material_ui.dart';

import '../../../../../../core/logging/app_logger.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../data/inventory_item_request_repository.dart';
import '../../domain/item_request_detail.dart';
import '../../domain/item_request_entry.dart';
import '../../domain/item_request_hod.dart';
import '../../domain/item_request_status.dart';
import 'item_request_action_button.dart';
import 'item_request_parts.dart';
import 'item_request_stock_icon.dart';

/// Membuka sheet detail satu request
///
/// Tombol dibawah sheet hanya muncul untuk callback yang diisi:
/// - [onApprove] / [onReject]: dari tab Verification.
/// - [onEdit] / [onCancel]: dari tab Request, untuk request milik sendiri
///   yang masih pending.
/// Tanpa satupun callback, sheet hanya untuk dibaca.
///
/// [repository] diisi bila [item] berasal dari API: sheet lalu memuat detail
/// line (stok saat ini) dan request induknya (line lain dalam request yang
/// sama). Kosongkan untuk data demo.
Future<void> showItemRequestDetailSheet(
  BuildContext context,
  ItemRequestEntry item, {
  InventoryItemRequestRepository? repository,
  bool showDepartment = false,
  VoidCallback? onEdit,
  VoidCallback? onCancel,
  VoidCallback? onApprove,
  VoidCallback? onReject,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ItemRequestDetailSheet(
      item: item,
      repository: repository,
      showDepartment: showDepartment,
      onEdit: onEdit,
      onCancel: onCancel,
      onApprove: onApprove,
      onReject: onReject,
    ),
  );
}

class ItemRequestDetailSheet extends StatefulWidget {
  const ItemRequestDetailSheet({
    super.key,
    required this.item,
    this.repository,
    this.showDepartment = false,
    this.onEdit,
    this.onCancel,
    this.onApprove,
    this.onReject,
  });

  final ItemRequestEntry item;

  /// Null = jangan memuat apa pun, tampilkan [item] apa adanya.
  final InventoryItemRequestRepository? repository;

  /// Chip departemen pemilik barang. Hanya untuk yang melihat request semua
  /// departemen (Admin / QC / FAIC); web tidak menampilkannya, dan untuk user
  /// biasa departemennya sudah dipilihnya sendiri di form.
  final bool showDepartment;
  final VoidCallback? onEdit;
  final VoidCallback? onCancel;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  State<ItemRequestDetailSheet> createState() => _ItemRequestDetailSheetState();
}

class _ItemRequestDetailSheetState extends State<ItemRequestDetailSheet> {
  /// Mulai dari baris di daftar; diganti detail line begitu termuat (ada
  /// `current_stock`).
  late ItemRequestEntry _item = widget.item;

  /// Semua line request ini; kosong sampai termuat atau bila gagal.
  List<ItemRequestEntry> _lines = const [];
  bool _loading = false;

  VoidCallback? get onEdit => widget.onEdit;
  VoidCallback? get onCancel => widget.onCancel;
  VoidCallback? get onApprove => widget.onApprove;
  VoidCallback? get onReject => widget.onReject;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null) {
      _loading = true;
      _load();
    }
  }

  /// Dua panggilan berjalan bersamaan. Gagal bukan masalah besar: sheet tetap
  /// menampilkan data dari daftar (stok "-", tanpa daftar line lain).
  Future<void> _load() async {
    final repository = widget.repository!;
    final requestId = widget.item.requestId;

    final lineFuture = _safe(() => repository.fetchLine(widget.item.id));
    final requestFuture = requestId == null
        ? Future<ItemRequestDetail?>.value(null)
        : _safe(() => repository.fetchRequest(requestId));

    final line = await lineFuture;
    final request = await requestFuture;
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (line != null) _item = line;
      if (request != null) _lines = request.lines;
    });
  }

  Future<T?> _safe<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (e) {
      AppLogger.info('Detail Item Request gagal dimuat: $e');
      return null;
    }
  }

  /// Tutup sheet, lalu jalankan [action].
  void _run(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final rejected = item.status.code == ItemRequestStatus.codeRejected;
    final hasDecision = onApprove != null || onReject != null;
    final hasOwnActions = onEdit != null || onCancel != null;

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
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
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text('Request Detail', style: AppTextStyles.sectionTitle),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 20, color: AppColors.textMid),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Bagian yang bisa digulir; tombol aksi di bawah tetap terlihat.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.code,
                            style: AppTextStyles.body.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        ItemRequestStatusPill(status: item.status),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Section(
                      title: 'Request',
                      children: [
                        _Field(
                          label: 'Requestor',
                          child: Row(
                            children: [
                              ItemRequestAvatar(name: item.requesterName, size: 26),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  item.requesterName.isEmpty ? '-' : item.requesterName,
                                  style: AppTextStyles.body
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (item.isMine) ...[
                                const SizedBox(width: 6),
                                const ItemRequestYouBadge(),
                              ],
                            ],
                          ),
                        ),
                        _Field(
                          label: 'Requested on',
                          child: Text(item.requestedAtLabel, style: AppTextStyles.body),
                        ),
                        _Field(
                          label: 'Reason',
                          child: _TextBox(
                            text: item.reasonLabel,
                            muted: !item.hasReason,
                          ),
                        ),
                        if (rejected && item.rejectReason != null)
                          _Field(
                            label: 'Rejection note',
                            child: _TextBox(text: item.rejectReason!, danger: true),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ItemSection(
                      item: item,
                      loading: _loading,
                      showDepartment: widget.showDepartment,
                    ),
                    const SizedBox(height: 12),
                    // Alur persetujuan (hanya dari detail line).
                    if (item.progress.isNotEmpty) ...[
                      _Section(
                        title: 'Approval progress',
                        children: [
                          for (var i = 0; i < item.progress.length; i++)
                            _ProgressStep(
                              step: item.progress[i],
                              last: i == item.progress.length - 1,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    // Request yang sama bisa berisi beberapa barang.
                    if (_lines.length > 1) ...[
                      _Section(
                        title: 'In this request (${_lines.length})',
                        children: [
                          for (final line in _lines)
                            _LineRow(line: line, current: line.id == item.id),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (hasDecision || hasOwnActions) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  if (onReject != null)
                    Expanded(
                      child: ItemRequestActionButton(
                        label: 'Reject',
                        icon: Icons.close_rounded,
                        filled: false,
                        onPressed: () => _run(context, onReject!),
                      ),
                    ),
                  if (onCancel != null)
                    Expanded(
                      child: ItemRequestActionButton(
                        label: 'Cancel request',
                        icon: Icons.close_rounded,
                        filled: false,
                        onPressed: () => _run(context, onCancel!),
                      ),
                    ),
                  if ((onReject != null || onCancel != null) &&
                      (onApprove != null || onEdit != null))
                    const SizedBox(width: 10),
                  if (onApprove != null)
                    Expanded(
                      child: ItemRequestActionButton(
                        label: 'Approve',
                        icon: Icons.check_rounded,
                        filled: true,
                        onPressed: () => _run(context, onApprove!),
                      ),
                    ),
                  if (onEdit != null)
                    Expanded(
                      child: ItemRequestActionButton(
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                        filled: true,
                        onPressed: () => _run(context, onEdit!),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}


/// Kotak bergaris berisi satu kelompok info, dengan judul kecil di atasnya
/// ("REQUEST", "ITEM") seperti dua kartu di modal web.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: AppColors.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Divider(height: 14, color: AppColors.border),
          ...children,
        ],
      ),
    );
  }
}

/// Satu pasang label kecil (huruf besar, abu-abu) di atas nilainya.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

/// Teks panjang dalam kotak lembut (alasan, catatan penolakan).
class _TextBox extends StatelessWidget {
  const _TextBox({required this.text, this.muted = false, this.danger = false});

  final String text;
  final bool muted;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: danger ? AppColors.rejectedBg : AppColors.neutralBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: AppTextStyles.body.copyWith(
          height: 1.4,
          color: danger
              ? AppColors.rejected
              : (muted ? AppColors.textMuted : AppColors.text),
        ),
      ),
    );
  }
}

/// Bagian ITEM: kartu barang (foto / ikon, nama, kode · kategori, chip
/// departemen / ukuran / karyawan baru), tiga angka (diminta, stok total,
/// stok di store), lalu store asal barang.
class _ItemSection extends StatelessWidget {
  const _ItemSection({
    required this.item,
    required this.loading,
    this.showDepartment = false,
  });

  final bool showDepartment;

  final ItemRequestEntry item;

  /// Detail line masih dimuat: stok belum diketahui.
  final bool loading;

  /// Pending dan jumlahnya melebihi [stock]: approve akan ditolak server.
  bool _short(num? stock) =>
      item.status.isPending && stock != null && item.quantity > stock;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (item.itemCode.isNotEmpty) item.itemCode,
      if (item.category != null) item.category!,
    ].join(' · ');
    final size = item.size;
    final department = showDepartment ? item.department : null;

    return _Section(
      title: 'Item',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ItemThumb(item: item),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.itemName,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (department != null ||
            size != null ||
            item.forNewEmployee ||
            item.forDamaged) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (department != null)
                _InfoChip(
                  icon: Icons.apartment_rounded,
                  text: department,
                  color: AppColors.textMid,
                  background: AppColors.neutralBg,
                ),
              if (size != null)
                _InfoChip(
                  icon: Icons.checkroom_rounded,
                  text: 'Size ${size.name}',
                  color: AppColors.pink,
                  background: AppColors.pinkBg,
                ),
              if (item.forNewEmployee)
                _InfoChip(
                  icon: Icons.person_add_alt_1_rounded,
                  text: 'For new employee',
                  color: AppColors.accent,
                  background: AppColors.accentBg,
                ),
              if (item.forDamaged && !item.forNewEmployee)
                _InfoChip(
                  icon: Icons.report_gmailerrorred_rounded,
                  text: 'Damaged',
                  color: AppColors.rejected,
                  background: AppColors.rejectedBg,
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Requested',
                  value: item.amountLabel,
                  highlight: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Total stock',
                  value: item.stockLabel(item.stock),
                  loading: loading && item.stock == null,
                  warning: _short(item.stock),
                ),
              ),
              if (item.location != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    label: 'At store',
                    value: item.stockLabel(item.locationStock),
                    loading: loading && item.locationStock == null,
                    warning: _short(item.locationStock),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        _StoreRow(item: item),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Foto barang; jatuh ke ikon tebakan (ikon baju untuk seragam) bila tidak
/// ada foto atau gagal dimuat.
class _ItemThumb extends StatelessWidget {
  const _ItemThumb({required this.item});

  final ItemRequestEntry item;

  static const _size = 46.0;

  @override
  Widget build(BuildContext context) {
    final fallback = ItemRequestStockIcon(
      itemName: item.itemName,
      size: _size,
      uniform: item.size != null,
    );
    final url = item.imageUrl;
    if (url == null) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        width: _size,
        height: _size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Chip kecil berikon: departemen, ukuran, karyawan baru.
class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextStyles.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak angka: label kecil di atas, nilai tebal di bawah. [warning] =
/// merah (jumlah diminta melebihi stok ini), [highlight] = warna utama.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    this.loading = false,
    this.warning = false,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool loading;
  final bool warning;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final color = warning
        ? AppColors.rejected
        : (highlight ? AppColors.primaryText : AppColors.text);
    final background = warning
        ? AppColors.rejectedBg
        : (highlight ? AppColors.primaryLight : AppColors.neutralBg);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: warning ? AppColors.rejected : AppColors.textMuted,
                  ),
                ),
              ),
              if (warning) ...[
                const SizedBox(width: 3),
                Icon(Icons.warning_amber_rounded, size: 12, color: color),
              ],
            ],
          ),
          const SizedBox(height: 4),
          if (loading)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Text(
              value,
              style: AppTextStyles.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
        ],
      ),
    );
  }
}

/// Store asal barang. Belum ditentukan: untuk line pending, approver yang
/// memilih saat approve; untuk data lama, memang tidak tercatat.
class _StoreRow extends StatelessWidget {
  const _StoreRow({required this.item});

  final ItemRequestEntry item;

  @override
  Widget build(BuildContext context) {
    final location = item.location;
    final String title;
    final String? note;
    if (location != null) {
      title = location.label;
      note = null;
    } else if (item.status.isPending) {
      title = 'Not set yet';
      note = 'The approver chooses the store when approving.';
    } else {
      title = 'Not recorded';
      note = null;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: location != null
                  ? AppColors.primaryLight
                  : AppColors.neutralBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.store_mall_directory_outlined,
              size: 17,
              color: location != null
                  ? AppColors.primaryText
                  : AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TAKEN FROM',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: location != null
                        ? AppColors.text
                        : AppColors.textMuted,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    style: AppTextStyles.caption
                        .copyWith(fontSize: 11, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu barang dalam daftar "In this request": nama, jumlah, dan status.
/// [current] menandai line yang sedang dibuka.
class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.current});

  final ItemRequestEntry line;
  final bool current;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.itemName,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  current
                      ? '${line.quantityLabel} · this item'
                      : line.quantityLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: current
                        ? AppColors.primaryText
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ItemRequestStatusPill(status: line.status),
        ],
      ),
    );
  }
}

/// Satu langkah timeline "Approval progress": bulatan status, garis ke
/// langkah berikutnya, judul, catatan, lalu "oleh · kapan".
class _ProgressStep extends StatelessWidget {
  const _ProgressStep({required this.step, required this.last});

  final ItemRequestProgressStep step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (IconData? icon, Color color, Color background) = switch (step) {
      _ when step.isDone =>
        (Icons.check_rounded, AppColors.present, AppColors.presentBg),
      _ when step.isRejected =>
        (Icons.close_rounded, AppColors.rejected, AppColors.rejectedBg),
      _ when step.isCurrent =>
        (Icons.schedule_rounded, AppColors.accent, AppColors.accentBg),
      _ => (null, AppColors.textMuted, AppColors.neutralBg),
    };
    final upcoming = icon == null;

    final meta = [
      if (step.by != null) step.by!,
      if (step.at != null) _dateLabel(step.at!),
    ].join(' · ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: background,
                    shape: BoxShape.circle,
                    border: upcoming
                        ? Border.all(color: AppColors.border, width: 1.5)
                        : null,
                  ),
                  child: upcoming ? null : Icon(icon, size: 14, color: color),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: step.isDone ? AppColors.present : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: last ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: upcoming ? AppColors.textMuted : AppColors.text,
                    ),
                  ),
                  if (step.note != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      step.note!,
                      style: AppTextStyles.caption.copyWith(
                        height: 1.4,
                        color: step.isRejected ? AppColors.rejected : null,
                      ),
                    ),
                  ],
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "11 Dec 2026 09:30"
  static String _dateLabel(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)} ${months[d.month - 1]} ${d.year} '
        '${two(d.hour)}:${two(d.minute)}';
  }
}
