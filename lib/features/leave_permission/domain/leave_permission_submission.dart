import 'package:material_ui/material_ui.dart';

import 'leave_category.dart';

/// Cara menyimpan isi form: langsung diajukan, atau disimpan dulu sebagai draft.
enum LeavePermissionSaveMode { release, draft }

/// Isi form tab Submit. Bentuknya sama dengan `LeavePermissionEntry`:
/// per jam ([isHour] true) memakai satu tanggal di [startDate] dan [endDate]
/// yang sama, plus [startTime]–[endTime].
///
/// Belum ada `toJson`; tambahkan setelah backend mengonfirmasi endpoint dan
/// bentuk body-nya.
class LeavePermissionSubmission {
  const LeavePermissionSubmission({
    required this.category,
    required this.isHour,
    required this.startDate,
    required this.endDate,
    this.startTime,
    this.endTime,
    required this.description,
  });

  final LeaveCategory category;
  final bool isHour;
  final DateTime startDate;
  final DateTime endDate;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final String description;
}
