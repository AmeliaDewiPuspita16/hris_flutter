import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/header_title_row.dart';
import '../../data/overtime_repository.dart';
import '../../domain/overtime_request_entry.dart';
import '../../domain/overtime_submission.dart';
import '../bloc/requests/overtime_requests_bloc.dart';
import '../bloc/requests/overtime_requests_event.dart';
import '../bloc/summary/overtime_summary_bloc.dart';
import '../bloc/summary/overtime_summary_event.dart';
import '../widgets/overtime_status_tab.dart';
import '../widgets/overtime_submit_tab.dart';
import '../widgets/overtime_summary_tab.dart';
import 'overtime_edit_screen.dart';

enum _OvertimeTab { summary, submit, status }

/// Overtime Request — pola sama dengan Leave Request (`PengajuanScreen`):
/// header hijau dengan tiga tab Summary / Submit / Status.
///
/// - Summary: lembur yang sudah terjadi (realisasi dari absensi).
/// - Submit : form pengajuan lembur.
/// - Status : riwayat pengajuan lembur.
///
/// Tab Summary memakai [OvertimeSummaryBloc], tab Status memakai
/// [OvertimeRequestsBloc], dan tab Submit langsung ke repository.
class OvertimeRequestScreen extends StatefulWidget {
  const OvertimeRequestScreen({
    super.key,
    this.showBack = true,
    this.repository,
    this.openStatusTab = false,
  });

  final bool showBack;

  /// Langsung buka tab Status, mis. dari notifikasi keputusan HOD.
  final bool openStatusTab;

  /// Diisi test; di aplikasi diambil dari [RepositoryProvider].
  final OvertimeRepository? repository;

  @override
  State<OvertimeRequestScreen> createState() => _OvertimeRequestScreenState();
}

class _OvertimeRequestScreenState extends State<OvertimeRequestScreen> {
  late _OvertimeTab _tab =
      widget.openStatusTab ? _OvertimeTab.status : _OvertimeTab.summary;

  late final OvertimeRepository _repository =
      widget.repository ?? context.read<OvertimeRepository>();

  late final OvertimeRequestsBloc _requestsBloc =
      OvertimeRequestsBloc(repository: _repository);

  @override
  void initState() {
    super.initState();
    _requestsBloc.add(const OvertimeRequestsLoaded());
  }

  @override
  void dispose() {
    _requestsBloc.close();
    super.dispose();
  }

  /// Kegagalan sengaja dibiarkan naik ke [OvertimeSubmitTab] supaya pesannya
  /// tampil di form dan isian user tidak hilang.
  Future<void> _handleSubmit(
    OvertimeSubmission submission,
    OvertimeSaveMode mode,
  ) async {
    await _repository.submitRequest(submission, mode: mode);

    if (!mounted) return;

    _requestsBloc.add(const OvertimeRequestsLoaded());
    setState(() => _tab = _OvertimeTab.status);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mode == OvertimeSaveMode.draft
              ? 'Overtime request saved as draft'
              : 'Overtime request submitted',
        ),
      ),
    );
  }

  /// Membuka form edit untuk draft.
  void _openEdit(OvertimeRequestEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OvertimeEditScreen(
          entry: entry,
          onSubmit: (submission, mode) => _handleEdit(entry, submission, mode),
        ),
      ),
    );
  }

  /// Menyimpan perubahan draft lewat PATCH (hanya field yang berubah); bila
  /// [mode] adalah release, draft lalu dirilis. Kegagalan naik ke form edit
  /// supaya pesannya tampil di sana.
  Future<void> _handleEdit(
    OvertimeRequestEntry original,
    OvertimeSubmission edited,
    OvertimeSaveMode mode,
  ) async {
    final changes = edited.changesFrom(original);
    var changed = false;

    try {
      if (changes.isNotEmpty) {
        await _repository.updateRequest(original.id, changes);
        changed = true;
      }
      if (mode == OvertimeSaveMode.release) {
        await _repository.releaseRequest(original.id);
        changed = true;
      }
    } finally {
      // Perubahan bisa sudah tersimpan walau rilis gagal, jadi daftar dimuat
      // ulang agar tidak menampilkan data lama.
      if (changed && mounted) _requestsBloc.add(const OvertimeRequestsLoaded());
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mode == OvertimeSaveMode.release
              ? 'Overtime request submitted'
              : changes.isEmpty
                  ? 'No changes to save'
                  : 'Draft updated',
        ),
      ),
    );
  }

  /// Merilis draft dari kartu di tab Status. Kegagalan naik ke kartu.
  Future<void> _handleRelease(OvertimeRequestEntry entry) async {
    await _repository.releaseRequest(entry.id);

    if (!mounted) return;

    _requestsBloc.add(const OvertimeRequestsLoaded());

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Overtime request submitted')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => OvertimeSummaryBloc(repository: _repository)
            ..add(const OvertimeSummaryStarted()),
        ),
        BlocProvider.value(value: _requestsBloc),
      ],
      child: _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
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
                      _OvertimeTab.summary => const OvertimeSummaryTab(),
                      _OvertimeTab.submit =>
                        OvertimeSubmitTab(onSubmit: _handleSubmit),
                      _OvertimeTab.status => OvertimeStatusTab(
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
    Widget tabButton(_OvertimeTab tab, String label, IconData icon) {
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
                  color: active ? AppColors.primaryText : Colors.white.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: active ? AppColors.primaryText : Colors.white.withValues(alpha: 0.75),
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
          HeaderTitleRow(title: 'Overtime Request', showBack: widget.showBack),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                tabButton(_OvertimeTab.summary, 'Summary', Icons.pie_chart_outline_rounded),
                tabButton(_OvertimeTab.submit, 'Submit', Icons.edit_outlined),
                tabButton(_OvertimeTab.status, 'Status', Icons.calendar_month_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
