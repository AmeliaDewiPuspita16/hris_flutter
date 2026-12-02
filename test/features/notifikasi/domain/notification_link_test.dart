import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/features/leave_approval/presentation/screens/leave_approval_screen.dart';
import 'package:hris_mobile/features/overtime_request/presentation/screens/overtime_request_screen.dart';
import 'package:hris_mobile/features/pengajuan/presentation/screens/pengajuan_screen.dart';
import 'package:hris_mobile/features/shared/domain/role.dart';
import 'package:hris_mobile/features/menu_portal/data_app/indent_vehicle/presentation/screens/indent_vehicle_screen.dart';
import 'package:hris_mobile/features/menu_portal/data_app/observation_department/presentation/screens/observation_dept_screen.dart';
import 'package:hris_mobile/features/notifikasi/data/notification_inbox_repository.dart';
import 'package:hris_mobile/features/notifikasi/domain/notification_category.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/hse_work_request/presentation/screens/hse_work_request_list_screen.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/procurement/presentation/screens/procurement_page.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/work_order/est_request/presentation/screens/est_request_screen.dart';
import 'package:hris_mobile/features/menu_portal/onlineapps/work_order/it_request/presentation/screens/it_request_screen.dart';
import 'package:hris_mobile/features/notifikasi/domain/notification_link.dart';
import 'package:hris_mobile/features/notifikasi/presentation/notification_routes.dart';

void main() {
  group('NotificationLink.fromData', () {
    test('membaca payload FCM dari backend', () {
      final link = NotificationLink.fromData({
        'notification_id': '32',
        'module': 'eprocurement',
        'type': 'approval_needed',
        'id': '9',
        'audience': 'approver',
        'filter': 'pending_dgm',
      })!;

      expect(link.notificationId, 32);
      expect(link.module, NotificationLink.moduleEprocurement);
      expect(link.type, 'approval_needed');
      expect(link.refId, 9);
      expect(link.isApprover, isTrue);
      expect(link.filter, 'pending_dgm');
    });

    test('null untuk pesan tanpa module (mis. uji dari Firebase console)', () {
      expect(NotificationLink.fromData({'title': 'Test'}), isNull);
    });

    test('audience kosong dianggap requester, filter kosong jadi null', () {
      final link = NotificationLink.fromData({
        'module': 'it_request',
        'filter': '',
      })!;

      expect(link.audience, 'requester');
      expect(link.filter, isNull);
      expect(link.notificationId, isNull);
    });
  });

  group('NotificationRoutes.screenFor', () {
    NotificationLink link(String module, String audience, {String type = ''}) =>
        NotificationLink(
          module: module,
          type: type,
          audience: audience,
          filter: 'pending_hod',
        );

    test(
        'IT Request: approver ke tab Approve, handler ke List, pemohon ke Form',
        () {
      ItRequestTab tabFor(String audience) =>
          (NotificationRoutes.screenFor(link('it_request', audience))
                  as ItRequestScreen)
              .initialTab;

      expect(tabFor('approver'), ItRequestTab.approve);
      expect(tabFor('handler'), ItRequestTab.list);
      expect(tabFor('requester'), ItRequestTab.form);
    });

    test('EST Work Order: approver ke tab Approve HOD', () {
      final screen = NotificationRoutes.screenFor(
        link('est_work_order', 'approver'),
      ) as EstRequestScreen;

      expect(screen.initialTabIndex, 1);
    });

    test('Indent Vehicle: HOD, admin driver, dan driver ke tab masing-masing',
        () {
      IndentTab tabFor(String audience, String type) =>
          (NotificationRoutes.screenFor(
            link('indent_vehicle', audience, type: type),
          ) as IndentVehicleScreen)
              .initialTab;

      expect(
          tabFor('approver', 'approval_needed'), IndentTab.supervisorApproval);
      expect(tabFor('handler', 'new_task'), IndentTab.pendingAssignment);
      expect(tabFor('handler', 'trip_assigned'), IndentTab.requests);
      expect(tabFor('handler', 'feedback_received'), IndentTab.driverCompleted);
      expect(tabFor('requester', 'approved'), IndentTab.requests);
    });

    test('eProcurement: approver langsung ke chip level-nya', () {
      final approver = NotificationRoutes.screenFor(
        link('eprocurement', 'approver'),
      ) as ProcurementPage;
      final requester = NotificationRoutes.screenFor(
        link('eprocurement', 'requester'),
      ) as ProcurementPage;

      expect(approver.initialStatusCode, 'pending_hod');
      expect(requester.initialStatusCode, isNull);
    });

    test('HSE permit: approver ke tab Approval, requester ke daftar', () {
      final approver = NotificationRoutes.screenFor(
        link('hse_permit', 'approver'),
      ) as HseWorkRequestListScreen;
      final requester = NotificationRoutes.screenFor(
        link('hse_permit', 'requester'),
      ) as HseWorkRequestListScreen;

      expect(approver.initialTabIndex, 1);
      expect(requester.initialTabIndex, 0);
    });

    test('Observation: semua nama modul observation* membuka layar Observation',
        () {
      for (final module in ['observation', 'observation_department']) {
        final screen = NotificationRoutes.screenFor(
          NotificationLink(
            module: module,
            type: 'new_observation',
            audience: 'handler',
            refId: 12,
          ),
        );

        expect(screen, isA<ObservationDeptScreen>(), reason: module);
        expect((screen as ObservationDeptScreen).highlightId, '12');
      }
    });

    test('Leave HRIS: HOD ke Approvals (filter Leave), pemohon ke tab Status',
        () {
      final approver = NotificationRoutes.screenFor(
        link('hris_leave', 'approver', type: 'approval_needed'),
      );
      final requester = NotificationRoutes.screenFor(
        link('hris_leave', 'requester', type: 'approved'),
        role: Role.executive,
      );

      expect(approver, isA<LeaveApprovalScreen>());
      expect((approver as LeaveApprovalScreen).initialCategory,
          LeaveApprovalCategory.leave);
      expect(requester, isA<PengajuanScreen>());
      expect((requester as PengajuanScreen).openStatusTab, isTrue);
      expect(requester.role, Role.executive);
    });

    test(
        'Overtime HRIS: HOD ke Approvals (filter Overtime), pemohon ke tab Status',
        () {
      final approver = NotificationRoutes.screenFor(
        link('hris_overtime', 'approver', type: 'approval_needed'),
      );
      final requester = NotificationRoutes.screenFor(
        link('hris_overtime', 'requester', type: 'rejected'),
      );

      expect((approver as LeaveApprovalScreen).initialCategory,
          LeaveApprovalCategory.overtime);
      expect(requester, isA<OvertimeRequestScreen>());
      expect((requester as OvertimeRequestScreen).openStatusTab, isTrue);
    });

    test('modul tidak dikenal tidak membuka apa-apa', () {
      expect(NotificationRoutes.screenFor(link('hse', 'approver')), isNull);
    });
  });

  test('kategori inbox: observation punya ikon sendiri', () {
    expect(
      NotificationInboxRepository.categoryFor('observation'),
      NotificationCategory.observation,
    );
    expect(
      NotificationInboxRepository.categoryFor('lainnya'),
      NotificationCategory.approval,
    );
  });
}
