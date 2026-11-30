import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/header_title_row.dart';
import '../../../shared/domain/role.dart';
import '../../domain/leave_history_entry.dart';
import '../widgets/ajukan_tab.dart';

/// Layar edit draft: form yang sama dengan tab Ajukan, terisi data draft.
///
/// Dibuka lewat push dari tab Status; pemanggil wajib membungkusnya dengan
/// `RepositoryProvider<PengajuanRepository>` dan `BlocProvider<LeaveHistoryBloc>`
/// (lihat `_StatusTabState._editDraft`) karena route baru tidak mewarisinya.
///
/// Header meniru layar Leave Request (hijau, sudut bawah bulat) supaya
/// tampilannya seragam.
class EditDraftScreen extends StatelessWidget {
  const EditDraftScreen({super.key, required this.role, required this.entry});

  final Role role;
  final LeaveHistoryEntry entry;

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
                    child: AjukanTab(
                      role: role,
                      initialDraft: entry.draft,
                      editingEntry: entry,
                      // Setelah tersimpan/terkirim, kembali ke tab Status.
                      onSubmitted: () => Navigator.of(context).pop(),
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
