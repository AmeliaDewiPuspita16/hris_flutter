import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_logger.dart';
import '../../leave_approval/presentation/screens/leave_approval_screen.dart';
import '../../menu_portal/data_app/indent_vehicle/presentation/screens/indent_vehicle_screen.dart';
import '../../menu_portal/data_app/observation_department/presentation/screens/observation_dept_screen.dart';
import '../../menu_portal/onlineapps/hse_work_request/presentation/screens/hse_work_request_list_screen.dart';
import '../../menu_portal/onlineapps/procurement/presentation/screens/procurement_page.dart';
import '../../menu_portal/onlineapps/work_order/est_request/presentation/screens/est_request_screen.dart';
import '../../menu_portal/onlineapps/work_order/it_request/presentation/screens/it_request_screen.dart';
import '../../overtime_request/presentation/screens/overtime_request_screen.dart';
import '../../pengajuan/presentation/screens/pengajuan_screen.dart';
import '../../shared/domain/role.dart';
import '../domain/notification_link.dart';

/// Layar yang dibuka saat notifikasi server di-tap.
///
/// Yang dibuka adalah halaman modulnya, langsung di tab yang relevan untuk
/// [NotificationLink.audience] — tab yang sama dengan yang dipakai banner
/// "Approvals waiting" di Beranda — dan kartu request yang dimaksud
/// dikedipkan supaya mudah ditemukan di antara banyak request.
class NotificationRoutes {
  const NotificationRoutes._();

  /// Membuka tujuan notifikasi yang di-tap: halaman modulnya, di tab yang
  /// relevan, dengan kartu request yang dimaksud dikedipkan (lihat
  /// `FlashHighlight`). Tanpa tujuan, tidak melakukan apa-apa.
  ///
  /// [role] dipakai layar Leave Request (saldo cuti per role).
  static Future<void> open(
    BuildContext context,
    NotificationLink link, {
    Role role = Role.nonExecutive,
  }) async {
    AppLogger.info(
      'Notifikasi di-tap: module=${link.module} type=${link.type} '
      'audience=${link.audience} id=${link.refId}',
    );

    final screen = screenFor(link, role: role);
    if (screen == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  /// Null kalau modulnya tidak dikenal (mis. pesan uji dari Firebase
  /// console) — cukup ditandai sudah dibaca.
  static Widget? screenFor(
    NotificationLink link, {
    Role role = Role.nonExecutive,
  }) {
    // Dicocokkan dengan awalan: nama modul observation dari backend bisa
    // `observation`, `observation_department`, dst.
    if (NotificationLink.isObservationModule(link.module)) {
      // Tab 0 = To Close (temuan open dept sendiri), 1 = All Observation.
      // Kalau temuannya tidak ada di tab itu, layar pindah ke tab lain.
      return ObservationDeptScreen(
        initialTabIndex: link.isApprover || link.isHandler ? 0 : 1,
        highlightId: link.refId?.toString(),
      );
    }
    return _hrisScreen(link, role) ?? _moduleScreen(link);
  }

  /// Leave / Overtime HRIS. HOD (approver) ke halaman Approvals dengan
  /// filter kategorinya, pemohon ke tab Status pengajuannya sendiri.
  static Widget? _hrisScreen(NotificationLink link, Role role) {
    final isLeave = link.module == NotificationLink.moduleHrisLeave;
    if (!isLeave && link.module != NotificationLink.moduleHrisOvertime) {
      return null;
    }

    if (link.isApprover) {
      return LeaveApprovalScreen(
        initialCategory: isLeave
            ? LeaveApprovalCategory.leave
            : LeaveApprovalCategory.overtime,
      );
    }

    return isLeave
        ? PengajuanScreen(role: role, openStatusTab: true)
        : const OvertimeRequestScreen(openStatusTab: true);
  }

  static Widget? _moduleScreen(NotificationLink link) => switch (link.module) {
        NotificationLink.moduleItRequest => ItRequestScreen(
            initialTab: link.isApprover
                ? ItRequestTab.approve
                : link.isHandler
                    ? ItRequestTab.list
                    : ItRequestTab.form,
            // Kartu request yang dimaksud dikedipkan di tab tujuan.
            highlightId: link.refId,
          ),
        // Tab 1 = Approve HOD, 0 = All Request.
        NotificationLink.moduleEstWorkOrder => EstRequestScreen(
            initialTabIndex: link.isApprover ? 1 : 0,
            highlightId: link.refId,
          ),
        NotificationLink.moduleIndentVehicle => IndentVehicleScreen(
            initialTab: _indentTab(link),
            // Kartu request yang dimaksud notifikasi dikedipkan di daftar.
            highlightId: link.refId?.toString(),
          ),
        NotificationLink.moduleEprocurement => ProcurementPage(
            initialStatusCode: link.isApprover ? link.filter : null,
            highlightId: link.refId,
          ),
        // Tab 1 = Approval (HOD/HSE), 0 = Semua Permit.
        NotificationLink.moduleHsePermit => HseWorkRequestListScreen(
            initialTabIndex: link.isApprover ? 1 : 0,
            highlightId: link.refId,
          ),
        _ => null,
      };

  /// Pending Vehicle Assignment untuk admin driver, Supervisor Approval
  /// untuk HOD, Completed untuk driver yang menerima feedback, List of User
  /// Requests untuk pemohon dan driver. Kalau akun tidak berhak atas tabnya,
  /// layar jatuh ke List of User Requests (atau tab pertama bagi driver).
  static IndentTab _indentTab(NotificationLink link) {
    if (link.isApprover) return IndentTab.supervisorApproval;
    if (link.isHandler && link.type == 'new_task') {
      return IndentTab.pendingAssignment;
    }
    if (link.isHandler && link.type == 'feedback_received') {
      return IndentTab.driverCompleted;
    }
    return IndentTab.requests;
  }
}
