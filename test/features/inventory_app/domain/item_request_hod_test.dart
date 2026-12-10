import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_entry.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_hod.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_line.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/inventory_app/domain/item_request_options.dart';

void main() {
  group('ItemRequestEntry HOD fields', () {
    test('reads hod_approval, progress, for_damaged and can_hod_decide', () {
      final entry = ItemRequestEntry.fromJson({
        'id': 31,
        'request': {'id': 12, 'code': 'REQ-0012'},
        'item': {'id': 7, 'code': '08420810001', 'name': 'Uniform Shirt'},
        'quantity': 1,
        'reason': 'Torn',
        'status': {'code': 'pending', 'label': 'Waiting HOD'},
        'for_damaged': true,
        'can_hod_decide': true,
        'hod_approval': {
          'status': 'pending',
          'department': 'EVD',
          'decided_by': null,
          'decided_at': null,
        },
        'progress': [
          {'title': 'Submitted', 'state': 'done', 'by': 'Ani'},
          {'title': 'HOD Approval', 'state': 'current', 'note': 'Waiting'},
          {'title': 'Inventory Verification', 'state': 'upcoming'},
        ],
      });

      expect(entry.forDamaged, isTrue);
      expect(entry.forNewEmployee, isFalse);
      expect(entry.canHodDecide, isTrue);
      expect(entry.hodApproval?.isPending, isTrue);
      expect(entry.hodApproval?.department, 'EVD');
      expect(entry.waitingHod, isTrue);
      expect(entry.status.isWaitingHod, isTrue);
      expect(entry.progress.map((s) => s.state),
          ['done', 'current', 'upcoming']);
      expect(entry.progress.first.by, 'Ani');
    });

    test('line without HOD has no approval and no progress', () {
      final entry = ItemRequestEntry.fromJson({
        'id': 1,
        'status': {'code': 'pending', 'label': 'Pending'},
        'hod_approval': null,
      });

      expect(entry.hodApproval, isNull);
      expect(entry.progress, isEmpty);
      expect(entry.waitingHod, isFalse);
      expect(entry.status.isWaitingHod, isFalse);
    });
  });

  test('pending-count reads hod_count', () {
    final counts =
        ItemRequestPendingCount.fromJson({'count': 3, 'hod_count': 2});
    expect(counts.count, 3);
    expect(counts.hodCount, 2);
    expect(ItemRequestPendingCount.fromJson({'count': 1}).hodCount, 0);
  });

  group('uniform purpose body', () {
    test('sends both flags explicitly', () {
      expect(uniformPurposeJson(UniformPurpose.damaged),
          {'for_new_employee': false, 'for_damaged': true});
      expect(uniformPurposeJson(UniformPurpose.newEmployee),
          {'for_new_employee': true, 'for_damaged': false});
      expect(uniformPurposeJson(null), isEmpty);
    });

    test('line without purpose sends no flags', () {
      const line = ItemRequestLine(itemId: 1, quantity: 1, reason: 'x');
      expect(line.toJson().containsKey('for_damaged'), isFalse);
    });
  });

  test('options read departments, default and new permissions', () {
    final options = ItemRequestOptions.fromJson({
      'items': [],
      'statuses': [],
      'departments': [
        {'id': 3, 'code': '05', 'name': 'EVD', 'is_own': true},
        {'id': 8, 'code': 8, 'name': 'HR & GA', 'is_own': false},
      ],
      'default_department_id': 3,
      'permissions': {'is_hod': true, 'can_mark_new_employee': true},
    });

    expect(options.departments.length, 2);
    expect(options.departments[1].isHrga, isTrue);
    expect(options.departments[1].label, '08 - HR & GA');
    expect(options.initialDepartment?.id, 3);
    expect(options.permissions.isHod, isTrue);
    expect(options.permissions.canMarkNewEmployee, isTrue);
  });
}
