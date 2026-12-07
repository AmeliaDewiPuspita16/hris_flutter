import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../shared/domain/role.dart';
import 'hris_menu_item.dart';

/// Daftar item menu HRIS.
///
/// Semua yang berhubungan dengan "item apa ada di menu, untuk siapa, dan
/// sudah siap atau belum" ada di sini. Menambah fitur baru = menambah satu
/// entri di [items]. Disusun sebagai function (bukan konstanta) karena tiap
/// item butuh callback navigasi dari `BerandaScreen`, pola yang sama dengan
/// `OnlineAppsDemoData`.
///
/// Peta baris requirement (LIST_VIEW_HRIS_DI_HP.xlsx) → item di sini:
///  1. Employee information (view & data change request) → employee_info
///  2. Company Announcement → BUKAN item menu ini — sudah tampil sebagai
///     feed di Beranda (lihat `AnnouncementSection`); ditinggalkan di sana
///     supaya tidak ada dua tempat untuk hal yang sama.
///  3. Pay Slip → payslip (belum siap, data payroll dari vendor belum ada)
///  4. Leave balance (view semua; edit oleh HOD & Admin Dep) → saldo di
///     leave_request (view); edit saldo belum punya layar dan tidak ada di
///     menu (item "Leave Balance (Edit)" digantikan overtime_request)
///  5. Annual Leave request → leave_request
///  6. Leave approval (HOD) → approvals
///  7. Leave permission (edit & view) → leave_request
///  8. Medical check balance (edit oleh HOD & Admin Dep) → belum ada layarnya
///  9. Medical check request → leave_request
/// 10. Off in lieu balance (edit oleh HOD & Admin Dep, Executive ke atas)
///     → belum ada layarnya
/// 11. Off in lieu request (Executive ke atas) → leave_request
/// 12. Off in lieu approval (HOD) → approvals
/// 13. Overtime balance (edit oleh HOD & Admin Dep, Non-Executive) → belum ada layarnya
/// 14. Overtime request (edit & view, Non-Executive) → overtime_request
/// 15. Overtime approval (HOD) → approvals
/// 16. Personal Attendance Log (All + HOD) → attendance_log
/// 17. Department Attendance Log (Admin Dep, superior, HOD) → dept_attendance
/// 18. Personal work schedule/shift → work_schedule (belum siap)
/// 19. Department work schedule/shift (Admin Dep, superior, HOD)
///     → dept_schedule (belum siap)
///
/// Cuti (nomor 4–6 dan 8–12) digabung jadi satu layar [leave_request]
/// (Summary/Submit/Status) karena satu alur yang sama; jenisnya (Annual
/// Leave, Medical Check, Off in Lieu) dibedakan di dalam layar itu lewat
/// `LeaveType`, bukan di menu.
///
/// Leave permission (7) punya menu dan layar sendiri, [leave_permission];
/// di HRIS ia menu terpisah dari Leave Request.
///
/// Overtime (13–14) punya layar sendiri, [overtime_request], dengan pola tab
/// yang sama (Summary/Submit/Status). Sumber datanya beda: Summary dihitung
/// dari pengajuan lembur yang sudah disetujui (`GET .../hris/overtime`),
/// bukan dari data cuti dan bukan dari absensi. Menunya hanya tampil untuk
/// non-executive (`is_exe` = false di respons login).
class HrisMenuConfig {
  HrisMenuConfig._();

  // SEMENTARA: aturan visibilitas berbasis enum Role hanya dipakai sebagai
  // cadangan bila belum ada sesi (`c.user == null`). Selama sesi ada, aturan
  // memakai AuthUser (role dan `is_exe` dari backend). Role di AuthGate masih
  // dipatok, jadi aturan yang hanya memeriksa `c.role` akan salah untuk semua
  // user.
  static bool _isHod(HrisMenuContext c) => c.role == Role.hod;

  /// HOD atau admin. Dengan sesi: dari role backend (`hod`, `admin`). Tanpa
  /// sesi: dari enum Role cadangan.
  static bool _isHodOrAdmin(HrisMenuContext c) {
    final user = c.user;
    if (user != null) return user.isHod || user.hasRole('admin');
    return c.role == Role.hod || c.role == Role.admin;
  }

  /// Overtime Request hanya untuk non-executive (lihat
  /// `AuthUser.canUseOvertime`). Tanpa sesi, item tetap tampil.
  static bool _canUseOvertime(HrisMenuContext c) =>
      c.user?.canUseOvertime ?? true;

  /// Menyembunyikan item sepenuhnya (beda dari `isReady: false` yang tetap
  /// tampil redup berlabel "Soon"). Dipakai untuk fitur yang belum akan
  /// dibuat di mobile.
  static bool _hidden(HrisMenuContext c) => false;

  static void _noop() {}

  static List<HrisMenuItem> items({
    required VoidCallback onAttendance,
    required VoidCallback onLeaveRequest,
    required VoidCallback onOvertimeRequest,
    required VoidCallback onLeavePermission,
    required VoidCallback onEmployeeInfo,
    required VoidCallback onPayslip,
    required VoidCallback onManageTeam,
    required VoidCallback onDepartmentAttendance,
    required VoidCallback onApprovals,
    int approvalCount = 0,
  }) =>
      [
        // ── Attendance ─────────────────────────────────────────────────
        HrisMenuItem(
          id: 'attendance_log',
          label: 'Attendance Log',
          icon: Icons.fingerprint,
          group: HrisMenuGroup.attendance,
          color: AppColors.primaryMidText,
          background: AppColors.primaryLight,
          onTap: onAttendance,
        ),
        HrisMenuItem(
          id: 'work_schedule',
          label: 'Work Schedule',
          icon: Icons.calendar_month_outlined,
          group: HrisMenuGroup.attendance,
          color: AppColors.teal,
          background: AppColors.tealBg,
          onTap: _noop,
          isReady: false,
          // Disembunyikan: jadwal shift pribadi sudah tampil per tanggal di
          // kalender Attendance Log.
          isVisible: _hidden,
        ),
        HrisMenuItem(
          id: 'dept_attendance',
          label: 'Department\nAttendance Log',
          icon: Icons.fact_check_outlined,
          group: HrisMenuGroup.attendance,
          color: AppColors.teal,
          background: AppColors.tealBg,
          onTap: onDepartmentAttendance,
          // Belum terhubung API (masih data contoh).
          isReady: false,
          isVisible: _isHodOrAdmin,
        ),
        HrisMenuItem(
          id: 'dept_schedule',
          label: 'Department\nWork Schedule',
          icon: Icons.calendar_view_week_outlined,
          group: HrisMenuGroup.attendance,
          color: AppColors.orange,
          background: AppColors.orangeBg,
          onTap: _noop,
          isReady: false,
          // Disembunyikan dulu: penyusunan jadwal shift tetap di web.
          // Ganti ke `_isHodOrAdmin` kalau nanti dibuat versi lihat-saja.
          isVisible: _hidden,
        ),
        HrisMenuItem(
          id: 'leave_request',
          label: 'Leave Request',
          icon: Icons.event_available_outlined,
          group: HrisMenuGroup.leave,
          color: AppColors.accent,
          background: AppColors.accentBg,
          onTap: onLeaveRequest,
        ),
        HrisMenuItem(
          id: 'leave_permission',
          label: 'Leave\nPermission',
          icon: Icons.assignment_late_outlined,
          group: HrisMenuGroup.leave,
          color: AppColors.orange,
          background: AppColors.orangeBg,
          onTap: onLeavePermission,
        ),
        HrisMenuItem(
          id: 'approvals',
          label: 'Leave Approvals',
          icon: Icons.task_alt,
          group: HrisMenuGroup.leave,
          color: AppColors.primaryText,
          background: AppColors.primaryLight,
          onTap: onApprovals,
          // List comes from HRIS; approve/reject waits for the vendor's
          // write endpoint (see LeaveApprovalRepository.decide).
          isReady: true,
          // The server's `hod` role, not the hard-coded demo role: the
          // endpoint answers 403 to everyone else.
          isVisible: (c) => c.user?.isHod ?? _isHod(c),
          badgeCount: approvalCount,
        ),
        HrisMenuItem(
          id: 'overtime_request',
          label: 'Overtime\nRequest',
          icon: Icons.more_time_outlined,
          group: HrisMenuGroup.leave,
          color: AppColors.violet,
          background: AppColors.violetBg,
          onTap: onOvertimeRequest,
          isReady: true,
          // Hanya non-executive (`is_exe` = false dari login); executive
          // memakai Off in Lieu. Disembunyikan sepenuhnya, bukan redup,
          // karena ini soal hak akses.
          isVisible: _canUseOvertime,
        ),

        // ── Employee ───────────────────────────────────────────────────
        HrisMenuItem(
          id: 'employee_info',
          label: 'Employee\nInformation',
          icon: Icons.badge_outlined,
          group: HrisMenuGroup.employee,
          color: AppColors.violet,
          background: AppColors.violetBg,
          onTap: onEmployeeInfo,
          isReady: false,
        ),
        HrisMenuItem(
          id: 'payslip',
          label: 'Pay Slip',
          icon: Icons.receipt_long_outlined,
          group: HrisMenuGroup.employee,
          color: AppColors.accent,
          background: AppColors.accentBg,
          onTap: onPayslip,
          isReady: false,
        ),

        // ── Team ───────────────────────────────────────────────────────
        HrisMenuItem(
          id: 'manage_team',
          label: 'Manage Team',
          icon: Icons.groups_outlined,
          group: HrisMenuGroup.team,
          color: AppColors.primaryMidText,
          background: AppColors.primaryLight,
          onTap: onManageTeam,
          // Belum terhubung API (masih data contoh).
          isReady: false,
          // SEMENTARA: tanpa gerbang role dulu. Kembalikan ke
          // `isVisible: _isHodOrAdmin` setelah layarnya terhubung API;
          // `_isHodOrAdmin` sekarang sudah memakai role backend.
        ),
      ];
}
