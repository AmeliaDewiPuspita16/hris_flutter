import 'package:material_ui/material_ui.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_styles.dart';
import '../../domain/item_request_entry.dart';
import '../../domain/item_request_status.dart';

/// Potongan kecil yang dipakai bersama oleh kartu request
/// ([ItemRequestRow]) dan kartu verifikasi ([ItemRequestVerificationCard]).

/// Kartu polos: tanpa border dan tanpa warna, hanya bayangan lembut. Status
/// cukup dibedakan lewat badge [ItemRequestStatusPill].
class ItemRequestCard extends StatelessWidget {
  const ItemRequestCard({
    super.key,
    required this.child,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;

  /// Tidak dipakai lagi (kartu tanpa garis berwarna); dipertahankan supaya
  /// pemanggil lama tetap jalan.
  final Color? borderColor;
  final EdgeInsets padding;

  /// Bila diisi, seluruh kartu bisa diketuk (dengan efek ripple).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      // Material + InkWell ditaruh DI DALAM Container supaya efek ripple
      // digambar di atas warna kartu. Kalau di luar, ripple tertutup warna
      // kartu dan tidak terlihat.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Badge status: titik berwarna + teks label dari server.
class ItemRequestStatusPill extends StatelessWidget {
  const ItemRequestStatusPill({super.key, required this.status});

  final ItemRequestStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: status.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: status.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: status.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Jumlah diminta dalam chip abu-abu netral, mis. "6 PCS".
class ItemRequestQuantityChip extends StatelessWidget {
  const ItemRequestQuantityChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        // Netral (bukan hijau) supaya tidak mirip badge status Approved.
        color: AppColors.neutralBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
        ),
      ),
    );
  }
}

/// Lingkaran inisial peminta ("Aditya Yudha" -> "AY").
class ItemRequestAvatar extends StatelessWidget {
  const ItemRequestAvatar({super.key, required this.name, this.size = 20});

  final String name;
  final double size;

  String get _initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.neutralBg,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials,
        style: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
          color: AppColors.textMid,
        ),
      ),
    );
  }
}

/// Jumlah yang diminta, mis. "6 PCS": teks tebal TANPA latar warna, supaya
/// tidak menumpuk dengan badge status di dekatnya.
class ItemRequestQuantityText extends StatelessWidget {
  const ItemRequestQuantityText({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTextStyles.body.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.primaryText,
      ),
    );
  }
}

/// Satu baris info kecil: "REQ00541 · Aditya Yudha Pratama", dengan penanda
/// "You" bila request milik sendiri. Nama panjang dipotong (ellipsis), bukan
/// membungkus ke baris baru.
class ItemRequestMetaLine extends StatelessWidget {
  const ItemRequestMetaLine({
    super.key,
    required this.code,
    required this.requester,
    this.isMine = false,
  });

  final String code;
  final String requester;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            '$code · $requester',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
          ),
        ),
        if (isMine) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.primaryMid),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'You',
              style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryMidText,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Penanda "You" untuk request milik sendiri.
class ItemRequestYouBadge extends StatelessWidget {
  const ItemRequestYouBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.primaryMid),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'You',
        style: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryMidText,
        ),
      ),
    );
  }
}

/// Chip kecil alasan seragam HR & GA: "Damaged" (merah) atau "New employee"
/// (emas). Kosong untuk line lain.
class ItemRequestPurposeChip extends StatelessWidget {
  const ItemRequestPurposeChip({super.key, required this.item});

  final ItemRequestEntry item;

  @override
  Widget build(BuildContext context) {
    if (!item.forNewEmployee && !item.forDamaged) {
      return const SizedBox.shrink();
    }

    final (IconData icon, String text, Color color, Color background) =
        item.forNewEmployee
            ? (
                Icons.person_add_alt_1_rounded,
                'New employee',
                AppColors.accent,
                AppColors.accentBg,
              )
            : (
                Icons.report_gmailerrorred_rounded,
                'Damaged',
                AppColors.rejected,
                AppColors.rejectedBg,
              );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
