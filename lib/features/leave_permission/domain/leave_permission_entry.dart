import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_badge.dart';
import 'leave_category.dart';
import 'leave_permission_format.dart';

/// Satu PENGAJUAN Leave Permission milik user (baris di tab Status).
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
  });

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
}
