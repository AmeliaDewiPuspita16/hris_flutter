import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../domain/overtime_month.dart';
import '../domain/overtime_request_entry.dart';
import '../domain/overtime_submission.dart';

/// Sumber data lembur dari HRIS. Tidak tahu soal HTTP; itu urusan
/// [ApiClient].
class OvertimeRepository {
  OvertimeRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Lembur yang disetujui untuk satu bulan.
  ///
  /// Melempar [ApiException] bila gagal.
  Future<OvertimeMonth> fetchMonth(DateTime month) async {
    final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final data = await _apiClient.get('${ApiConfig.overtime}?month=$key');

    return OvertimeMonth.fromJson(data);
  }

  /// Riwayat pengajuan lembur, urutan mengikuti server (tanggal terbaru dulu).
  ///
  /// Melempar [ApiException] bila gagal.
  Future<List<OvertimeRequestEntry>> fetchRequests() async {
    final rows = await _apiClient.getList(ApiConfig.overtimeRequest);

    return rows
        .whereType<Map<String, dynamic>>()
        .map(OvertimeRequestEntry.fromJson)
        .toList();
  }

  /// Mengajukan lembur baru, atau menyimpannya sebagai draft bila [mode]
  /// adalah [OvertimeSaveMode.draft] (server membalas 201 untuk keduanya).
  ///
  /// Melempar [ApiException] bila gagal; pesannya siap ditampilkan, termasuk
  /// penolakan server seperti pengajuan ganda.
  Future<OvertimeRequestEntry> submitRequest(
    OvertimeSubmission request, {
    OvertimeSaveMode mode = OvertimeSaveMode.release,
  }) async {
    final data = await _apiClient.post(
      ApiConfig.overtimeRequest,
      body: request.toJson(mode: mode),
    );

    return OvertimeRequestEntry.fromJson(data);
  }

  /// Mengubah draft (`PATCH`). [changes] hanya berisi field yang berubah, lihat
  /// [OvertimeSubmission.changesFrom].
  ///
  /// Server menolak dengan 409 bila record bukan draft atau jadwalnya bentrok,
  /// dan 404 bila bukan milik user. Isi balasan tidak dibaca; pemanggil cukup
  /// memuat ulang daftar.
  Future<void> updateRequest(String id, Map<String, dynamic> changes) async {
    await _apiClient.patch(ApiConfig.overtimeRequestDetail(id), body: changes);
  }

  /// Merilis draft untuk persetujuan (`POST .../release`, tanpa body). Sudah
  /// dirilis dibalas 200 tanpa menulis apa pun; sudah disetujui ditolak 409;
  /// 424 bila status di HRIS ternyata tidak berubah.
  ///
  /// Memakai `postAction`, bukan `post`: isi balasan tidak dibaca, dan `post`
  /// menganggap gagal bila `data` bukan objek walau rilisnya sudah berhasil.
  Future<void> releaseRequest(String id) async {
    await _apiClient.postAction(ApiConfig.overtimeRequestRelease(id));
  }
}
