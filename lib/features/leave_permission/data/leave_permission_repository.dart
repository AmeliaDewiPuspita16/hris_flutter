import '../../../core/logging/app_logger.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/status_badge.dart';
import '../domain/leave_permission_entry.dart';
import '../domain/leave_permission_submission.dart';

/// Sumber data Leave Permission dari HRIS. Tidak tahu soal HTTP; itu urusan
/// [ApiClient].
///
/// Yang sudah terhubung: [fetchRequests]
/// (`GET /api/portal/apps/hris/leave/permissions`).
///
/// SEMENTARA: [submitRequest], [updateRequest], dan [releaseRequest] belum
/// punya endpoint, jadi hasilnya disimpan di memori (ID berawalan `LP-`) dan
/// digabung ke atas daftar dari server supaya alur layar tetap bisa diuji.
/// Begitu endpoint-nya siap, ganti isi method itu dengan panggilan
/// `_apiClient` (pola yang sama dengan `OvertimeRepository`); layar dan bloc
/// tidak perlu berubah.
class LeavePermissionRepository {
  LeavePermissionRepository({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

  static const _simulatedLatency = Duration(milliseconds: 500);

  /// Pengajuan buatan lokal (belum ada di server).
  final List<LeavePermissionEntry> _local = [];
  int _nextId = 1;

  /// Riwayat pengajuan milik user yang login, tanggal terbaru dulu.
  ///
  /// Untuk HOD/admin server membalas satu departemen (`meta.scope =
  /// department`), jadi baris milik orang lain (`is_mine` false) dibuang di
  /// sini. Baris yang bentuknya tidak valid dilewati, bukan menggagalkan
  /// seluruh daftar.
  ///
  /// Melempar [ApiException] bila gagal.
  Future<List<LeavePermissionEntry>> fetchRequests() async {
    final rows = await _apiClient.getList(ApiConfig.leavePermissions);

    final remote = <LeavePermissionEntry>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final entry = row is Map<String, dynamic>
          ? LeavePermissionEntry.fromApi(row)
          : null;

      if (entry == null) {
        AppLogger.info(
          'Leave Permission: baris #$i dilewati (bentuk/kategori tidak dikenal)',
        );
        continue;
      }
      if (!entry.isMine) continue;

      remote.add(entry);
    }

    return [..._local, ...remote]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  /// Mengajukan Leave Permission baru, atau menyimpannya sebagai draft bila
  /// [mode] adalah [LeavePermissionSaveMode.draft]. MASIH DUMMY.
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
    _local.add(entry);

    return entry;
  }

  /// Mengubah isi draft. Tetap berstatus draft; untuk mengajukannya panggil
  /// [releaseRequest]. MASIH DUMMY.
  Future<void> updateRequest(
    String id,
    LeavePermissionSubmission request,
  ) async {
    final index = _localIndexOf(id);
    await Future.delayed(_simulatedLatency);

    _local[index] = _build(id, request, released: false);
  }

  /// Mengajukan draft: statusnya jadi Pending dan tidak bisa diedit lagi.
  /// MASIH DUMMY.
  Future<void> releaseRequest(String id) async {
    final index = _localIndexOf(id);
    await Future.delayed(_simulatedLatency);

    final entry = _local[index];
    final state = _stateFor(released: true);

    _local[index] = LeavePermissionEntry(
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

  /// Hanya pengajuan lokal yang bisa diedit/dirilis; baris dari server belum
  /// punya endpoint-nya, jadi ditolak dengan pesan jelas, bukan salah alamat.
  int _localIndexOf(String id) {
    final index = _local.indexWhere((entry) => entry.id == id);
    if (index == -1) {
      AppLogger.info('Leave Permission $id belum punya endpoint edit/release');
      throw const ApiException(
        ApiErrorKind.server,
        'Editing this request is not available yet.',
      );
    }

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
}
