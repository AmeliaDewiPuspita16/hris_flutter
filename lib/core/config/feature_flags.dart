/// Saklar fitur yang sudah ada kodenya tapi belum siap dirilis (biasanya
/// karena API-nya belum ada).
///
/// Flag `false` = fitur tampil dalam keadaan nonaktif ("Soon", redup, tidak
/// bisa disentuh), seperti item menu HRIS dengan `isReady: false`. Kodenya
/// tetap ada dan tetap di-compile, jadi mengaktifkan lagi cukup mengubah
/// `false` menjadi `true` di sini.
class FeatureFlags {
  FeatureFlags._();

  /// Bagian "Recent Activity" di Beranda. Biarkan `false` sampai ada API
  /// aktivitas: isinya sekarang masih data contoh
  /// ([HomeDemoData.recentActivities]), sama untuk semua akun.
  static const recentActivity = false;

  /// Leave Approvals sudah terhubung ke API? Selama `false`, angka pending
  /// Leave dianggap 0 sehingga banner "Approvals waiting" di Beranda dan
  /// badge menu HRIS tidak menampilkan data dummy
  /// ([LeaveApprovalRepository] masih memakai daftar contoh di memori).
  /// Ubah ke `true` setelah repository-nya memakai endpoint sungguhan.
  static const leaveApproval = true;

  /// Kartu "Leave Balance" (saldo cuti/izin/lembur) di tab Summary pada
  /// Leave Request. Biarkan `false` sampai API saldo tersedia: isinya sekarang
  /// masih data dummy ([PengajuanRepository.fetchBalances]). Selama `false`,
  /// kartu tetap tampil tapi redup, tidak bisa disentuh, dan diberi penanda
  /// "Soon" (pola sama dengan [recentActivity]). Daftar riwayat bulanan di
  /// bawahnya tidak terpengaruh (sudah dari API).
  /// Ubah ke `true` setelah `fetchBalances` memakai endpoint sungguhan.
  static const leaveBalance = false;

  /// Saklar utama tombol "Submit Request" dan "Save as Draft" di Leave
  /// Request. Aktif bersama saklar per jenis di bawah: sebuah jenis hanya
  /// bisa dikirim bila `leaveSubmit` DAN saklar jenisnya `true`.
  static const leaveSubmit = true;

  /// Saklar per jenis pengajuan. Ubah ke `true` setelah backend mengonfirmasi
  /// API jenis itu (endpoint, body, dan nilai `leave_type`) dan sudah dites.
  /// Selama `false`, tombol Submit/Draft jenis itu nonaktif dengan keterangan
  /// "coming soon", supaya user tidak melihat "berhasil" padahal tidak ada
  /// yang terkirim.
  ///
  /// Annual Leave: terhubung (`POST/PATCH/release` di `leave/request`).
  static const leaveSubmitAnnual = true;

  /// Off in Lieu: nilai `leave_type` belum dikonfirmasi backend.
  static const leaveSubmitOil = false;

  /// Permission: endpoint dan nilai `leave_type` belum dikonfirmasi backend.
  static const leaveSubmitPermission = false;

  /// Medical Check: endpoint dan nilai `leave_type` belum dikonfirmasi.
  static const leaveSubmitMedicalCheck = false;

  /// PRATINJAU SAJA: tampilkan tab "My Assignments" (Indent Vehicle) di akun
  /// apa pun dengan data contoh, tanpa memeriksa role `driver` dan tanpa
  /// memanggil API. Matikan (`false`) sebelum rilis.
  static const previewIndentDriverTab = false;
}
