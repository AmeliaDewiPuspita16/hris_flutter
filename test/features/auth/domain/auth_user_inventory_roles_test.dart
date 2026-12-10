import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/features/auth/domain/auth_user.dart';

AuthUser _user(List<String> roles) =>
    AuthUser(id: 1, name: 'Test', email: 'test@example.com', roles: roles);

void main() {
  group('Stock Opname access (API 2026-12-10)', () {
    for (final role in [
      'admin',
      'inventory-superadmin',
      'inventory-admin',
      'inventory-qc',
      'inventory-fa-control',
    ]) {
      test('$role may open Stock Opname and Management', () {
        final user = _user([role]);
        expect(user.canAccessStockOpname, isTrue);
        expect(user.canAccessInventoryManagement, isTrue);
      });
    }

    test('QC and FAIC do not get My Categories / My Items', () {
      expect(_user(['inventory-qc']).canManageInventoryItems, isFalse);
      expect(_user(['inventory-fa-control']).canManageInventoryItems, isFalse);
      expect(_user(['inventory-admin']).canManageInventoryItems, isTrue);
    });

    test('other roles get neither', () {
      final user = _user(['hod']);
      expect(user.canAccessStockOpname, isFalse);
      expect(user.canAccessInventoryManagement, isFalse);
    });
  });
}
