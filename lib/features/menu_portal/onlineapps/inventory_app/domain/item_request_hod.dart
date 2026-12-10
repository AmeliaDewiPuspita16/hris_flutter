import '../../../../../core/utils/json_value.dart';

/// Persetujuan HOD atas satu line seragam HR & GA (`hod_approval`). Null pada
/// line yang tidak butuh HOD.
///
/// ```json
/// "hod_approval": {"status": "pending", "department": "EVD",
///   "decided_by": null, "decided_at": null}
/// ```
///
/// Line Damaged menunggu HOD departemen requester; line New Employee menunggu
/// HOD HR & GA. Setelah disetujui HOD, line masuk antrean Inventory Admin.
class ItemRequestHodApproval {
  const ItemRequestHodApproval({
    required this.status,
    this.department,
    this.decidedBy,
    this.decidedAt,
  });

  static const statusPending = 'pending';
  static const statusApproved = 'approved';
  static const statusRejected = 'rejected';

  /// `pending` | `approved` | `rejected`.
  final String status;

  /// Departemen HOD yang memutuskan.
  final String? department;
  final String? decidedBy;
  final DateTime? decidedAt;

  bool get isPending => status == statusPending;
  bool get isApproved => status == statusApproved;
  bool get isRejected => status == statusRejected;

  static ItemRequestHodApproval? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;

    return ItemRequestHodApproval(
      status: (textOrNull(raw['status']) ?? '').toLowerCase(),
      department: _name(raw['department']),
      decidedBy: _name(raw['decided_by']),
      decidedAt: DateTime.tryParse('${raw['decided_at'] ?? ''}')?.toLocal(),
    );
  }
}

/// Satu langkah alur persetujuan di detail line (`progress[]`): Submitted,
/// HOD Approval (seragam HR & GA), Inventory Verification.
///
/// ```json
/// {"title": "HOD Approval", "state": "current", "note": "Waiting for ...",
///  "by": null, "at": null}
/// ```
class ItemRequestProgressStep {
  const ItemRequestProgressStep({
    required this.title,
    required this.state,
    this.note,
    this.by,
    this.at,
  });

  static const stateDone = 'done';
  static const stateCurrent = 'current';
  static const stateRejected = 'rejected';
  static const stateUpcoming = 'upcoming';

  final String title;

  /// `done` | `current` | `rejected` | `upcoming`. Nilai lain diperlakukan
  /// seperti `upcoming`.
  final String state;
  final String? note;
  final String? by;
  final DateTime? at;

  bool get isDone => state == stateDone;
  bool get isCurrent => state == stateCurrent;
  bool get isRejected => state == stateRejected;

  static ItemRequestProgressStep? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;

    final title = textOrNull(raw['title']);
    if (title == null) return null;

    return ItemRequestProgressStep(
      title: title,
      state: (textOrNull(raw['state']) ?? stateUpcoming).toLowerCase(),
      note: textOrNull(raw['note']),
      by: _name(raw['by']),
      at: DateTime.tryParse('${raw['at'] ?? ''}')?.toLocal(),
    );
  }

  static List<ItemRequestProgressStep> listFrom(Object? raw) => raw is List
      ? raw
          .map(ItemRequestProgressStep.tryParse)
          .whereType<ItemRequestProgressStep>()
          .toList()
      : const [];
}

/// Angka badge dari `GET /item-request/pending-count`.
class ItemRequestPendingCount {
  const ItemRequestPendingCount({this.count = 0, this.hodCount = 0});

  /// Antrean verifikasi (Inventory Admin / Admin / QC / FAIC), atau line
  /// pending milik sendiri untuk akun lain.
  final int count;

  /// Line yang menunggu user ini sebagai HOD (0 untuk non-HOD).
  final int hodCount;

  factory ItemRequestPendingCount.fromJson(Map<String, dynamic> json) {
    int read(String key) {
      final value = json[key];
      return value is num ? value.toInt() : int.tryParse('$value') ?? 0;
    }

    return ItemRequestPendingCount(
      count: read('count'),
      hodCount: read('hod_count'),
    );
  }
}

/// Nama dari teks biasa atau objek `{id, name}` (bentuk `decided_by`, `by`,
/// `department` belum teramati).
String? _name(Object? raw) => raw is Map<String, dynamic>
    ? textOrNull(raw['name'])
    : textOrNull(raw);
