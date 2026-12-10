import '../../../../../core/network/api_client.dart';
import '../../../../../core/network/api_config.dart';
import '../domain/item_request_options.dart';
import '../domain/item_request_detail.dart';
import '../domain/item_request_entry.dart';
import '../domain/item_request_hod.dart';
import '../domain/item_request_line.dart';
import '../domain/item_request_page.dart';

/// Akses API Inventory > Item Request. Tidak tahu soal HTTP — itu urusan
/// [ApiClient]. Pola sama dengan `EstRequestRepository`.
///
/// Mencakup semua endpoint Item Request di [ApiConfig]: options,
/// pending-count, daftar, verifikasi, detail line/request, submit, edit,
/// cancel, approve, dan reject.
class InventoryItemRequestRepository {
  InventoryItemRequestRepository({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Bahan form + hak akses user — `GET /item-request/options`.
  ///
  /// [search] menyaring barang menurut kode atau nama di server. Kosong
  /// berarti semua barang aktif. [departmentId] membatasi ke barang satu
  /// departemen. Form memakai keduanya kosong dan menyaring per departemen
  /// sendiri, jadi pindah departemen tidak perlu memuat ulang.
  ///
  /// Melempar `ApiException` bila gagal (mis. 403 untuk Daily Worker).
  Future<ItemRequestOptions> fetchOptions({
    String? search,
    int? departmentId,
  }) async {
    final query = search?.trim() ?? '';
    final params = {
      if (query.isNotEmpty) 'search': query,
      if (departmentId != null) 'department_id': '$departmentId',
    };
    final path = params.isEmpty
        ? ApiConfig.itemRequestOptions
        : Uri(path: ApiConfig.itemRequestOptions, queryParameters: params)
            .toString();

    final data = await _apiClient.get(path);
    return ItemRequestOptions.fromJson(data);
  }

  /// Angka badge — `GET /item-request/pending-count`.
  ///
  /// `count`: untuk Inventory Admin / QC / FAIC / Admin, line pending yang
  /// menunggu verifikasi (barang departemennya); untuk akun lain, line
  /// pending miliknya sendiri. `hod_count`: line yang menunggu user ini
  /// sebagai HOD.
  ///
  /// Melempar `ApiException` bila gagal.
  Future<ItemRequestPendingCount> fetchPendingCount() async {
    final data = await _apiClient.get(ApiConfig.itemRequestPendingCount);
    return ItemRequestPendingCount.fromJson(data);
  }

  /// Daftar LINE yang boleh dilihat user, request terbaru di atas —
  /// `GET /item-request`.
  ///
  /// Isinya milik sendiri, ditambah (Inventory Admin / Reviewer / Admin)
  /// line orang lain pada kategori yang boleh dikelolanya. Semua penyaringan
  /// dilakukan server: [status] (`pending` | `approved` | `rejected`),
  /// [search] (kode request, kode/nama barang, nama requester), dan [mine]
  /// (hanya milik sendiri). Server tidak mengirim `summary`, hanya `meta`.
  ///
  /// Melempar `ApiException` bila gagal.
  Future<ItemRequestPage> fetchRequests({
    int page = 1,
    int perPage = 20,
    String? status,
    String? search,
    bool mine = false,
  }) async {
    final keyword = search?.trim() ?? '';
    final path = Uri(
      path: ApiConfig.itemRequest,
      queryParameters: {
        'page': '$page',
        'per_page': '$perPage',
        if (status != null && status.isNotEmpty) 'status': status,
        if (keyword.isNotEmpty) 'search': keyword,
        if (mine) 'mine': '1',
      },
    ).toString();

    final envelope = await _apiClient.getEnvelope(path);
    return ItemRequestPage.fromEnvelope(envelope);
  }

  /// Antrean verifikasi: LINE pending pada kategori yang boleh dikelola user
  /// — `GET /item-request/verifications`. Bentuk tiap line sama dengan daftar
  /// biasa (tanpa `current_stock`; stok baru ada di [fetchLine]).
  ///
  /// [search] menyaring di server (kode request, kode/nama barang, nama
  /// requester).
  Future<ItemRequestPage> fetchVerifications({
    int page = 1,
    int perPage = 20,
    String? search,
  }) async {
    final keyword = search?.trim() ?? '';
    final path = Uri(
      path: ApiConfig.itemRequestVerifications,
      queryParameters: {
        'page': '$page',
        'per_page': '$perPage',
        if (keyword.isNotEmpty) 'search': keyword,
      },
    ).toString();

    final envelope = await _apiClient.getEnvelope(path);
    return ItemRequestPage.fromEnvelope(envelope);
  }

  /// Antrean HOD: line seragam HR & GA yang menunggu user ini sebagai HOD —
  /// `GET /item-request/hod-verifications`. Bentuk line sama dengan
  /// [fetchVerifications]; tiap line membawa `can_hod_decide`.
  ///
  /// Melempar `ApiException`; 403 untuk akun yang bukan HOD.
  Future<ItemRequestPage> fetchHodVerifications({
    int page = 1,
    int perPage = 20,
    String? search,
  }) async {
    final keyword = search?.trim() ?? '';
    final path = Uri(
      path: ApiConfig.itemRequestHodVerifications,
      queryParameters: {
        'page': '$page',
        'per_page': '$perPage',
        if (keyword.isNotEmpty) 'search': keyword,
      },
    ).toString();

    final envelope = await _apiClient.getEnvelope(path);
    return ItemRequestPage.fromEnvelope(envelope);
  }

  /// HOD menyetujui satu LINE — `POST /item-request/{line_id}/hod-approve`,
  /// tanpa body. Line tetap `pending` dan pindah ke antrean Inventory Admin.
  ///
  /// Melempar `ApiException`; 403 bila bukan HOD departemen line itu, 422
  /// bila line tidak lagi menunggu HOD atau milik HOD itu sendiri.
  Future<void> hodApproveLine(int lineId) =>
      _apiClient.postAction(ApiConfig.itemRequestLineHodApprove(lineId));

  /// HOD menolak satu LINE — `POST /item-request/{line_id}/hod-reject`.
  /// Status menjadi `rejected` ("Rejected by HOD"); Inventory Admin tidak
  /// pernah melihatnya.
  Future<void> hodRejectLine(int lineId) =>
      _apiClient.postAction(ApiConfig.itemRequestLineHodReject(lineId));

  /// Setujui satu LINE — `POST /item-request/{line_id}/approve`, tanpa body.
  /// Jumlahnya dikurangi dari stok.
  ///
  /// Line yang belum punya `location` mengambil stok dari [storeLocationId]
  /// (+ [subStoreId]) yang dipilih approver. Bila tidak dikirim, server
  /// memakai satu-satunya store yang memegang barang itu.
  ///
  /// Hanya Inventory Admin / Admin. Melempar `ApiException`; 403 untuk
  /// Inventory Admin departemen lain, 422 bila line sudah diputuskan atau
  /// stok kurang ("Insufficient stock for: …").
  Future<void> approveLine(
    int lineId, {
    int? storeLocationId,
    int? subStoreId,
  }) =>
      _apiClient.postAction(
        ApiConfig.itemRequestLineApprove(lineId),
        body: storeLocationId == null
            ? null
            : {
                'store_location_id': storeLocationId,
                if (subStoreId != null) 'sub_store_id': subStoreId,
              },
      );

  /// Tolak satu LINE
  Future<void> rejectLine(int lineId) =>
      _apiClient.postAction(ApiConfig.itemRequestLineReject(lineId));


  /// Satu LINE berikut request induknya — `GET /item-request/{line_id}`.
  /// Bedanya dengan baris di daftar: memuat `current_stock` (total stok
  /// barang saat ini), jadi dipakai sheet detail untuk "Current stock".
  ///
  /// Melempar `ApiException` bila gagal (403 / 404).
  Future<ItemRequestEntry> fetchLine(int lineId) async {
    final data = await _apiClient.get(ApiConfig.itemRequestLine(lineId));
    return ItemRequestEntry.fromJson(data);
  }

  /// Satu REQUEST dengan semua line yang boleh dilihat user —
  /// `GET /item-request/requests/{request_id}`.
  ///
  /// Melempar `ApiException` bila gagal: 403 bila user tidak boleh melihat
  /// satu pun line-nya, 404 bila request tidak ada.
  Future<ItemRequestDetail> fetchRequest(int requestId) async {
    final data = await _apiClient.get(ApiConfig.itemRequestDetail(requestId));
    return ItemRequestDetail.fromJson(data);
  }

  /// Ajukan request baru — `POST /item-request`
  ///
  /// Mengembalikan `message` dari server, yang menyebut apakah line disetujui
  /// otomatis (pengaju mengurus kategori itu) atau menunggu persetujuan.
  ///
  /// Melempar `ApiException` bila gagal: 422 untuk validasi (pesan pertama
  /// saja yang diambil `ApiClient`), 403 untuk Daily Worker.
  ///
  /// [departmentId]: departemen yang dipilih di form; semua barang harus
  /// miliknya (422 pada `items.N.item_id` bila tidak).
  Future<String?> submitRequest(
    List<ItemRequestLine> lines, {
    int? departmentId,
  }) async {
    final body = await _apiClient.postJson(
      ApiConfig.itemRequest,
      body: {
        if (departmentId != null) 'department_id': departmentId,
        'items': [for (final line in lines) line.toJson()],
      },
    );
    return _messageOf(body);
  }

  /// Ubah satu LINE yang msih pending - `PUT /item-request/{line_id}`,
  ///
  /// [sizeId] wajib untuk line seragam (ukurannya ikut dikirim ulang, sama
  /// dengan submit); null untuk barang biasa dan tidak dikirim.
  ///
  /// [purpose] wajib dikirim ulang untuk seragam HR & GA: tanpa itu server
  /// bisa menganggap line bukan untuk karyawan baru dan memindah HOD-nya.
  ///
  /// Melempar `ApiException`; 422 "This item is no longer pending." bila
  /// line sudah diputuskan.
  Future<String?> updateLine(
    int lineId, {
    required int itemId,
    required num quantity,
    required String reason,
    int? sizeId,
    UniformPurpose? purpose,
  }) async {
    final body =
        await _apiClient.putJson(ApiConfig.itemRequestLine(lineId), body: {
      'item_id': itemId,
      'quantity': quantity,
      'reason': reason.trim(),
      if (sizeId != null) 'size_id': sizeId,
      ...uniformPurposeJson(purpose),
    });
    return _messageOf(body);
  }

  /// Batalkan satu LINE pending milik sendiri —
  /// `POST /item-request/{line_id}/cancel`, tanpa body. Statusnya menjadi
  /// `rejected`; line lain di request yang sama tidak berubah.
  ///
  /// Melempar `ApiException` bila gagal.
  Future<void> cancelLine(int lineId) =>
      _apiClient.postAction(ApiConfig.itemRequestLineCancel(lineId));

  static String? _messageOf(Map<String, dynamic> body) {
    final message = body['message'];
    return message is String && message.trim().isNotEmpty
        ? message.trim()
        : null;
  }
}
