import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_entry.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_line.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_stock_option.dart';

void main() {
  group('ItemRequestStockOption sizes', () {
    test('barang biasa (bentuk asli dari server) bisa diminta', () {
      final option = ItemRequestStockOption.fromJson({
        'id': 5,
        'code': '08010010005',
        'name': 'AMPLOP A3 LOGO',
        'unit': null,
        'stock': 497,
        'uses_sizes': false,
        'sizes': [],
        'locations': [
          {
            'store_location_id': 1,
            'sub_store_id': null,
            'size_id': null,
            'label': 'Lantai 2 Wisma',
            'quantity': 497,
          },
        ],
      });

      expect(option.usesSizes, isFalse);
      expect(option.sizes, isEmpty);
      expect(option.canRequest, isTrue);
      expect(option.unit, '');
    });

    test('seragam membaca sizes {id, name, quantity}', () {
      final option = ItemRequestStockOption.fromJson({
        'id': 300,
        'code': 'UNI001',
        'name': 'Wearpack',
        'unit': 'PCS',
        'uses_sizes': true,
        'sizes': [
          {'id': 1, 'name': 'M', 'quantity': 4},
          {'id': 2, 'name': 'L', 'quantity': '2.5'},
        ],
      });

      expect(option.canRequest, isTrue);
      expect(option.sizes.map((s) => s.name), ['M', 'L']);
      expect(option.sizes.last.stock, 2.5);
    });

    test('seragam dengan nama kolom lain tetap terbaca', () {
      final option = ItemRequestStockOption.fromJson({
        'id': 301,
        'uses_sizes': true,
        'sizes': [
          {'size_id': '7', 'label': 'XL', 'stock': 3},
          {'name': 'tanpa id'},
          'bukan objek',
        ],
      });

      expect(option.sizes, hasLength(1));
      expect(option.sizes.single.id, 7);
      expect(option.sizes.single.name, 'XL');
      expect(option.sizes.single.stock, 3);
    });

    test('seragam tanpa ukuran tidak bisa diminta', () {
      final option = ItemRequestStockOption.fromJson({
        'id': 302,
        'uses_sizes': true,
        'sizes': [],
      });

      expect(option.canRequest, isFalse);
    });
  });

  group('ItemRequestLine.toJson', () {
    test('size_id hanya dikirim untuk seragam', () {
      const plain = ItemRequestLine(itemId: 5, quantity: 2, reason: ' a ');
      const uniform =
          ItemRequestLine(itemId: 300, quantity: 1, reason: 'b', sizeId: 2);

      expect(plain.toJson(), {'item_id': 5, 'quantity': 2, 'reason': 'a'});
      expect(uniform.toJson()['size_id'], 2);
    });
  });

  group('ItemRequestEntry size', () {
    Map<String, dynamic> line({Object? size}) => {
          'id': 17,
          'request': {'id': 12, 'code': 'REQ00010'},
          'item': {'id': 28, 'name': 'TINTA', 'unit': 'PCS'},
          'size': size,
          'quantity': 2,
          'status': {'code': 'pending', 'label': 'Pending'},
        };

    test('size null (bentuk asli dari server)', () {
      final entry = ItemRequestEntry.fromJson(line());

      expect(entry.size, isNull);
      expect(entry.quantityLabel, '2 PCS');
    });

    test('size {id, name} ikut tampil di quantityLabel', () {
      final entry = ItemRequestEntry.fromJson(line(size: {'id': 2, 'name': 'L'}));

      expect(entry.size!.id, 2);
      expect(entry.quantityLabel, '2 PCS · Size L');
    });
  });
}
