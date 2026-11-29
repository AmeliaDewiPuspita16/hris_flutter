import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'overtime_format.dart';

/// Cara menyimpan isi form: langsung diajukan, atau disimpan dulu sebagai draft.
enum OvertimeSaveMode { release, draft }

/// Isi form tab Submit, siap dikirim ke `POST .../hris/overtime/request`.
class OvertimeSubmission {
  const OvertimeSubmission({
    required this.date,
    required this.start,
    required this.end,
    required this.durationHours,
    required this.reason,
  });

  final DateTime date;
  final TimeOfDay start;
  final TimeOfDay end;
  final double durationHours;
  final String reason;

  /// Tanpa `status`, server langsung merilis pengajuan. Itu sengaja
  /// dipertahankan untuk [OvertimeSaveMode.release] supaya perilaku lama
  /// tidak berubah; hanya draft yang mengirim `status`.
  Map<String, dynamic> toJson({
    OvertimeSaveMode mode = OvertimeSaveMode.release,
  }) =>
      {
        'date': DateFormat('yyyy-MM-dd').format(date),
        'start_time': formatTimeOfDay(start),
        'end_time': formatTimeOfDay(end),
        'duration_hours': durationHours,
        'reason': reason,
        if (mode == OvertimeSaveMode.draft) 'status': 'draft',
      };
}
