import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/leave_category.dart';
import '../../domain/leave_permission_entry.dart';
import '../../domain/leave_permission_format.dart';
import '../bloc/requests/leave_permission_requests_bloc.dart';
import '../bloc/requests/leave_permission_requests_event.dart';
import '../bloc/requests/leave_permission_requests_state.dart';

/// Tab "Summary" — rekap Leave Permission per bulan, padanan tab Summary di
/// Overtime Request. Leave Permission tidak punya saldo, jadi isinya rekap
/// pemakaian, bukan sisa jatah.
///
/// Datanya diambil dari [LeavePermissionRequestsBloc] yang sama dengan tab
/// Status, jadi ikut segar setiap kali pengajuan dikirim, diedit, atau dirilis.
///
/// Aturan hitung:
/// - Angka utama (total hari/jam dan rincian kategori) hanya menghitung
///   pengajuan yang sudah disetujui.
/// - "Requests" = disetujui + pending. Draft tidak dihitung.
/// - Pengajuan dimasukkan ke bulan [LeavePermissionEntry.startDate].
/// - Hari dari [LeavePermissionEntry.totalDays] masih perkiraan (lihat
///   [permissionCalendarDays]); ganti dengan angka server begitu tersedia.
class LeavePermissionSummaryTab extends StatefulWidget {
  const LeavePermissionSummaryTab({super.key});

  @override
  State<LeavePermissionSummaryTab> createState() =>
      _LeavePermissionSummaryTabState();
}

class _LeavePermissionSummaryTabState extends State<LeavePermissionSummaryTab> {
  late DateTime _month = _firstOfMonth(DateTime.now());

  static DateTime _firstOfMonth(DateTime d) => DateTime(d.year, d.month);

  bool get _isCurrentMonth => _month == _firstOfMonth(DateTime.now());

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  bool _inMonth(LeavePermissionEntry e) =>
      e.startDate.year == _month.year && e.startDate.month == _month.month;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeavePermissionRequestsBloc,
        LeavePermissionRequestsState>(
      builder: (context, state) => switch (state.status) {
        LeavePermissionRequestsStatus.initial ||
        LeavePermissionRequestsStatus.loading =>
          const Center(child: CircularProgressIndicator()),
        LeavePermissionRequestsStatus.failure => _ErrorState(
            message: state.errorMessage ?? 'Failed to load leave permissions.',
            onRetry: () => context
                .read<LeavePermissionRequestsBloc>()
                .add(const LeavePermissionRequestsLoaded()),
          ),
        LeavePermissionRequestsStatus.success => _buildContent(state.requests),
      },
    );
  }

  Widget _buildContent(List<LeavePermissionEntry> requests) {
    final monthItems = requests.where(_inMonth).toList();
    final approved =
        monthItems.where((e) => e.status == AppStatus.present).toList();
    final pendingCount = monthItems
        .where((e) => !e.canEdit && e.status == AppStatus.pending)
        .length;

    final total = _Amount.sum(approved);

    // Rincian per kategori, urut dari yang terbanyak.
    final byCategory = <LeaveCategory, _Amount>{};
    for (final e in approved) {
      byCategory[e.category] =
          (byCategory[e.category] ?? const _Amount()) + _Amount.of(e);
    }
    final categories = byCategory.entries.toList()
      ..sort((a, b) => b.value.weight.compareTo(a.value.weight));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MonthNavigator(
            month: _month,
            onPrevious: () => _shiftMonth(-1),
            onNext: _isCurrentMonth ? null : () => _shiftMonth(1),
          ),
          const SizedBox(height: 6),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _StatColumn(
                      label: 'TOTAL PERMISSION',
                      value: total.toSpan(),
                    ),
                  ),
                  VerticalDivider(width: 1, color: AppColors.border),
                  Expanded(
                    child: _StatColumn(
                      label: 'REQUESTS',
                      value:
                          TextSpan(text: '${approved.length + pendingCount}'),
                      caption:
                          pendingCount > 0 ? '$pendingCount pending' : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'BY CATEGORY',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                if (categories.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'No approved leave permissions this month.',
                      style:
                          TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  )
                else
                  for (var i = 0; i < categories.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: AppColors.border),
                    _CategoryRow(
                      category: categories[i].key,
                      amount: categories[i].value,
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Based on your approved requests. Pending requests are not counted.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Jumlah hari dan menit. Pengajuan per hari menambah [days]; per jam
/// menambah [minutes]. Keduanya dipisah karena tidak bisa dijumlahkan jadi
/// satu angka yang bermakna.
class _Amount {
  const _Amount({this.days = 0, this.minutes = 0});

  final int days;
  final int minutes;

  factory _Amount.of(LeavePermissionEntry e) {
    if (e.isHour) {
      final from = e.startTime;
      final to = e.endTime;
      if (from == null || to == null) return const _Amount();

      final diff = permissionMinutesOfDay(to) - permissionMinutesOfDay(from);
      return _Amount(minutes: diff > 0 ? diff : 0);
    }
    return _Amount(days: e.totalDays ?? 0);
  }

  factory _Amount.sum(Iterable<LeavePermissionEntry> entries) => entries.fold(
        const _Amount(),
        (acc, e) => acc + _Amount.of(e),
      );

  _Amount operator +(_Amount o) =>
      _Amount(days: days + o.days, minutes: minutes + o.minutes);

  /// Untuk mengurutkan: satu hari dianggap setara 8 jam kerja.
  int get weight => days * 480 + minutes;

  String get _hoursText {
    final h = minutes / 60;
    final text =
        h == h.roundToDouble() ? h.toInt().toString() : h.toStringAsFixed(1);
    return text;
  }

  String get _hoursUnit => minutes == 60 ? 'hr' : 'hrs';

  /// "2 days", "5 hrs", "1 day · 2 hrs", atau "0" bila kosong.
  String get text {
    final parts = <String>[
      if (days > 0) formatPermissionDays(days),
      if (minutes > 0) '$_hoursText $_hoursUnit',
    ];
    return parts.isEmpty ? '0' : parts.join(' · ');
  }

  /// Angka besar dengan satuan kecil, untuk kartu statistik.
  TextSpan toSpan() {
    final unitStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.textMuted,
    );

    if (days == 0 && minutes == 0) return const TextSpan(text: '0');

    return TextSpan(children: [
      if (days > 0) ...[
        TextSpan(text: '$days'),
        TextSpan(text: days == 1 ? ' day' : ' days', style: unitStyle),
      ],
      if (days > 0 && minutes > 0) const TextSpan(text: ' '),
      if (minutes > 0) ...[
        TextSpan(text: _hoursText),
        TextSpan(text: ' $_hoursUnit', style: unitStyle),
      ],
    ]);
  }
}

class _MonthNavigator extends StatelessWidget {
  const _MonthNavigator({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;

  /// Null saat sudah di bulan berjalan: tidak ada bulan depan untuk dilihat.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left),
          color: AppColors.text,
        ),
        Text(
          DateFormat('MMMM yyyy', 'en_US').format(month),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
          color: AppColors.text,
          disabledColor: AppColors.border,
        ),
      ],
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value, this.caption});

  final String label;
  final TextSpan value;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textMid,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 8),
        Text.rich(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryText,
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(
            caption!,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.amount});

  final LeaveCategory category;
  final _Amount amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              category.code,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              category.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount.text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
      child: Column(
        children: [
          Icon(Icons.cloud_off_outlined, size: 32, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryText,
              side: BorderSide(color: AppColors.primaryText),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
