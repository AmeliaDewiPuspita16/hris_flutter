import '../../../../../core/utils/json_value.dart';

/// Satu barang yang bisa dipilih di form request
/// (`GET .../inventory/item-request/options` -> `data.items[]`), mis.
/// `ITE00107 - ISOLASI BENING (PCS)`.
class ItemRequestStockOption {
  const ItemRequestStockOption({
    required this.id,
    required this.code,
    required this.name,
    required this.unit,
    this.stock,
    this.imageUrl,
    this.category,
    this.subCategory,
    this.departmentId,
    this.departmentName,
    this.subtext,
    this.usesSizes = false,
    this.sizes = const [],
    this.locations = const [],
  });

  final int id;

  /// Kode barang, mis. `ITE00107` atau `STAT00001`.
  final String code;
  final String name;

  /// Satuan, mis. `PCS`, `RIM`, `BOX`, `PACK`.
  final String unit;

  /// Total stok di SEMUA store (boleh desimal); null kalau server tidak
  /// mengirimnya.
  final num? stock;

  /// Foto barang; null/kosong bila belum ada.
  final String? imageUrl;

  /// Nama kategori barang.
  final String? category;
  final String? subCategory;

  /// Departemen pemilik barang (`department` {id, name}): Inventory Admin
  /// departemen inilah yang memutuskan line-nya.
  final int? departmentId;
  final String? departmentName;

  /// Kategori seragam (UNIF). Seragam HR & GA butuh alasan New Employee /
  /// Damaged dan melewati HOD dulu. Dibaca dari nama kategori (server tidak
  /// mengirim kode kategori) atau dari `uses_sizes`.
  bool get isUniform =>
      usesSizes || (category?.toUpperCase().contains('UNIF') ?? false);

  /// Departemen Inventory Admin yang mengurus barang ini (dan store yang
  /// memegang stok terbanyak), dari `subtext`.
  final String? subtext;

  /// Barang berukuran (seragam): tiap line wajib membawa `size_id` dari
  /// [sizes].
  final bool usesSizes;

  /// Ukuran yang masih ada stoknya (`sizes`). Kosong untuk barang biasa.
  final List<ItemRequestSize> sizes;

  /// Store / sub store yang memegang stok barang ini (`locations`). Dipakai
  /// dialog Approve untuk memilih asal barang. Kosong = tidak ada stok.
  final List<ItemRequestLocation> locations;

  /// Lokasi yang cocok untuk satu line: semua lokasi, atau untuk seragam
  /// hanya yang ukurannya sama dengan [sizeId].
  List<ItemRequestLocation> locationsFor({int? sizeId}) => sizeId == null
      ? locations
      : locations.where((l) => l.sizeId == sizeId).toList();

  /// Seragam tanpa satu pun ukuran yang terbaca tidak bisa diminta: server
  /// pasti menolak line tanpa `size_id` yang sah.
  bool get canRequest => !usesSizes || sizes.isNotEmpty;

  /// `ITE00107 - ISOLASI BENING`
  String get title => '$code - $name';

  /// `ITE00107 - ISOLASI BENING (PCS)` — format yang sama dengan dropdown web.
  String get displayLabel => unit.isEmpty ? title : '$title ($unit)';

  /// `85` atau `2.5` — tanpa ".0" untuk angka bulat. "-" bila stok tidak
  /// diketahui.
  String get stockLabel => formatInventoryQuantity(stock);

  /// Melempar [FormatException] bila `id` tidak terbaca — tanpa id, request
  /// untuk barang ini tidak bisa dikirim.
  factory ItemRequestStockOption.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! int) {
      throw const FormatException('Respons barang inventory tidak memuat id');
    }

    return ItemRequestStockOption(
      id: id,
      code: '${json['code'] ?? ''}',
      name: '${json['name'] ?? ''}',
      unit: '${json['unit'] ?? ''}',
      stock: _optionalNum(json['stock']),
      imageUrl: textOrNull(json['image_url']),
      category: textOrNull(json['category']),
      subCategory: textOrNull(json['sub_category']),
      departmentId: json['department'] is Map<String, dynamic>
          ? _optionalNum((json['department'] as Map)['id'])?.toInt()
          : null,
      departmentName: json['department'] is Map<String, dynamic>
          ? textOrNull((json['department'] as Map)['name'])
          : textOrNull(json['department']),
      subtext: textOrNull(json['subtext']),
      usesSizes: json['uses_sizes'] == true,
      sizes: (json['sizes'] as List<dynamic>? ?? const [])
          .map(ItemRequestSize.tryParse)
          .whereType<ItemRequestSize>()
          .toList(),
      locations: (json['locations'] as List<dynamic>? ?? const [])
          .map(ItemRequestLocation.tryParse)
          .whereType<ItemRequestLocation>()
          .toList(),
    );
  }
}

/// Satu store (+ sub store) asal barang: elemen `locations` di options, atau
/// `location` pada line.
///
/// ```json
/// {"store_location_id": 5, "sub_store_id": null, "size_id": null,
///  "label": "Kitchen Store", "quantity": 2}
/// ```
class ItemRequestLocation {
  const ItemRequestLocation({
    required this.storeLocationId,
    required this.label,
    this.subStoreId,
    this.sizeId,
    this.stock,
  });

  final int storeLocationId;
  final int? subStoreId;

  /// Ukuran seragam yang stoknya di sini; null untuk barang biasa.
  final int? sizeId;

  /// `Kitchen Store`
  final String label;

  /// Stok di lokasi ini; null pada `location` line (server tidak mengirimnya).
  final num? stock;

  bool sameStoreAs(ItemRequestLocation other) =>
      storeLocationId == other.storeLocationId &&
      subStoreId == other.subStoreId;

  /// Null bila `store_location_id` tidak terbaca.
  static ItemRequestLocation? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;

    final store = _optionalNum(raw['store_location_id'])?.toInt();
    if (store == null) return null;

    return ItemRequestLocation(
      storeLocationId: store,
      subStoreId: _optionalNum(raw['sub_store_id'])?.toInt(),
      sizeId: _optionalNum(raw['size_id'])?.toInt(),
      label: textOrNull(raw['label']) ?? 'Store #$store',
      stock: _optionalNum(raw['quantity']),
    );
  }
}

/// Satu ukuran seragam: elemen `sizes` di options, atau `size` pada line
/// (`{id, name}`).
///
/// Bentuk elemen `sizes` belum pernah teramati (data belum punya seragam);
/// dokumentasi hanya menyebut "ukuran yang ada stoknya beserta jumlahnya".
/// Karena itu nama kolomnya dibaca longgar.
class ItemRequestSize {
  const ItemRequestSize({required this.id, required this.name, this.stock});

  final int id;

  /// `S`, `M`, `XL`, `42`, ...
  final String name;

  /// Stok ukuran ini; null bila server tidak mengirimnya.
  final num? stock;

  /// Null bila id tidak terbaca — ukuran tanpa id tidak bisa dikirim.
  static ItemRequestSize? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;

    final id = _optionalNum(raw['id'] ?? raw['size_id'])?.toInt();
    if (id == null) return null;

    final name = textOrNull(raw['name']) ??
        textOrNull(raw['label']) ??
        textOrNull(raw['text']) ??
        textOrNull(raw['size']) ??
        '#$id';

    return ItemRequestSize(
      id: id,
      name: name,
      stock: _optionalNum(raw['quantity'] ?? raw['stock'] ?? raw['qty']),
    );
  }
}

/// Jumlah/stok untuk tampilan: bilangan bulat tanpa ".0", desimal apa
/// adanya (maks 4 angka di belakang koma, tanpa nol di ujung).
String formatInventoryQuantity(num? value) {
  if (value == null) return '-';
  if (value == value.truncate()) return value.truncate().toString();

  var text = value.toStringAsFixed(4);
  text = text.replaceFirst(RegExp(r'0+$'), '');
  return text.endsWith('.') ? text.substring(0, text.length - 1) : text;
}

/// Server bisa mengirim angka atau teks ("12.5") untuk kolom desimal.
num? _optionalNum(Object? raw) {
  if (raw is num) return raw;
  final text = textOrNull(raw);
  return text == null ? null : num.tryParse(text);
}
