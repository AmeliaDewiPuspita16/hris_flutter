import '../../../core/network/api_config.dart';
import '../../profil/domain/profile_cover.dart';

/// Pengguna yang sedang masuk, hasil pemetaan `data.user` dari API login.
///
/// Hanya [id], [name], dan [email] yang diwajibkan. Sisanya nullable dengan
/// sengaja: satu field kosong pada satu akun tidak boleh menggagalkan login.
///
/// `fcm_token`, `last_login_ip`, dan timestamp dari server tidak disimpan
/// karena tidak ada yang memakainya di aplikasi ini.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.nik,
    this.phone,
    this.section,
    this.departmentId,
    this.subDepartmentId,
    this.dateOfBirth,
    this.gender,
    this.image,
    this.avatar,
    this.roles = const [],
    this.cover,
    this.isExe = false,
  });

  final int id;
  final String name;
  final String email;
  final String? nik;
  final String? phone;
  final String? section;
  final int? departmentId;
  final int? subDepartmentId;
  final String? dateOfBirth;
  final String? gender;

  /// Nama berkas foto dari server, misalnya `ElAfRc….jpg` — BUKAN URL penuh.
  /// Prefix direktorinya belum diketahui, jadi disimpan apa adanya.
  final String? image;

  final String? avatar;

  /// Nama role saja, misalnya `['gmo', 'it media']`. Objek role dari server
  /// (`guard_name`, `pivot`, timestamp) dibuang karena tidak dipakai.
  final List<String> roles;

  /// Cover kartu profil (objek `cover` di respons login). Null kalau server
  /// belum mengirimnya — header Profil memakai gambar bawaan.
  final ProfileCover? cover;

  /// Karyawan level Executive (`is_exe` di respons login). Executive tidak
  /// mengajukan lembur, jadi menu Overtime Request disembunyikan.
  ///
  /// Default false: sesi lama yang tersimpan sebelum field ini ada, atau
  /// respons yang tidak mengirimnya, tetap melihat menu seperti biasa.
  final bool isExe;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: _asInt(json['id']) ?? 0,
      name: _asString(json['name']) ?? '',
      email: _asString(json['email']) ?? '',
      nik: _asString(json['nik']),
      phone: _asString(json['no_hp']),
      section: _asString(json['section']),
      departmentId: _asInt(json['id_department']),
      subDepartmentId: _asInt(json['id_sub_department']),
      dateOfBirth: _asString(json['date_of_birth']),
      gender: _asString(json['gender']),
      image: _asString(json['image']),
      avatar: _asString(json['avatar']),
      roles: _rolesFrom(json['roles']),
      cover: ProfileCover.fromJson(json['cover']),
      isExe: _asBool(json['is_exe']),
    );
  }

  /// Kebalikan dari [fromJson], memakai nama field yang sama dengan server
  /// supaya hasilnya bisa dibaca ulang oleh [fromJson].
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'nik': nik,
      'no_hp': phone,
      'section': section,
      'id_department': departmentId,
      'id_sub_department': subDepartmentId,
      'date_of_birth': dateOfBirth,
      'gender': gender,
      'image': image,
      'avatar': avatar,
      'roles': [
        for (final role in roles) {'name': role},
      ],
      'cover': cover?.toJson(),
      'is_exe': isExe,
    };
  }

  /// Salinan dengan [cover] baru, mis. setelah user mengganti cover.
  AuthUser copyWithCover(ProfileCover? cover) => AuthUser(
        id: id,
        name: name,
        email: email,
        nik: nik,
        phone: phone,
        section: section,
        departmentId: departmentId,
        subDepartmentId: subDepartmentId,
        dateOfBirth: dateOfBirth,
        gender: gender,
        image: image,
        avatar: avatar,
        roles: roles,
        cover: cover,
        isExe: isExe,
      );

  /// Nama panggilan untuk sapaan di Beranda.
  String get firstName => _nameParts.isEmpty ? '' : _nameParts.first;

  /// Inisial untuk avatar bulat: huruf depan nama pertama dan terakhir.
  String get initials {
    final parts = _nameParts;
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Nama dipecah per kata, tahan terhadap spasi berlebih dari server.
  List<String> get _nameParts =>
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();

  /// URL foto profil yang siap dimuat, dibangun dari [image] (nama berkas
  /// apa adanya dari server) — null kalau user belum punya foto.
  ///
  /// Beda dari lampiran pengumuman/PR yang server-nya sudah mengirim URL
  /// penuh: di sini prefix foldernya (`storage/profile/`) belum pernah
  /// dikirim server, jadi klien yang menyusunnya sendiri.
  String? get photoUrl => image == null || image!.isEmpty
      ? null
      : '${ApiConfig.baseUrl}/storage/profile/$image';

  /// Boleh menerbitkan pengumuman HR — izin `hr-announcement-post`, yang
  /// menurut dokumentasi API dimiliki role `hrga` dan `admin`.
  ///
  /// Pemeriksaan di sini hanya untuk menyembunyikan tombol; server tetap
  /// penentu terakhir dan akan membalas 403 bila tidak berhak.
  bool get canPublishAnnouncement => hasRole('hrga') || hasRole('admin');

  /// Boleh mengakses tab tim IT (List Request/Report) di IT Request —
  /// dimiliki role `it media` dan `admin`.
  ///
  /// Sama seperti [canPublishAnnouncement]: cuma untuk menyembunyikan tab,
  /// server tetap penentu terakhir.
  bool get canManageItRequest => hasRole('it media') || hasRole('admin');

  /// Admin driver (`driver-admin`) dan admin umum (`admin`) — berhak melihat
  /// tab Pending Vehicle Assignment di Indent Vehicle (menetapkan plat &
  /// driver).
  ///
  /// Hanya untuk menyembunyikan tab; server tetap penentu terakhir (akun
  /// yang tidak berhak dibalas `admin: false`, jadi tab-nya kosong).
  bool get canAssignIndentVehicle =>
      hasRole('driver-admin') || hasRole('admin');

  /// Driver kendaraan (role `driver`) — di Indent Vehicle hanya melihat
  /// perjalanan yang ditugaskan kepadanya (tab My Assignments).
  ///
  /// Server yang menyaring isinya per driver; pemeriksaan di sini hanya
  /// untuk menentukan tab apa yang tampil.
  bool get isDriver => hasRole('driver');

  /// Atasan (role `hod`) — berhak melihat shortcut approval di Beranda.
  ///
  /// Sama seperti getter lain di sini: hanya untuk menampilkan/menyembunyikan
  /// UI, server tetap penentu terakhir.
  bool get isHod => hasRole('hod');

  /// Boleh memakai menu Overtime Request: hanya untuk non-executive (executive
  /// memakai Off in Lieu). Sesi lama tanpa `is_exe` dianggap non-executive
  /// (lihat [isExe]), jadi menu tetap ditampilkan.
  ///
  /// Sama seperti getter lain di sini: hanya untuk menampilkan/menyembunyikan
  /// menu, server tetap penentu terakhir.
  bool get canUseOvertime => !isExe;

  /// Role e-procurement. Pemilik salah satunya boleh melihat menu
  /// Procurement Monitoring di Online Apps (tidak harus semuanya).
  static const eprocurementRoles = [
    'admin',
    'epro-finance-gl',
    'epro-secretary',
    'epro-approver-finance',
    'epro-approver-gm',
    'epro-approver-dgm',
    'epro-approver-hod',
    'epro-procurement',
    'epro-requestor',
  ];

  /// Boleh melihat menu Procurement Monitoring — cukup punya salah satu
  /// role di [eprocurementRoles].
  ///
  /// Sama seperti getter lain di sini: hanya untuk menampilkan/menyembunyikan
  /// menu, server tetap penentu terakhir.
  bool get canAccessProcurement => eprocurementRoles.any(hasRole);

  bool get canAccessMeterReading =>
      hasRole('admin') || hasRole('meter reading roster');

  // /// Role yang boleh memutuskan PR pada tiap tahap approval.
  // /// Hanya untuk menampilkan/menyembunyikan tombol; server tetap penentu terakhir.
  // static const prApproverRoles = {
  //   'pending_hod': ['epro-approver-hod'],
  //   'pending_review': ['epro-secretary'],
  //   'pending_dgm': ['epro-approver-dgm'],
  //   'pending_finance': ['epro-approver-finance'],
  //   'pending_gm': ['epro-approver-gm'],
  // };

  // /// Boleh memutuskan PR yang sedang berstatus [statusCode].
  // bool canDecidePr(String statusCode) {
  //   final allowed = prApproverRoles[statusCode];
  //   if (allowed == null) return false;
  //   return hasRole('admin') || allowed.any(hasRole);
  // }

  /// Boleh membuka menu EST Project Monitoring — role `admin` atau
  /// `est building`.
  ///
  /// Sama seperti getter lain di sini: hanya untuk mengaktifkan menu,
  /// server tetap penentu terakhir.
  bool get canAccessEstProjectMonitoring =>
      hasRole('admin') || hasRole('est building');

  /// yang mendapat menu Inventory > Management: pengelola barang, ditambah
  /// siapa pun yang boleh Stock Opname (QC / FAIC hanya melihat kartu itu).
  bool get canAccessInventoryManagement =>
      canManageInventoryItems || canAccessStockOpname;

  /// yang mendapat kartu My Categories / My Items di Inventory > Management.
  /// `inventory-superadmin` = "Admin" di modul Inventory web. (Role lama
  /// `inventory-reviewer` sudah tidak ada; digantikan `inventory-qc` dan
  /// `inventory-fa-control`.)
  bool get canManageInventoryItems =>
      hasRole('admin') ||
      hasRole('inventory-superadmin') ||
      hasRole('inventory-admin');

  /// yang mendapat menu Inventory > Management > Stock Opname: Admin,
  /// Inventory Admin, QC, Fixed Assets Inventory Control (sama dengan menu
  /// web, API 2026-12-10).
  bool get canAccessStockOpname =>
      hasRole('admin') ||
      hasRole('inventory-superadmin') ||
      hasRole('inventory-admin') ||
      hasRole('inventory-qc') ||
      hasRole('inventory-fa-control');

  bool hasRole(String role) {
    final target = role.toLowerCase();
    return roles.any((r) => r.toLowerCase() == target);
  }

  static List<String> _rolesFrom(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((role) => _asString(role['name']))
        .whereType<String>()
        .toList(growable: false);
  }

  /// Server kadang mengirim angka sebagai teks; keduanya diterima.
  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  /// Server bisa mengirim boolean sebagai `true`, `1`, atau `"1"`/`"true"`.
  static bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      return v == 'true' || v == '1';
    }
    return false;
  }

  static String? _asString(dynamic value) {
    if (value is String) return value;
    return value?.toString();
  }
}
