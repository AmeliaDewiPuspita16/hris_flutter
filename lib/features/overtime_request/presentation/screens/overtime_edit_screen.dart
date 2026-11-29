import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/overtime_request_entry.dart';
import '../../domain/overtime_submission.dart';
import '../widgets/overtime_submit_tab.dart';

/// Layar edit draft lembur: form yang sama dengan tab Submit, terisi dari
/// [entry]. Layar ditutup sendiri setelah [onSubmit] berhasil; bila gagal,
/// pesannya tampil di form dan isian tetap ada.
class OvertimeEditScreen extends StatelessWidget {
  const OvertimeEditScreen({
    super.key,
    required this.entry,
    required this.onSubmit,
  });

  final OvertimeRequestEntry entry;
  final Future<void> Function(
    OvertimeSubmission submission,
    OvertimeSaveMode mode,
  ) onSubmit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Edit Draft'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: OvertimeSubmitTab(
        editing: entry,
        onSubmit: (submission, mode) async {
          await onSubmit(submission, mode);
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }
}
