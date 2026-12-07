import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_badge.dart';
import '../domain/leave_category.dart';
import '../domain/leave_permission_entry.dart';
import '../domain/leave_permission_submission.dart';

/// Sumber data Leave Permission.
///
/// SEMENTARA: data contoh yang disimpan di memori, hilang saat aplikasi
/// ditutup. Endpoint HRIS belum dikonfirmasi backend. Begitu siap, ganti isi
/// tiap method dengan panggilan `ApiClient` (pola yang sama dengan
/// `OvertimeRepository`) dan daftarkan dengan `apiClient` di `main.dart`;
/// layar dan bloc tidak perlu berubah.
class LeavePermissionRepository {
  LeavePermissionRepository() : _entries = _seed();

  static const _simulatedLatency = Duration(milliseconds: 500);

  final List<LeavePermissionEntry> _entries;
  int _nextId = 5;

  /// Riwayat pengajuan, tanggal terbaru dulu.
  Future<List<LeavePermissionEntry>> fetchRequests() async {
    await Future.delayed(_simulatedLatency);

    return [..._entries]..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  /// Mengajukan Leave Permission baru, atau menyimpannya sebagai draft bila
  /// [mode] adalah [LeavePermissionSaveMode.draft].
  Future<LeavePermissionEntry> submitRequest(
    LeavePermissionSubmission request, {
    LeavePermissionSaveMode mode = LeavePermissionSaveMode.release,
  }) async {
    await Future.delayed(_simulatedLatency);

    final id = 'LP-${(_nextId++).toString().padLeft(4, '0')}';
    final entry = _build(
      id,
      request,
      released: mode == LeavePermissionSaveMode.release,
    );
    _entries.add(entry);

    return entry;
  }

  /// Mengubah isi draft. Tetap berstatus draft; untuk mengajukannya panggil
  /// [releaseRequest].
  Future<void> updateRequest(
    String id,
    LeavePermissionSubmission request,
  ) async {
    await Future.delayed(_simulatedLatency);

    final index = _indexOf(id);
    _entries[index] = _build(id, request, released: false);
  }

  /// Mengajukan draft: statusnya jadi Pending dan tidak bisa diedit lagi.
  Future<void> releaseRequest(String id) async {
    await Future.delayed(_simulatedLatency);

    final index = _indexOf(id);
    final entry = _entries[index];
    final state = _stateFor(released: true);

    _entries[index] = LeavePermissionEntry(
      id: entry.id,
      category: entry.category,
      isHour: entry.isHour,
      startDate: entry.startDate,
      endDate: entry.endDate,
      startTime: entry.startTime,
      endTime: entry.endTime,
      description: entry.description,
      status: state.status,
      statusLabel: state.label,
      canEdit: state.canEdit,
    );
  }

  int _indexOf(String id) {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index == -1) throw StateError('Leave permission $id not found');

    return index;
  }

  static ({AppStatus status, String label, bool canEdit}) _stateFor({
    required bool released,
  }) =>
      released
          ? (status: AppStatus.pending, label: 'Pending', canEdit: false)
          : (status: AppStatus.neutral, label: 'Draft', canEdit: true);

  static LeavePermissionEntry _build(
    String id,
    LeavePermissionSubmission request, {
    required bool released,
  }) {
    final state = _stateFor(released: released);

    return LeavePermissionEntry(
      id: id,
      category: request.category,
      isHour: request.isHour,
      startDate: request.startDate,
      endDate: request.endDate,
      startTime: request.startTime,
      endTime: request.endTime,
      description: request.description,
      status: state.status,
      statusLabel: state.label,
      canEdit: state.canEdit,
    );
  }

  /// Contoh awal supaya tab Status tidak kosong: satu draft, satu menunggu,
  /// dua disetujui. Tanggalnya relatif terhadap hari ini.
  static List<LeavePermissionEntry> _seed() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(int offset) => today.add(Duration(days: offset));

    return [
      LeavePermissionEntry(
        id: 'LP-0004',
        category: LeaveCategory.mcSakit,
        isHour: false,
        startDate: day(2),
        endDate: day(3),
        description: 'Doctor appointment and rest.',
        status: AppStatus.neutral,
        statusLabel: 'Draft',
        canEdit: true,
      ),
      LeavePermissionEntry(
        id: 'LP-0003',
        category: LeaveCategory.dinasLuar,
        isHour: true,
        startDate: day(-1),
        endDate: day(-1),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        endTime: const TimeOfDay(hour: 12, minute: 0),
        description: 'Meeting with the contractor at the main office.',
        status: AppStatus.pending,
        statusLabel: 'Pending',
        canEdit: false,
      ),
      LeavePermissionEntry(
        id: 'LP-0002',
        category: LeaveCategory.dukaCita,
        isHour: false,
        startDate: day(-12),
        endDate: day(-10),
        description: '',
        status: AppStatus.present,
        statusLabel: 'Approved',
        canEdit: false,
      ),
      LeavePermissionEntry(
        id: 'LP-0001',
        category: LeaveCategory.khitanBaptisAnak,
        isHour: false,
        startDate: day(-30),
        endDate: day(-30),
        description: 'Family ceremony.',
        status: AppStatus.present,
        statusLabel: 'Approved',
        canEdit: false,
      ),
    ];
  }
}
