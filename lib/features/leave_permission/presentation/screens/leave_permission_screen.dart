import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/header_title_row.dart';
import '../../data/leave_permission_repository.dart';
import '../../domain/leave_permission_entry.dart';
import '../../domain/leave_permission_submission.dart';
import '../bloc/requests/leave_permission_requests_bloc.dart';
import '../bloc/requests/leave_permission_requests_event.dart';
import '../widgets/leave_permission_status_tab.dart';
import '../widgets/leave_permission_summary_tab.dart';
import '../widgets/leave_permission_submit_tab.dart';
import 'leave_permission_edit_screen.dart';

enum _PermissionTab { summary, submit, status }

/// Leave Permission — menu terpisah dari Leave Request, dengan pola layar yang
/// sama dengan Overtime Request: header hijau dengan tab Summary / Submit /
/// Status.
///
/// - Summary: rekap pemakaian per bulan (Leave Permission tidak punya saldo
///   seperti cuti, jadi isinya rekap, bukan sisa jatah).
/// - Submit: form pengajuan.
/// - Status: riwayat pengajuan; draft bisa diedit dan diajukan.
///
/// Tab Summary dan Status memakai [LeavePermissionRequestsBloc], tab Submit
/// langsung ke repository.
class LeavePermissionScreen extends StatefulWidget {
  const LeavePermissionScreen({
    super.key,
    this.showBack = true,
    this.repository,
  });

  final bool showBack;

  /// Diisi test; di aplikasi diambil dari [RepositoryProvider].
  final LeavePermissionRepository? repository;

  @override
  State<LeavePermissionScreen> createState() => _LeavePermissionScreenState();
}

class _LeavePermissionScreenState extends State<LeavePermissionScreen> {
  _PermissionTab _tab = _PermissionTab.summary;

  late final LeavePermissionRepository _repository =
      widget.repository ?? context.read<LeavePermissionRepository>();

  late final LeavePermissionRequestsBloc _requestsBloc =
      LeavePermissionRequestsBloc(repository: _repository);

  @override
  void initState() {
    super.initState();
    _requestsBloc.add(const LeavePermissionRequestsLoaded());
  }

  @override
  void dispose() {
    _requestsBloc.close();
    super.dispose();
  }

  /// Kegagalan sengaja dibiarkan naik ke [LeavePermissionSubmitTab] supaya
  /// pesannya tampil di form dan isian user tidak hilang.
  Future<void> _handleSubmit(
    LeavePermissionSubmission submission,
    LeavePermissionSaveMode mode,
  ) async {
    await _repository.submitRequest(submission, mode: mode);

    if (!mounted) return;

    _requestsBloc.add(const LeavePermissionRequestsLoaded());
    setState(() => _tab = _PermissionTab.status);

    _showSnackBar(
      mode == LeavePermissionSaveMode.draft
          ? 'Leave permission saved as draft'
          : 'Leave permission submitted',
    );
  }

  /// Membuka form edit untuk draft.
  void _openEdit(LeavePermissionEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LeavePermissionEditScreen(
          entry: entry,
          onSubmit: (submission, mode) => _handleEdit(entry, submission, mode),
        ),
      ),
    );
  }

  /// Menyimpan perubahan draft; bila [mode] adalah release, draft lalu
  /// dirilis. Kegagalan naik ke form edit supaya pesannya tampil di sana.
  Future<void> _handleEdit(
    LeavePermissionEntry original,
    LeavePermissionSubmission edited,
    LeavePermissionSaveMode mode,
  ) async {
    var changed = false;

    try {
      await _repository.updateRequest(original.id, edited);
      changed = true;

      if (mode == LeavePermissionSaveMode.release) {
        await _repository.releaseRequest(original.id);
      }
    } finally {
      // Perubahan bisa sudah tersimpan walau rilis gagal, jadi daftar dimuat
      // ulang agar tidak menampilkan data lama.
      if (changed && mounted) {
        _requestsBloc.add(const LeavePermissionRequestsLoaded());
      }
    }

    if (!mounted) return;

    _showSnackBar(
      mode == LeavePermissionSaveMode.release
          ? 'Leave permission submitted'
          : 'Draft updated',
    );
  }

  /// Merilis draft dari kartu di tab Status. Kegagalan naik ke kartu.
  Future<void> _handleRelease(LeavePermissionEntry entry) async {
    await _repository.releaseRequest(entry.id);

    if (!mounted) return;

    _requestsBloc.add(const LeavePermissionRequestsLoaded());

    _showSnackBar('Leave permission submitted');
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _requestsBloc,
      child: _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: ColoredBox(
          color: AppColors.primary,
          child: SafeArea(
            bottom: false,
            child: ColoredBox(
              color: AppColors.bg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  Expanded(
                    child: switch (_tab) {
                      _PermissionTab.summary =>
                        const LeavePermissionSummaryTab(),
                      _PermissionTab.submit =>
                        LeavePermissionSubmitTab(onSubmit: _handleSubmit),
                      _PermissionTab.status => LeavePermissionStatusTab(
                          onEdit: _openEdit,
                          onRelease: _handleRelease,
                        ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    Widget tabButton(_PermissionTab tab, String label, IconData icon) {
      final active = _tab == tab;

      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _tab = tab),
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: active ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active
                      ? AppColors.primaryText
                      : Colors.white.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? AppColors.primaryText
                        : Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HeaderTitleRow(title: 'Leave Permission', showBack: widget.showBack),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                tabButton(
                    _PermissionTab.summary, 'Summary', Icons.pie_chart_outline),
                tabButton(_PermissionTab.submit, 'Submit', Icons.edit_outlined),
                tabButton(_PermissionTab.status, 'Status',
                    Icons.calendar_month_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
