import 'package:material_ui/material_ui.dart';
import '../../../core/config/feature_flags.dart';
import '../../../core/theme/app_colors.dart';

import '../../shared/domain/role.dart';

enum LeaveType {
  cutiTahunan,
  izin,
  lembur,
  cutiPengganti,
  cekKesehatan,
}

extension LeaveTypeX on LeaveType {
  String get label {
    switch (this) {
      case LeaveType.cutiTahunan:
        return 'Annual Leave';

      case LeaveType.izin:
        return 'Permission';

      case LeaveType.lembur:
        return 'Overtime';

      case LeaveType.cutiPengganti:
        return 'Off in Lieu';

      case LeaveType.cekKesehatan:
        return 'Medical Check';
    }
  }

  IconData get icon {
    switch (this) {
      case LeaveType.cutiTahunan:
        return Icons.beach_access_outlined;

      case LeaveType.izin:
        return Icons.assignment_turned_in_outlined;

      case LeaveType.lembur:
        return Icons.more_time_outlined;

      case LeaveType.cutiPengganti:
        return Icons.event_available_outlined;

      case LeaveType.cekKesehatan:
        return Icons.medical_information_outlined;
    }
  }

  /// Jenis yang punya penanda `is_urgent` (Annual Leave dan OIL). Draft semua
  /// jenis leave bisa dibuat, diedit, dan dirilis lewat `leave/request`
  /// selama statusnya masih draft.
  bool get isLeaveRequest =>
      this == LeaveType.cutiTahunan || this == LeaveType.cutiPengganti;

  /// Nilai `leave_type` untuk `POST /api/portal/apps/hris/leave/request`.
  ///
  /// Hanya `annual` yang sudah dikonfirmasi backend. Sisanya PERKIRAAN —
  /// samakan dengan nilai yang diterima backend. Lembur null karena
  /// pengajuannya lewat endpoint `overtime/request`, bukan `leave/request`.
  String? get apiValue {
    switch (this) {
      case LeaveType.cutiTahunan:
        return 'annual';

      case LeaveType.izin:
        return 'permission';

      case LeaveType.cutiPengganti:
        return 'oil';

      case LeaveType.cekKesehatan:
        return 'medical_check';

      case LeaveType.lembur:
        return null;
    }
  }

  /// Apakah Submit / Save as Draft untuk jenis ini sudah boleh dipakai
  /// (API-nya sudah dikonfirmasi backend). Diatur per jenis lewat
  /// `FeatureFlags.leaveSubmit*`, jadi jenis yang belum siap tidak mengirim
  /// data palsu ke user. Dipakai bersama `FeatureFlags.leaveSubmit`.
  bool get isSubmitEnabled {
    switch (this) {
      case LeaveType.cutiTahunan:
        return FeatureFlags.leaveSubmitAnnual;

      case LeaveType.izin:
        return FeatureFlags.leaveSubmitPermission;

      case LeaveType.lembur:
        // Tidak diajukan dari layar ini (lihat optionsFor).
        return false;

      case LeaveType.cutiPengganti:
        return FeatureFlags.leaveSubmitOil;

      case LeaveType.cekKesehatan:
        return FeatureFlags.leaveSubmitMedicalCheck;
    }
  }

  /// Warna khas tiap jenis. Sengaja menghindari hijau/oranye/merah supaya
  /// tidak bentrok dengan warna badge status (Approved/Pending/Rejected)
  /// yang tampil bersebelahan di daftar riwayat.
  Color get color =>
      AppColors.isDark ? AppColors.onDark(_lightColor) : _lightColor;

  Color get _lightColor {
    switch (this) {
      case LeaveType.cutiTahunan:
        return const Color(0xFF3B6FD4);

      case LeaveType.izin:
        return const Color(0xFF7E57C2);

      case LeaveType.lembur:
        return const Color(0xFF8D6E63);

      case LeaveType.cutiPengganti:
        return const Color(0xFF0E8A9B);

      case LeaveType.cekKesehatan:
        return const Color(0xFFD6457A);
    }
  }

  /// Versi terang dari [color], untuk latar ikon/pill.
  Color get background =>
      AppColors.isDark ? AppColors.tintOnCard(_lightColor) : _lightBackground;

  Color get _lightBackground {
    switch (this) {
      case LeaveType.cutiTahunan:
        return const Color(0xFFE8F0FE);

      case LeaveType.izin:
        return const Color(0xFFF1EBFA);

      case LeaveType.lembur:
        return const Color(0xFFF3ECE8);

      case LeaveType.cutiPengganti:
        return const Color(0xFFE0F5F8);

      case LeaveType.cekKesehatan:
        return const Color(0xFFFDE8F0);
    }
  }

  /// Cari jenis dari label tampilannya — riwayat menyimpan label, bukan enum.
  static LeaveType? fromLabel(String label) {
    for (final type in LeaveType.values) {
      if (type.label == label) return type;
    }
    return null;
  }

  /// Cari jenis dari nama yang dikirim HRIS (mis. "Cuti Tahunan"). Label
  /// tampilan aplikasi berbahasa Inggris ("Annual Leave"), jadi nama dari API
  /// harus dipetakan dulu supaya ikon, warna, dan filter jenis tetap cocok.
  ///
  /// Mengembalikan null bila namanya belum dikenal.
  static LeaveType? fromApiName(String name) {
    switch (name.trim().toLowerCase()) {
      case 'cuti tahunan':
      case 'annual leave':
        return LeaveType.cutiTahunan;

      case 'izin':
      case 'permission':
        return LeaveType.izin;

      case 'lembur':
      case 'overtime':
        return LeaveType.lembur;

      case 'cuti pengganti':
      case 'off in lieu':
      case 'oil':
        return LeaveType.cutiPengganti;

      case 'cek kesehatan':
      case 'medical check':
        return LeaveType.cekKesehatan;
    }
    return null;
  }

  /// Lembur pribadi hanya untuk Non-Executive.
  static bool showPersonalLembur(Role role) {
    return role == Role.nonExecutive;
  }

  /// Pilihan jenis pengajuan berdasarkan role.
  static List<LeaveType> optionsFor(Role role) {
    return [
      LeaveType.cutiTahunan,
      LeaveType.izin,
      // Overtime TIDAK ada di sini: punya menu dan layar sendiri
      // (overtime_request). Enum `lembur` tetap ada karena dipakai bersama
      // oleh Leave Approvals.
      if (!showPersonalLembur(role)) LeaveType.cutiPengganti,
      LeaveType.cekKesehatan,
    ];
  }
}

/// Padanan "Leave Category" dari HRIS Web.
///
/// Untuk sementara data dibuat statis.
/// Nanti ketika API sudah tersedia, enum ini dapat diganti
/// dengan model dari response API.
enum LeaveCategory {
  dukaCita,
  cutiHaji,
  keluargaDirawat,
  khitanBaptisAnak,
  cutiMelahirkan,
  dinasLuar,
  istriMelahirkan,
  kelebihanJamKerja,
  mcSakit,
  kewajibanNegara,
  menikah,
  menikahkanAnak,
  publicHoliday,
  unpaidLeave,
}

extension LeaveCategoryX on LeaveCategory {
  /// Kode mengikuti Leave Category pada HRIS Web.
  String get code {
    switch (this) {
      case LeaveCategory.dukaCita:
        return 'CD';

      case LeaveCategory.cutiHaji:
        return 'CH';

      case LeaveCategory.keluargaDirawat:
        return 'CIA';

      case LeaveCategory.khitanBaptisAnak:
        return 'CK';

      case LeaveCategory.cutiMelahirkan:
        return 'CML';

      case LeaveCategory.dinasLuar:
        return 'DL';

      case LeaveCategory.istriMelahirkan:
        return 'IM';

      case LeaveCategory.kelebihanJamKerja:
        return 'KJK';

      case LeaveCategory.mcSakit:
        return 'MC';

      case LeaveCategory.kewajibanNegara:
        return 'MKN';

      case LeaveCategory.menikah:
        return 'MR';

      case LeaveCategory.menikahkanAnak:
        return 'MRA';

      case LeaveCategory.publicHoliday:
        return 'PH';

      case LeaveCategory.unpaidLeave:
        return 'UPL';
    }
  }

  String get label {
    switch (this) {
      case LeaveCategory.dukaCita:
        return 'Duka Cita';

      case LeaveCategory.cutiHaji:
        return 'Cuti Haji';

      case LeaveCategory.keluargaDirawat:
        return 'Istri/Suami/Anak Dirawat';

      case LeaveCategory.khitanBaptisAnak:
        return 'Khitan/Baptis Anak';

      case LeaveCategory.cutiMelahirkan:
        return 'Cuti Melahirkan';

      case LeaveCategory.dinasLuar:
        return 'Dinas Luar';

      case LeaveCategory.istriMelahirkan:
        return 'Istri Melahirkan';

      case LeaveCategory.kelebihanJamKerja:
        return 'Kelebihan Jam Kerja';

      case LeaveCategory.mcSakit:
        return 'MC/Sakit';

      case LeaveCategory.kewajibanNegara:
        return 'Menjalankan Kewajiban Negara';

      case LeaveCategory.menikah:
        return 'Menikah';

      case LeaveCategory.menikahkanAnak:
        return 'Menikahkan Anak';

      case LeaveCategory.publicHoliday:
        return 'Public Holiday';

      case LeaveCategory.unpaidLeave:
        return 'Unpaid Leave';
    }
  }

  IconData get icon {
    switch (this) {
      case LeaveCategory.dukaCita:
        return Icons.sentiment_dissatisfied_outlined;

      case LeaveCategory.cutiHaji:
        return Icons.mosque_outlined;

      case LeaveCategory.keluargaDirawat:
        return Icons.local_hospital_outlined;

      case LeaveCategory.khitanBaptisAnak:
        return Icons.celebration_outlined;

      case LeaveCategory.cutiMelahirkan:
        return Icons.pregnant_woman_outlined;

      case LeaveCategory.dinasLuar:
        return Icons.business_center_outlined;

      case LeaveCategory.istriMelahirkan:
        return Icons.child_friendly_outlined;

      case LeaveCategory.kelebihanJamKerja:
        return Icons.more_time_outlined;

      case LeaveCategory.mcSakit:
        return Icons.medical_services_outlined;

      case LeaveCategory.kewajibanNegara:
        return Icons.account_balance_outlined;

      case LeaveCategory.menikah:
        return Icons.favorite_border;

      case LeaveCategory.menikahkanAnak:
        return Icons.family_restroom_outlined;

      case LeaveCategory.publicHoliday:
        return Icons.calendar_month_outlined;

      case LeaveCategory.unpaidLeave:
        return Icons.money_off_outlined;
    }
  }

  /// Semua kategori Leave Category untuk sementara.
  static List<LeaveCategory> get all => LeaveCategory.values;
}
