/// Alamat backend BIIE Portal beserta path endpoint-nya.
///
/// Base URL bisa ditimpa saat build tanpa mengubah kode, berguna untuk
/// menunjuk ke server staging atau ke IP lokal saat pengembangan:
///
/// ```
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
/// ```
class ApiConfig {
  const ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://biieportal.co.id',
    // defaultValue: 'http://127.0.0.1:8000',
  );

  /// Batas tunggu satu request sebelum dianggap gagal.
  static const Duration timeout = Duration(seconds: 20);

  /// Batas tunggu khusus unggah foto (sinyal lapangan sering lemah).
  static const Duration uploadTimeout = Duration(seconds: 90);

  static const String login = '/api/login';
  static const String logout = '/api/logout';

  /// Ganti foto profil milik user yang sedang login. Multipart dengan satu
  /// field berkas `avatar` (jpeg/jpg/png, maks 1024 KB). Responsnya
  /// berbentuk sama dengan login: `access_token`, `token_type`, `user`.
  static const String uploadProfile = '/api/upload_profile';

  /// Ganti password user yang sedang login. Body: `current_password`,
  /// `new_password` (min. 8 karakter, beda dari yang lama), dan
  /// `new_password_confirmation`. Berhasil: `data: null`. Password lama
  /// salah atau password baru tidak valid dibalas 422 dengan `errors`.
  static const String updatePassword = '/api/update_password';

  /// Cover kartu profil saat ini (`data.cover`) beserta daftar preset
  /// (`data.presets`) untuk layar "Change cover".
  static const String profileCover = '/api/profile_cover';

  /// Ganti cover, multipart dengan salah satu dari: `preset=<key>`,
  /// berkas `cover` (JPG/PNG, maks 6 MB, min 800x300 px), atau `keep=1`
  /// (atur ulang posisi gambar upload). Gambar boleh disertai
  /// `position[size|x|y]`. Responsnya `data.cover` yang baru.
  static const String updateProfileCover = '/api/update_profile_cover';

  /// Daftar departemen aktif — dipakai buat ngisi dropdown, misalnya di
  /// form pengumuman. Server yang urus filter `is_active` dan urutannya.
  static const String department = '/api/data/department';

  /// Menerbitkan pengumuman HR. Perlu izin `hr-announcement-post`, yang
  /// dimiliki role `hrga` dan `admin`. Dikirim sebagai multipart karena
  /// menerima lampiran `photos[]`.
  static const String hrAnnouncement = '/api/portal/hr_announcement';

  /// Procurement Monitoring. Daftar PR di path ini, detail satu PR di
  /// `$eprocurement/{id}`.
  ///
  /// Endpoint daftarnya menaruh `summary` dan `meta` bersebelahan dengan
  /// `data`, jadi harus diambil lewat [ApiClient.getEnvelope], bukan
  /// `getList`.
  static const String eprocurement = '/api/portal/apps/eprocurement';

  /// Keputusan atasan atas satu PR, dikirim dengan POST ke
  /// `$eprocurement/{id}/approve`, `/revision`, atau `/reject`.
  ///
  /// Body berisi `comments`: opsional untuk approve, wajib untuk revision
  /// dan reject
  static String eprocurementAction(int id, String action) =>
      '$eprocurement/$id/$action';

  /// IT/Media Request — riwayat permintaan milik user sendiri. Daftar di
  /// path ini, detail satu request di `$itRequest/{id}`.
  ///
  /// Sama seperti [eprocurement], endpoint daftarnya menaruh `summary` dan
  /// `meta` bersebelahan dengan `data`, jadi harus diambil lewat
  /// [ApiClient.getEnvelope].
  static const String itRequest = '/api/portal/apps/it_request';

  /// EST Work Order — daftar semua request di path ini (`?mine=1`, `status`,
  /// `type`, `per_page`, `page`). Seperti [eprocurement], `summary` dan
  /// `meta` bersebelahan dengan `data`, jadi diambil lewat
  /// [ApiClient.getEnvelope].
  static const String estRequest = '/api/portal/apps/est_work_order';

  /// Detail satu WO (rencana kerja, laporan selesai, timeline progress).
  /// `data`-nya satu objek, jadi cukup [ApiClient.get].
  static String estRequestDetail(int id) => '$estRequest/$id';

  /// Antrean keputusan HOD (hanya role `hod`).
  static const String estRequestApprovals = '$estRequest/approvals';

  static String estRequestApprove(int id) => '$estRequest/$id/approve';
  static String estRequestReject(int id) => '$estRequest/$id/reject';

  /// Verifikasi + rating oleh requester untuk WO yang sudah selesai
  /// (`can_rate = true`). Body: `star` (1-5) dan `message` (wajib, maks 1000
  /// karakter). Setelah ini status WO menjadi `finished`.
  static String estRequestRating(int id) => '$estRequest/$id/rating';

  /// HSE Work Permit — daftar (`?status=`, `?mine=1`, paginasi) dan submit
  /// di path ini, detail/hapus di `$hsePermit/{id}`.
  static const String hsePermit = '/api/portal/apps/hse_permit';
  static const String hsePermitOptions = '$hsePermit/options';
  static const String hsePermitApprovals = '$hsePermit/approvals';
  static String hsePermitDetail(int id) => '$hsePermit/$id';
  static String hsePermitApprove(int id) => '$hsePermit/$id/approve';
  static String hsePermitReject(int id) => '$hsePermit/$id/reject';
  static String hsePermitClose(int id) => '$hsePermit/$id/close';

  /// ___________________________MENU INDENT___________________________
  /// Daftar driver untuk dropdown Asign Vehicle (role admin driver).
  /// Responnya array polos, bukan amplop {data: ...}
  static const String indentDrivers = '/api/indent/admin/list_driver';

  /// Daftar SEMUA indent (semua user) untuk tab "List of User Requests"
  /// Respons dibungkus {message, status, data: [...]} dengan 'status
  /// berupa angka 200 (bukan kata 'success')
  static const String indent = '/api/indent';
  static const String indentMyList = '/api/indent/list';

  /// Indent milik user yang menunggu feedback — aturan yang sama dengan
  /// tabel "Indent Verification" di web.
  static const String indentAwaitingFeedback = '/api/indent/list/verify';

  /// Riwayat perjalanan driver yang login (berpaginasi): sudah di-Finish
  /// atau sudah diberi feedback.
  static const String indentDriverHistory = '/api/indent/driver/history';

  /// Buat indent baru, atau perbarui yang ada bila `id_recuitment` dikirim.
  static const String indentStore = '/api/indent/vehicle/store';
  static const String indentStoreRating = '/api/indent/vehicle/store_rating';

  /// Request yang menunggu keputusan atasan (hanya role `hod`).
  static const String indentHodList = '/api/list_hod_approve';
  static const String indentHodApprove = '/api/indent/vehicle/approve_hod';
  static const String indentHodReject = '/api/indent/vehicle/reject_hod';

  /// Request yang menunggu admin driver menetapkan kendaraan (tab Pending
  /// Vehicle Assigment). ISinya bergantung role pemanggil: untuk
  /// 'driver-admin' berisi request yang lolos HOD tapi belum diproses; untuk
  /// role lain bentuknya sama tapi isinya lain (atau kosong). Respons
  /// `{data: [...], admin: bool}` - ambil lewat [ApiClient.getEnvelope].
  static const String indentAdminList = '/api/indent/admin/list';

  /// Admin menetapkan kendaraan + driver ('status: 1') atau membatalkan
  /// ('status: 5').
  static const String indentAdminApprove = '/api/admin_indent/approve';

  /// ____________________________MENU INVENTORY____________________________
  /// nventory > Item Request. Satu request (kode `REQ-…`) berisi satu atau
  /// lebih LINE (satu barang per line); tiap line di-approve / reject / cancel
  /// sendiri. GET di path ini mengembalikan daftar LINE (`?status=`,
  /// `search`, `mine=1`, `page`, `per_page`), POST mengajukan request baru.
  ///
  /// Daftarnya menaruh `meta` bersebelahan dengan `data` (tanpa `summary`),
  /// jadi diambil lewat [ApiClient.getEnvelope].
  static const String itemRequest = '/api/portal/apps/inventory/item-request';

  /// Bahan form: `items`, `status`, dan `permissions`
  /// (`can_see_others`, `can_verify`). Query opsional: `search`.
  static const String itemRequestOptions = '$itemRequest/options';

  /// Badge: `data.count`
  static const String itemRequestPendingCount = '$itemRequest/pending-count';

  /// Antrean verifikasi: LINE pending pada kategori yang boleh dikelola user
  /// (`search`, `page`, `per_page`). Seperti [itemRequest], `meta` bersebelahan
  /// dengan `data` (tanpa `summary`), jadi diambil lewat
  /// [ApiClient.getEnvelope]. 403 untuk akun biasa.
  static const String itemRequestVerifications = '$itemRequest/verifications';

  /// Satu REQUEST berikut semua line yang boleh dilihat user.
  static String itemRequestDetail(int requestId) =>
      '$itemRequest/requests/$requestId';

  /// Satu LINE: GET detail, PUT edit (selagi pending).
  static String itemRequestLine(int lineId) => '$itemRequest/$lineId';

  /// Aksi atas satu line (POST, tanpa body). Cancel: requester membatalkan
  /// line pending miliknya, statusnya menjadi `rejected`. Approve / reject:
  /// InventoryAdmin / Admin; approve mengurangi stok dan gagal (422) bila
  /// stok tidak cukup.
  static String itemRequestLineApprove(int lineId) =>
      '$itemRequest/$lineId/approve';
  static String itemRequestLineReject(int lineId) =>
      '$itemRequest/$lineId/reject';
  static String itemRequestLineCancel(int lineId) =>
      '$itemRequest/$lineId/cancel';

  /// Antrean HOD (role `hod`): line seragam HR & GA yang menunggu HOD ini
  /// sebelum masuk antrean Inventory Admin (`search`, `page`, `per_page`).
  /// Bentuknya sama dengan [itemRequestVerifications]. 403 untuk non-HOD.
  static const String itemRequestHodVerifications =
      '$itemRequest/hod-verifications';

  /// Keputusan HOD atas satu line (POST, tanpa body). Approve meneruskan line
  /// ke antrean Inventory Admin (status tetap `pending`); reject menolaknya.
  static String itemRequestLineHodApprove(int lineId) =>
      '$itemRequest/$lineId/hod-approve';
  static String itemRequestLineHodReject(int lineId) =>
      '$itemRequest/$lineId/hod-reject';

  /// ___________________________INVENTORY > STOCK OPNAME___________________________
  /// Stock opname (Inventory > Stock Opname).
  ///
  /// GET = riwayat opname (`status`, `search`, `date_from`, `date_to`,
  /// `page`, `per_page`; `meta` bersebelahan dengan `data`, jadi lewat
  /// [ApiClient.getEnvelope]); POST = buat opname (draft, atau langsung
  /// confirm). `GET/PUT/DELETE {opnameBase}/{id}` = detail, ganti isi draft,
  /// hapus draft. Hanya untuk Admin, Inventory Admin, QC, dan Fixed Assets
  /// Inventory Control (selain itu 403).
  ///
  /// Alamat baru sejak API 2026-12-10, sama dengan menu web. Alamat lama
  /// `/inventory/estate-building/stock-opname` masih jalan tapi deprecated.
  static const String opnameBase = '/api/portal/apps/inventory/stock-opname';

  /// Store aktif beserta sub store (rak) aktifnya:
  /// `data.stores[].subStores[]`, masing-masing `{id, text}`.
  static const String opnameOptions = '$opnameBase/options';

  /// Daftar baris yang bisa dihitung (barang + lokasi + stok sistem).
  /// Query: `store_location_id`, `sub_store_id`, `search`, `opname_id`
  /// (baris sebuah draft ikut disertakan lengkap dengan `counted_qty`).
  static const String opnameCountableItems = '$opnameBase/countable-items';

  /// Cari barang menurut kode label QR / barcode (`?code=`).
  static const String opnameLookup = '$opnameBase/lookup';

  static String opnameDetail(int id) => '$opnameBase/$id';

  /// POST tanpa body: mengonfirmasi draft dan MENGUBAH STOK.
  static String opnameConfirm(int id) => '$opnameBase/$id/confirm';

  /// PDF opname, dokumen yang sama dengan Export PDF di web (berkas, bukan
  /// JSON). `?download=1` mengirimnya sebagai lampiran.
  static String opnamePdf(int id) => '$opnameBase/$id/pdf';

  /// __________________________MENU METER READING__________________________
  /// Satu record = satu meter pada satu periode. GET: daftar (`search` maks
  /// 100 karakter, `type` kwh|m3, `status` pending|approved|rejected,
  /// `recorded` 1|0, `page`, `per_page` maks 100); `meta` bersebelahan dengan
  /// `data`, jadi diambil lewat [ApiClient.getEnvelope].
  static const String meterReadingRecords =
      '/api/portal/apps/meter_reading/records';

  /// GET detail (`active_period` dan `can_write` ada di luar `data`, jadi
  /// pakai getEnvelope). POST di path yang sama = catat atau edit.
  static String meterReadingRecord(int id) => '$meterReadingRecords/$id';

  /// POST: bacaan baru periode berikutnya dari record yang sudah approved.
  /// `data.id` di balasan adalah ID baris BARU.
  static String meterReadingNewReading(int id) =>
      '$meterReadingRecords/$id/new_reading';

  /// ___________________________MENU OBSERVATION___________________________
  /// Observation Department — daftar semua temuan (`?month=YYYY-MM`,
  /// `category`, `id_dept`, `per_page`, `page`) dan buat temuan baru
  /// (POST multipart) di path ini.
  static const String observation = '/api/data/observation';

  /// Temuan OPEN untuk departemen user atau milik user sendiri.
  static const String observationRequests = '$observation/requests';
  static const String observationOptions = '$observation/options';

  /// Detail / edit (POST) / hapus (DELETE) satu temuan.
  static String observationDetail(int id) => '$observation/$id';
  static String observationClose(int id) => '$observation/$id/close';

  // --------------------------------- HRIS ----------------------------

  /// HRIS attendance. satu endpoint dua pemakai: 'today_schedule' untuk
  /// kartu jam kerja di BEranda, sedangkan 'month/summary/days' itu untuk
  /// layar Log Absensi (belum disambungkan)
  static const String attendance = '/api/portal/apps/hris/attendance';

  /// Jadwal shift per bulan (`?month=YYYY-MM`): satu entri per tanggal,
  /// termasuk tanggal yang belum terjadi. Dipakai Log Absensi untuk mengisi
  /// jadwal di tanggal yang belum punya realisasi kehadiran
  static const String shift = '/api/portal/apps/hris/shift';

  /// HRIS status pengajuan cuti milik user yang login (tab Status di layar
  /// Pengajuan). `data` berupa list, jadi diambil lewat [ApiClient.getList].
  static const String leaveStatus = '/api/portal/apps/hris/leave/status';

  /// Pengajuan cuti milik user. `POST` membuat pengajuan baru (body:
  /// `leave_type`, `start_date`, `end_date`, `description`, `is_urgent`,
  /// `status` = `draft` | `release`; untuk cuti per jam tambah `is_hour`,
  /// `start_time`, `end_time` format H:i WIB, tanggal mulai harus sama dengan
  /// tanggal akhir). Membalas 201 `{message, data}`.
  /// `PATCH {leaveRequest}/{id}` mengedit draft (body: field yang berubah),
  /// `POST .../{id}/release` merilis draft jadi pengajuan (tanpa body).
  /// Semuanya membalas `{message, data}` dengan `data` berbentuk sama seperti
  /// satu item [leaveStatus].
  static const String leaveRequest = '/api/portal/apps/hris/leave/request';

  static String leaveRequestDetail(String id) =>
      '$leaveRequest/${Uri.encodeComponent(id)}';

  static String leaveRequestRelease(String id) =>
      '${leaveRequestDetail(id)}/release';

  /// Riwayat Leave Permission. Untuk HOD/admin isinya satu departemen
  /// (`meta.scope = department`); `is_mine` menandai milik sendiri.
  static const String leavePermissions =
      '/api/portal/apps/hris/leave/permissions';

  /// Leave requests of the HOD's department (pending + last 2 years),
  /// with `meta.pending_count`. Role `hod` only.
  static const String leaveApprovals = '/api/portal/apps/hris/leave/approvals';

  /// Approve one request of [leaveApprovals] in HRIS (ERP Document Routing).
  /// Body: category (leave|overtime), decision (approve|reject), note.
  static String leaveApprovalDecision(String id) =>
      '$leaveApprovals/${Uri.encodeComponent(id)}/decision';

  /// Realisasi lembur per bulan (`?month=YYYY-MM`): total jam + menit lembur
  /// per tanggal. Dihitung dari pengajuan lembur yang sudah disetujui (status
  /// CO), BUKAN dari absensi: `checkin`/`checkout` berisi jam mulai/selesai
  /// pengajuan, dan menitnya `duration_hours` x 60. Dipakai Log Absensi dan
  /// tab Summary di Overtime Request.
  static const String overtime = '/api/portal/apps/hris/overtime';

  /// Pengajuan lembur milik user yang login. GET: riwayat (`data` berupa list,
  /// diambil lewat [ApiClient.getList]). POST: ajukan lembur baru; body
  /// `date`, `start_time`, `end_time`, `duration_hours`, `reason`, dan
  /// `status` = `draft` | `release` (boleh tidak dikirim: langsung dirilis).
  /// Membalas 201 `{message, data}` dengan `data` berbentuk sama seperti satu
  /// item riwayat (termasuk `can_edit`, true selama masih draft).
  static const String overtimeRequest =
      '/api/portal/apps/hris/overtime/request';

  /// Satu pengajuan lembur. `PATCH` mengedit draft (body: hanya field yang
  /// berubah: `date`, `start_time`, `end_time`, `duration_hours`, `reason`).
  /// 409 bila bukan draft atau jadwalnya bentrok, 404 bila milik karyawan lain.
  static String overtimeRequestDetail(String id) =>
      '$overtimeRequest/${Uri.encodeComponent(id)}';

  /// `POST` tanpa body: merilis draft untuk persetujuan. Sudah dirilis dibalas
  /// 200 tanpa menulis apa pun, sudah disetujui 409, status tidak berubah di
  /// HRIS 424.
  static String overtimeRequestRelease(String id) =>
      '${overtimeRequestDetail(id)}/release';

  /// Prakiraan cuaca Teluk Lobam per 3 jam (sumber BMKG, di-cache server).
  /// `data`: location, slots[], updated_at; `meta`: source, source_url, stale.
  static const String weather = '/api/portal/apps/weather';

  // ------------------------------ Notifications ------------------------

  /// Ringkasan jumlah approval yang masih menunggu, dipecah per modul
  /// (`it_request`, `est_work_order`, `indent_vehicle`, `eprocurement`) —
  /// dipakai banner "Approvals waiting" di Beranda. Leave TIDAK termasuk di
  /// sini; jumlahnya dari [leaveStatus]/`LeaveApprovalRepository` sendiri.
  static const String approvalsWaiting =
      '/api/portal/apps/notifications/approvals-waiting';

  /// FCM token perangkat ini. POST `{token, platform}` setelah login dan
  /// tiap kali token dirotasi; DELETE `?token=` saat logout. Token disimpan
  /// server di tabel sendiri (project Firebase `biie-portal-hris`), terpisah
  /// dari `users.fcm_token` milik app lama.
  static const String deviceToken = '/api/portal/apps/device-token';

  /// Isi tab Notifications dari server (`?unread=1`, `module`, `per_page`,
  /// `page`). `summary.unread` dan `meta` bersebelahan dengan `data`, jadi
  /// diambil lewat [ApiClient.getEnvelope].
  static const String notifications = '/api/portal/apps/notifications';

  static const String notificationsReadAll = '$notifications/read-all';
  static String notificationRead(int id) => '$notifications/$id/read';

  /// DELETE — membuang satu entri dari tab Notifications (geser untuk hapus).
  static String notificationDetail(int id) => '$notifications/$id';

  /// Daftar dokumen master IMS satu kategori, paginasi standar Laravel
  /// (`current_page`, `data`, `last_page`, dst. sejajar di akar respons).
  /// Query: `category`, `search` (nomor dokumen / judul), `per_page`, `page`.
  static const String imsDocuments = '/api/record/ims/documents';

  /// Kategori dokumen IMS (tab Manual, SOP, WI, Form, Annex, Form Template)
  /// beserta jumlah dokumennya.
  static const String imsDocumentCategories = '$imsDocuments/categories';

  /// PDF revisi terkini untuk dibaca di aplikasi (`Content-Disposition:
  /// inline`), bukan JSON. Galatnya JSON `{message}`: 401, 403 (Daily
  /// Worker), 404, 422 (Form Template, bukan PDF).
  static String imsDocumentPdf(int id) => '$imsDocuments/$id/pdf';

  // EST Project Monitoring
  static const String estExecutiveDashboard = '/api/est/dashboard/executive';
  static const String estProjects = '/api/est/projects';
  static String estProject(int id) => '$estProjects/$id';
  static String estProjectWorkers(int id) => '$estProjects/$id/workers';
  static String estAssignTeam(int id) => '$estProjects/$id/assign';
  static String estTransferWorkers(int id) =>
      '$estProjects/$id/workers/transfer';
  static String estUnassignWorkers(int id) =>
      '$estProjects/$id/workers/unassign';
  static String estCloseProject(int id) => '$estProjects/$id/close';
  static String estSubstitute(int projectId) =>
      '$estProjects/$projectId/substitute';
  static String estEndSubstitute(int projectId, int assignmentId) =>
      '$estProjects/$projectId/substitute/$assignmentId';
  static String estOpenSession(int projectId) =>
      '$estProjects/$projectId/sessions/open';
  static String estCloseSession(int projectId) =>
      '$estProjects/$projectId/sessions/close';
  static const String estMandors = '/api/est/resources/mandors';
  static const String estAvailableWorkers =
      '/api/est/resources/workers/available';
  static const String estAllWorkers = '/api/est/resources/workers/all';
}
