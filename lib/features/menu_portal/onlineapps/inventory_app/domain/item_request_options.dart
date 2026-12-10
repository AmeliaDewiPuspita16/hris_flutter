import '../../../../../core/utils/json_value.dart';
import 'item_request_stock_option.dart';
import 'item_request_status.dart';

/// Hak akses user di Item Request, dari `data.permissions`. Menggantikan
/// tebakan lewat 401/403 untuk menentukan siapa yang melihat tab Verification.
class ItemRequestPermissions {
  const ItemRequestPermissions({
    this.canSeeOthers = false,
    this.canVerify = false,
    this.canEditOthers = false,
    this.canMarkNewEmployee = false,
    this.isHod = false,
  });

  /// Inventory Admin / Reviewer / Admin: melihat line milik orang lain pada
  /// kategori yang boleh dikelolanya, dan antrean verifikasi.
  final bool canSeeOthers;

  /// Inventory Admin / Admin: boleh approve / reject. Reviewer hanya melihat.
  final bool canVerify;

  /// Admin: boleh mengedit line pending milik orang lain.
  final bool canEditOthers;

  /// Recruitment: seragam HR & GA bisa ditandai New Employee (dua checkbox
  /// New Employee / Damaged). Akun lain selalu Damaged tanpa checkbox.
  final bool canMarkNewEmployee;

  /// HOD (role `hod`): tab HOD Approval tampil.
  final bool isHod;

  /// Tab Verification tampil untuk siapa pun yang boleh melihat antreannya
  /// (server membalas 403 untuk akun lain).
  bool get canOpenVerification => canSeeOthers || canVerify;

  factory ItemRequestPermissions.fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return const ItemRequestPermissions();

    return ItemRequestPermissions(
      canSeeOthers: raw['can_see_others'] == true,
      canVerify: raw['can_verify'] == true,
      canEditOthers: raw['can_edit_others'] == true,
      canMarkNewEmployee: raw['can_mark_new_employee'] == true,
      isHod: raw['is_hod'] == true,
    );
  }
}

/// Departemen yang barangnya boleh diminta user (`departments[]`): miliknya
/// sendiri dan yang terbuka untuk semua (HR & GA, kode `08`).
class ItemRequestDepartment {
  const ItemRequestDepartment({
    required this.id,
    required this.name,
    this.code,
    this.isOwn = false,
  });

  /// Kode HR & GA: barangnya terbuka untuk semua departemen, dan seragamnya
  /// melewati HOD dulu.
  static const hrgaCode = '08';

  final int id;

  /// 2 digit, mis. `08`.
  final String? code;

  /// `HR & GA`
  final String name;

  /// Departemen user sendiri.
  final bool isOwn;

  bool get isHrga => code == hrgaCode;

  /// `08 - HR & GA`, seperti kolom Department di web.
  String get label => code == null ? name : '$code - $name';

  static ItemRequestDepartment? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;

    final id = raw['id'];
    if (id is! int) return null;

    return ItemRequestDepartment(
      id: id,
      // Kode 2 digit; bila terkirim sebagai angka (8), nol di depannya hilang.
      code: raw['code'] is int
          ? '${raw['code']}'.padLeft(2, '0')
          : textOrNull(raw['code'])?.trim(),
      name: textOrNull(raw['name']) ?? 'Department #$id',
      isOwn: raw['is_own'] == true,
    );
  }
}

/// Isi `GET .../inventory/item-request/options`.
///
/// ```json
/// "data": {
///   "items": [{"id": 7, "code": "ITE00007", "name": "BATERAI AA", ...}],
///   "statuses": [{"code": "pending", "label": "Pending"}, ...],
///   "permissions": {"can_see_others": false, "can_verify": false}
/// }
/// ```
class ItemRequestOptions {
  const ItemRequestOptions({
    required this.items,
    required this.statuses,
    required this.permissions,
    this.departments = const [],
    this.defaultDepartmentId,
  });

  /// Barang aktif yang boleh diminta.
  final List<ItemRequestStockOption> items;

  /// Pilihan filter status untuk daftar (kode + label dari server).
  final List<ItemRequestStatus> statuses;

  final ItemRequestPermissions permissions;

  /// Pilihan kolom Department di form.
  final List<ItemRequestDepartment> departments;

  /// Departemen user sendiri; null bila departemennya tidak punya barang dan
  /// pilihannya lebih dari satu.
  final int? defaultDepartmentId;

  /// Departemen pilihan awal form: [defaultDepartmentId], atau satu-satunya
  /// pilihan.
  ItemRequestDepartment? get initialDepartment {
    for (final d in departments) {
      if (d.id == defaultDepartmentId) return d;
    }
    return departments.length == 1 ? departments.single : null;
  }

  factory ItemRequestOptions.fromJson(Map<String, dynamic> json) {
    final items = <ItemRequestStockOption>[];
    for (final row in (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()) {
      try {
        items.add(ItemRequestStockOption.fromJson(row));
      } on FormatException {
        // Barang tanpa id tidak bisa diminta; lewati, sisanya tetap tampil.
      }
    }

    return ItemRequestOptions(
      items: items,
      statuses: [
        for (final row in (json['statuses'] as List<dynamic>? ?? const []))
          ItemRequestStatus.fromJson(row),
      ],
      permissions: ItemRequestPermissions.fromJson(json['permissions']),
      departments: (json['departments'] as List<dynamic>? ?? const [])
          .map(ItemRequestDepartment.tryParse)
          .whereType<ItemRequestDepartment>()
          .toList(),
      defaultDepartmentId: json['default_department_id'] is int
          ? json['default_department_id'] as int
          : int.tryParse('${json['default_department_id']}'),
    );
  }
}
