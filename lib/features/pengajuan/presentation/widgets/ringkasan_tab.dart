import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/feature_flags.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_shimmer.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/leave_balance.dart';
import '../../domain/leave_history_entry.dart';
import '../../domain/leave_type.dart';
import '../bloc/balance/leave_balance_bloc.dart';
import '../bloc/balance/leave_balance_state.dart';
import '../bloc/history/leave_history_bloc.dart';
import '../bloc/history/leave_history_state.dart';
import 'leave_detail_sheet.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Tab "Ringkasan" — saldo tiap jenis cuti/lembur, lalu snapshot
/// pengajuan per bulan (default bulan berjalan, bisa digeser ke bulan lain).
///
/// Sengaja dibedakan dari tab Status: tab ini nampilkan riwayat satu bulan
/// tanpa filter jenis/status (buat overview cepat, tap baris = lihat
/// detail), sedangkan tab Status jadi arsip lengkap dengan filter.
/// Sumber datanya [LeaveBalanceBloc] & [LeaveHistoryBloc], keduanya sudah
/// disediakan `PengajuanScreen` di atas tab ini.
class RingkasanTab extends StatefulWidget {
  const RingkasanTab({super.key, this.onSeeAll});

  /// Dipanggil saat "See All" ditekan — `PengajuanScreen` mengisi ini untuk
  /// pindah ke tab Status.
  final VoidCallback? onSeeAll;

  @override
  State<RingkasanTab> createState() => _RingkasanTabState();
}

class _RingkasanTabState extends State<RingkasanTab> {
  late DateTime _selectedMonth =
      DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  void _shiftMonth(int delta) {
    setState(() => _selectedMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _BalanceSummaryCard(),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MonthArrow(
                      icon: Icons.chevron_left, onTap: () => _shiftMonth(-1)),
                  SizedBox(
                    width: 118,
                    child: Text(
                      '${_monthNames[_selectedMonth.month - 1]} ${_selectedMonth.year}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text),
                    ),
                  ),
                  _MonthArrow(
                    icon: Icons.chevron_right,
                    onTap: _isCurrentMonth ? null : () => _shiftMonth(1),
                  ),
                ],
              ),
              if (widget.onSeeAll != null)
                InkWell(
                  onTap: widget.onSeeAll,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See All',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText),
                      ),
                      SizedBox(width: 2),
                      Icon(Icons.arrow_forward,
                          size: 14, color: AppColors.primaryText),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _RecentSummaryList(month: _selectedMonth),
        ],
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon,
            size: 20, color: enabled ? AppColors.text : AppColors.border),
      ),
    );
  }
}

class _BalanceSummaryCard extends StatelessWidget {
  const _BalanceSummaryCard();

  /// Padding vertikal sel (6 atas + 6 bawah) — tidak ikut di-scale font.
  static const double _cellVerticalPadding = 12;

  /// Perkiraan tinggi isi sel (label + angka + "of N") pada font scale 1.0,
  /// sudah ditambah ruang aman. Ini yang di-scale mengikuti pengaturan font
  /// sistem supaya tidak overflow.
  static const double _cellContentHeight = 74;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeaveBalanceBloc, LeaveBalanceState>(
      builder: (context, state) {
        if (state.status == LeaveBalanceStatus.loading &&
            state.balances.isEmpty) {
          return const _BalanceSkeleton();
        }

        if (state.status == LeaveBalanceStatus.failure &&
            state.balances.isEmpty) {
          return Center(
            child: Text(
              state.errorMessage ?? 'Failed to load balance.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          );
        }

        // Tinggi sel dibuat tetap (bukan rasio lebar) supaya tidak overflow
        // di layar sempit/pendek. Isi sel ikut membesar kalau font sistem
        // diperbesar, jadi tingginya di-scale dengan faktor yang sama
        // (dibatasi agar tidak terlalu raksasa).
        final textScale =
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
        final cellHeight =
            _cellVerticalPadding + _cellContentHeight * textScale;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.spa_outlined,
                      color: AppColors.primaryText, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Leave Balance',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text),
                  ),
                  const Spacer(),
                  // Data saldo masih dummy: redup + "Soon" sampai API saldo ada
                  // (pola sama dengan Recent Activity di Beranda). Aktifkan
                  // lewat FeatureFlags.leaveBalance.
                  if (!FeatureFlags.leaveBalance)
                    Text('Soon', style: AppTextStyles.caption)
                  else
                    Text(
                      'As of ${DateFormatter.shortDateID(DateTime.now())}',
                      style:
                          TextStyle(fontSize: 10, color: AppColors.textMuted),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              IgnorePointer(
                ignoring: !FeatureFlags.leaveBalance,
                child: Opacity(
                  opacity: FeatureFlags.leaveBalance ? 1 : 0.45,
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: state.balances.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      mainAxisExtent: cellHeight,
                    ),
                    itemBuilder: (context, index) =>
                        _BalanceCell(balance: state.balances[index]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BalanceCell extends StatelessWidget {
  const _BalanceCell({required this.balance});

  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    // Warna & ikon disamakan dengan tab Status (palet per jenis di
    // LeaveTypeX). Jenis di luar enum (mis. Sick Leave) pakai abu-abu biru.
    final type = LeaveTypeX.fromLabel(balance.label);
    final color = type?.color ??
        (AppColors.isDark ? const Color(0xFF90A4AE) : const Color(0xFF607D8B));
    final tint = type?.background ??
        (AppColors.isDark ? const Color(0xFF222B30) : const Color(0xFFECEFF1));
    final icon = type?.icon ?? Icons.medical_services_outlined;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        // Mode terang: kiri sedikit lebih pekat, memudar ke tint asli di kanan.
        // Mode gelap: warna solid + garis tipis. Gradien antara dua warna gelap
        // yang nyaris sama hanya menghasilkan pita vertikal (banding) yang
        // tampak seperti kabut.
        gradient: AppColors.isDark
            ? null
            : LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color.alphaBlend(color.withValues(alpha: 0.10), tint),
                  tint,
                ],
              ),
        color: AppColors.isDark ? Color.alphaBlend(tint, AppColors.card) : null,
        border: AppColors.isDark
            ? Border.all(color: color.withValues(alpha: 0.22))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  balance.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted),
                ),
                const SizedBox(height: 2),
                // Angka besar, satuan kecil di sampingnya — hierarki jelas
                // dan baris tidak terasa padat.
                Text.rich(
                  TextSpan(
                    text: '${balance.remaining}',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text),
                    children: [
                      TextSpan(
                        text: ' ${balance.unit}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  balance.total != null ? 'of ${balance.total}' : 'Accumulated',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Icon(icon, size: 30, color: color.withValues(alpha: 0.55)),
        ],
      ),
    );
  }
}

class _RecentSummaryList extends StatelessWidget {
  const _RecentSummaryList({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeaveHistoryBloc, LeaveHistoryState>(
      builder: (context, state) {
        if (state.status == LeaveHistoryStatus.loading && state.items.isEmpty) {
          return const _RecentSummarySkeleton();
        }

        if (state.status == LeaveHistoryStatus.failure && state.items.isEmpty) {
          return Center(
            child: Text(
              state.errorMessage ?? 'Failed to load history.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          );
        }

        final itemsInMonth = state.items
            .where((item) =>
                item.requestDate.year == month.year &&
                item.requestDate.month == month.month)
            .toList();

        if (itemsInMonth.isEmpty) {
          return AppCard(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                Icon(Icons.event_busy_outlined,
                    size: 28, color: AppColors.textMuted),
                SizedBox(height: 8),
                Text(
                  'No leave activity this month',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted),
                ),
              ],
            ),
          );
        }

        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < itemsInMonth.length; i++) ...[
                if (i > 0) Divider(height: 1, color: AppColors.border),
                _RecentSummaryRow(entry: itemsInMonth[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RecentSummaryRow extends StatelessWidget {
  const _RecentSummaryRow({required this.entry});

  final LeaveHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showLeaveDetailSheet(context, entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.date,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.type,
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(status: entry.status, label: entry.statusLabel),
          ],
        ),
      ),
    );
  }
}

/// Skeleton kartu Leave Balance: judul + 2x2 kotak saldo, tinggi sel
/// disamakan dengan sel aslinya supaya layout tidak melompat.
class _BalanceSkeleton extends StatelessWidget {
  const _BalanceSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: const AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ShimmerLine(width: 100, height: 13),
                Spacer(),
                ShimmerLine(width: 80, height: 10),
              ],
            ),
            SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: ShimmerBox(height: 86, borderRadius: 10)),
                SizedBox(width: 6),
                Expanded(child: ShimmerBox(height: 86, borderRadius: 10)),
              ],
            ),
            SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: ShimmerBox(height: 86, borderRadius: 10)),
                SizedBox(width: 6),
                Expanded(child: ShimmerBox(height: 86, borderRadius: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton daftar aktivitas cuti bulan ini: kartu berisi 3 baris
/// (tanggal + tipe di kiri, badge status di kanan) dipisah garis tipis.
class _RecentSummarySkeleton extends StatelessWidget {
  const _RecentSummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return ShimmerCard(
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.border),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerLine(width: 110, height: 13),
                        SizedBox(height: 6),
                        ShimmerLine(width: 70, height: 10),
                      ],
                    ),
                  ),
                  SizedBox(width: 8),
                  ShimmerBox(width: 60, height: 20, borderRadius: 20),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
