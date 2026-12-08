import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json_value.dart';
import '../../../core/widgets/status_badge.dart';
import 'leave_category.dart';
import 'leave_permission_format.dart';

/// Satu PENGAJUAN Leave Permission (baris di tab Status).
///
/// Ada dua bentuk, mengikuti form web:
/// - Per hari ([isHour] false): rentang [startDate]–[endDate].
/// - Per jam ([isHour] true): satu tanggal (Leave Date), disimpan di
///   [startDate] dan [endDate] yang sama, plus [startTime]–[endTime].
class LeavePermissionEntry {
  const LeavePermissionEntry({
    required this.id,
    required this.category,
    required this.isHour,
    required this.startDate,
    required this.endDate,
    this.startTime,
    this.endTime,
    required this.description,
    required this.status,
    required this.statusLabel,
    required this.canEdit,
    this.nik = '',
    this.employeeName = '',
    this.isMine = true,
  });

  /// Memetakan satu item `data` dari `GET .../hris/leave/permissions`.
  /// Null bila barisnya tidak bisa dipakai (tanpa `id`, atau kategori yang
  /// bukan Leave Permission, mis. `OIL`), supaya satu baris buruk tidak
  /// menggagalkan seluruh daftar.
  ///
  /// CATATAN: respons yang teramati baru memuat `id`, `nik`, `employee_name`,
  /// `is_mine`, `category`, dan `created_at`/`updated_at`. Field berikut belum
  /// dikirim server dan dibaca dengan nama yang sama seperti endpoint
  /// `leave/request` / `overtime/request`: `start_date`, `end_date`,
  /// `is_hour`, `start_time`, `end_time`, `description`, `status_code`,
  /// `status_label`, `can_edit`. Selama belum ada, tanggal memakai
  /// `created_at` sebagai pengganti SEMENTARA dan statusnya netral.
  static LeavePermissionEntry? fromApi(Map<String, dynamic> json) {
    final id = textOrNull(json['id']);
    final category = LeaveCategoryX.fromLabel(json['category']);
    if (id == null || category == null) return null;

    final created = _dateOnly(dateOrNull(json['created_at']));
    final start = _dateOnly(dateOrNull(json['start_date'])) ?? created;
    final end = _dateOnly(dateOrNull(json['end_date'])) ?? start;
    if (start == null || end == null) return null;

    return LeavePermissionEntry(
      id: id,
      category: category,
      isHour: json['is_hour'] == true,
      startDate: start,
      endDate: end,
      startTime: _parseTime(json['start_time']),
      endTime: _parseTime(json['end_time']),
      description: textOrNull(json['description']) ?? '',
      status: _statusFor(json['status_code']),
      statusLabel: textOrNull(json['status_label']) ?? 'Unknown',
      canEdit: json['can_edit'] == true,
      nik: textOrNull(json['nik']) ?? '',
      employeeName: textOrNull(json['employee_name']) ?? '',
      isMine: json['is_mine'] == true,
    );
  }

  final String id;
  final LeaveCategory category;
  final bool isHour;
  final DateTime startDate;
  final DateTime endDate;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;

  /// Boleh kosong: di web, Description tidak wajib.
  final String description;
  final AppStatus status;

  /// Teks badge (bahasa Inggris), mis. "Draft", "Pending", "Approved".
  final String statusLabel;

  /// True selama pengajuan masih draft: boleh diedit dan dirilis.
  final bool canEdit;

  /// Pemilik pengajuan. Untuk HOD/admin server membalas satu departemen
  /// (`meta.scope = department`), jadi [isMine] membedakan milik sendiri.
  final String nik;
  final String employeeName;
  final bool isMine;

  /// Jumlah hari untuk pengajuan per hari; null untuk per jam. Lihat
  /// [permissionCalendarDays] (perkiraan, bukan angka server).
  int? get totalDays =>
      isHour ? null : permissionCalendarDays(startDate, endDate);

  String get dateText => isHour
      ? formatPermissionDate(startDate)
      : formatPermissionDateRange(startDate, endDate);

  /// "09:00 – 12:00" untuk pengajuan per jam; null untuk per hari.
  String? get timeRange {
    final from = startTime;
    final to = endTime;
    if (!isHour || from == null || to == null) return null;

    return '${formatPermissionTime(from)} – ${formatPermissionTime(to)}';
  }

  /// Sama dengan overtime: CO = disetujui, OEZ_RELEASE = menunggu, kode lain
  /// tampil netral, bukan ditebak "Rejected".
  static AppStatus _statusFor(Object? code) => switch (code) {
        'CO' => AppStatus.present,
        'OEZ_RELEASE' => AppStatus.pending,
        _ => AppStatus.neutral,
      };

  /// Tanggal tanpa jam, di zona waktu perangkat (stempel `created_at` datang
  /// dengan offset +07:00 dan di-parse sebagai UTC).
  static DateTime? _dateOnly(DateTime? value) {
    if (value == null) return null;

    final local = value.isUtc ? value.toLocal() : value;
    return DateTime(local.year, local.month, local.day);
  }

  static TimeOfDay? _parseTime(Object? value) {
    if (value is! String) return null;

    final parts = value.split(':');
    if (parts.length < 2) return null;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    return hour == null || minute == null
        ? null
        : TimeOfDay(hour: hour, minute: minute);
  }
}
