import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/header_title_row.dart';
import '../../domain/leave_permission_entry.dart';
import '../../domain/leave_permission_submission.dart';
import '../widgets/leave_permission_submit_tab.dart';

/// Layar edit draft Leave Permission: form yang sama dengan tab Submit,
/// terisi dari [entry]. Layar ditutup sendiri setelah [onSubmit] berhasil;
/// bila gagal, pesannya tampil di form dan isian tetap ada.
///
/// Header meniru layar Leave Permission (hijau, sudut bawah bulat) supaya
/// tampilannya seragam.
class LeavePermissionEditScreen extends StatelessWidget {
  const LeavePermissionEditScreen({
    super.key,
    required this.entry,
    required this.onSubmit,
  });

  final LeavePermissionEntry entry;
  final Future<void> Function(
    LeavePermissionSubmission submission,
    LeavePermissionSaveMode mode,
  ) onSubmit;

  @override
  Widget build(BuildContext context) {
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
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                    ),
                    child: const HeaderTitleRow(
                      title: 'Edit Draft',
                      showBack: true,
                    ),
                  ),
                  Expanded(
                    child: LeavePermissionSubmitTab(
                      editing: entry,
                      onSubmit: (submission, mode) async {
                        await onSubmit(submission, mode);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
