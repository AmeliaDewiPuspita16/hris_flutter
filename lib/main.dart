import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// Delegate Material/Cupertino diambil dari material_ui / cupertino_ui
// (pasangan MaterialApp yang dipakai); dari sini cukup yang widgets.
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'core/network/api_client.dart';
import 'core/notifications/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'core/widgets/screen_capture_guard.dart';
import 'features/absensi/data/absensi_repository.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/session_storage.dart';
import 'features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth/auth_event.dart';
import 'features/auth/presentation/widgets/auth_gate.dart';
import 'features/home/data/announcement_repository.dart';
import 'features/home/data/approvals_waiting_repository.dart';
import 'features/leave_approval/data/leave_approval_repository.dart';
import 'features/menu_portal/data_app/est_project_monitoring/data/est_project_repository.dart';
import 'features/menu_portal/data_app/indent_vehicle/data/indent_vehicle_repository.dart';
import 'features/menu_portal/data_app/observation_department/data/observation_repository.dart';
import 'features/menu_portal/onlineapps/hse_work_request/data/hse_work_request_repository.dart';
import 'features/menu_portal/onlineapps/procurement/data/procurement_repository.dart';
import 'features/menu_portal/onlineapps/work_order/est_request/data/est_request_repository.dart';
import 'features/menu_portal/onlineapps/work_order/it_request/data/it_request_repository.dart';
import 'features/menu_portal/onlineapps/inventory_app/data/inventory_item_request_repository.dart';
import 'features/menu_portal/onlineapps/inventory_app/stock_opname/data/inventory_stock_opname_repository.dart';
import 'features/menu_portal/onlineapps/meter_reading/data/meter_reading_repository.dart';
import 'features/notifikasi/data/device_token_repository.dart';
import 'features/notifikasi/data/notification_inbox_repository.dart';
import 'features/leave_permission/data/leave_permission_repository.dart';
import 'features/overtime_request/data/overtime_repository.dart';
import 'features/pengajuan/data/pengajuan_repository.dart';
import 'features/profil/data/profil_repository.dart';
import 'features/shared/data/department_repository.dart';
import 'features/menu_portal/record/ims_document/master_document_file/data/master_document_repository.dart';
import 'firebase_options.dart';
import 'features/weather/data/weather_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Wajib diinisialisasi sebelum runApp() supaya plugin Firebase lain
  // (messaging, analytics, dll.) bisa dipakai di seluruh app.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Didaftarkan sebelum runApp() supaya pesan FCM yang datang saat app
  // di-background/terminated tetap tertangani. Harus merujuk top-level
  // function (lih. notification_service.dart), bukan closure/method.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // Wajib dipanggil sebelum runApp() supaya package:intl (dipakai internal
  // oleh Material DatePicker & month_picker_dialog) punya data locale
  // Inggris. Tanpa ini -> LocaleDataException.
  await initializeDateFormatting('en_US');

  // Satu ApiClient dipakai bersama oleh semua repository, supaya token yang
  // dipasang AuthRepository setelah login otomatis ikut terpakai saat
  // DepartmentRepository (dan repository lain nanti) memanggil endpoint
  // yang perlu Authorization header.
  final apiClient = ApiClient();

  // Satu instance: AuthRepository memakainya untuk mendaftarkan FCM token
  // ke server (login, buka app, token dirotasi) dan mencabutnya saat logout.
  final notificationService = NotificationService();

  // Mode terang/gelap dibaca dulu supaya frame pertama sudah benar.
  final themeCubit = await ThemeCubit.load();

  // Sisa proteksi kalau sesi sebelumnya mati saat dokumen IMS sedang dibuka.
  // Tidak di-await: panggilan plugin tidak boleh menahan splash screen.
  unawaited(ScreenCaptureGuard.clearLeftoverProtection());

  runApp(
    MyApp(
      themeCubit: themeCubit,
      authRepository: AuthRepository(
        apiClient: apiClient,
        storage: SecureSessionStorage(),
        deviceTokens: DeviceTokenRepository(apiClient: apiClient),
        fcmToken: notificationService.getToken,
        fcmTokenRefreshes: notificationService.onTokenRefresh,
      ),
      departmentRepository: DepartmentRepository(apiClient: apiClient),
      announcementRepository: AnnouncementRepository(apiClient: apiClient),
      procurementRepository: ProcurementRepository(apiClient: apiClient),
      itRequestRepository: ItRequestRepository(apiClient: apiClient),
      estRequestRepository: EstRequestRepository(apiClient: apiClient),
      indentVehicleRepository: IndentVehicleRepository(apiClient: apiClient),
      observationRepository: ObservationRepository(apiClient: apiClient),
      estProjectRepository: EstProjectRepository(apiClient: apiClient),
      profilRepository: ProfilRepository(apiClient: apiClient),
      absensiRepository: AbsensiRepository(apiClient: apiClient),
      pengajuanRepository: PengajuanRepository(apiClient: apiClient),
      overtimeRepository: OvertimeRepository(apiClient: apiClient),
      // Data contoh di memori; beri apiClient setelah API-nya siap.
      leavePermissionRepository: LeavePermissionRepository(),
      approvalsWaitingRepository:
          ApprovalsWaitingRepository(apiClient: apiClient),
      leaveApprovalRepository: LeaveApprovalRepository(apiClient: apiClient),
      notificationInboxRepository:
          NotificationInboxRepository(apiClient: apiClient),
      masterDocumentRepository: MasterDocumentRepository(apiClient: apiClient),
      hseWorkRequestRepository: HseWorkRequestRepository(apiClient: apiClient),
      inventoryItemRequestRepository:
          InventoryItemRequestRepository(apiClient: apiClient),
      inventoryStockOpnameRepository:
          InventoryStockOpnameRepository(apiClient: apiClient),
      meterReadingRepository: MeterReadingRepository(apiClient: apiClient),
      weatherRepository: WeatherRepository(apiClient: apiClient),
    ),
  );

  // Dipanggil setelah runApp(), bukan di-await di sini, supaya first frame
  // tetap tampil walau Future-nya menggantung. Di Chrome (flutter run -d
  // chrome), window tidak otomatis fokus, dan Notification.requestPermission()
  // browser bisa tidak pernah resolve kalau tab-nya tidak fokus -- kalau ini
  // di-await sebelum runApp(), seluruh app macet di splash screen.
  unawaited(notificationService.init());
}

class MyApp extends StatelessWidget {
  MyApp({
    super.key,
    required this.authRepository,
    ThemeCubit? themeCubit,
    DepartmentRepository? departmentRepository,
    AnnouncementRepository? announcementRepository,
    ProcurementRepository? procurementRepository,
    ItRequestRepository? itRequestRepository,
    EstRequestRepository? estRequestRepository,
    IndentVehicleRepository? indentVehicleRepository,
    ObservationRepository? observationRepository,
    EstProjectRepository? estProjectRepository,
    ProfilRepository? profilRepository,
    AbsensiRepository? absensiRepository,
    PengajuanRepository? pengajuanRepository,
    OvertimeRepository? overtimeRepository,
    LeavePermissionRepository? leavePermissionRepository,
    ApprovalsWaitingRepository? approvalsWaitingRepository,
    LeaveApprovalRepository? leaveApprovalRepository,
    NotificationInboxRepository? notificationInboxRepository,
    MasterDocumentRepository? masterDocumentRepository,
    HseWorkRequestRepository? hseWorkRequestRepository,
    InventoryItemRequestRepository? inventoryItemRequestRepository,
    InventoryStockOpnameRepository? inventoryStockOpnameRepository,
    MeterReadingRepository? meterReadingRepository,
    WeatherRepository? weatherRepository,
  })  : themeCubit = themeCubit ?? ThemeCubit(),
        departmentRepository = departmentRepository ??
            DepartmentRepository(apiClient: ApiClient()),
        announcementRepository = announcementRepository ??
            AnnouncementRepository(apiClient: ApiClient()),
        procurementRepository = procurementRepository ??
            ProcurementRepository(apiClient: ApiClient()),
        itRequestRepository =
            itRequestRepository ?? ItRequestRepository(apiClient: ApiClient()),
        estRequestRepository = estRequestRepository ??
            EstRequestRepository(apiClient: ApiClient()),
        indentVehicleRepository = indentVehicleRepository ??
            IndentVehicleRepository(apiClient: ApiClient()),
        observationRepository = observationRepository ??
            ObservationRepository(apiClient: ApiClient()),
        estProjectRepository = estProjectRepository ??
            EstProjectRepository(apiClient: ApiClient()),
        profilRepository =
            profilRepository ?? ProfilRepository(apiClient: ApiClient()),
        absensiRepository =
            absensiRepository ?? AbsensiRepository(apiClient: ApiClient()),
        pengajuanRepository =
            pengajuanRepository ?? PengajuanRepository(apiClient: ApiClient()),
        overtimeRepository =
            overtimeRepository ?? OvertimeRepository(apiClient: ApiClient()),
        leavePermissionRepository =
            leavePermissionRepository ?? LeavePermissionRepository(),
        approvalsWaitingRepository = approvalsWaitingRepository ??
            ApprovalsWaitingRepository(apiClient: ApiClient()),
        leaveApprovalRepository = leaveApprovalRepository ??
            LeaveApprovalRepository(apiClient: ApiClient()),
        notificationInboxRepository = notificationInboxRepository ??
            NotificationInboxRepository(apiClient: ApiClient()),
        masterDocumentRepository = masterDocumentRepository ??
            MasterDocumentRepository(apiClient: ApiClient()),
        hseWorkRequestRepository = hseWorkRequestRepository ??
            HseWorkRequestRepository(apiClient: ApiClient()),
        inventoryItemRequestRepository = inventoryItemRequestRepository ??
            InventoryItemRequestRepository(apiClient: ApiClient()),
        inventoryStockOpnameRepository = inventoryStockOpnameRepository ??
            InventoryStockOpnameRepository(apiClient: ApiClient()),
        meterReadingRepository = meterReadingRepository ??
            MeterReadingRepository(apiClient: ApiClient()),
        weatherRepository =
            weatherRepository ?? WeatherRepository(apiClient: ApiClient());

  final AuthRepository authRepository;
  final ThemeCubit themeCubit;
  final DepartmentRepository departmentRepository;
  final AnnouncementRepository announcementRepository;
  final ProcurementRepository procurementRepository;
  final ItRequestRepository itRequestRepository;
  final EstRequestRepository estRequestRepository;
  final IndentVehicleRepository indentVehicleRepository;
  final ObservationRepository observationRepository;
  final EstProjectRepository estProjectRepository;
  final ProfilRepository profilRepository;
  final AbsensiRepository absensiRepository;
  final PengajuanRepository pengajuanRepository;
  final OvertimeRepository overtimeRepository;
  final LeavePermissionRepository leavePermissionRepository;
  final ApprovalsWaitingRepository approvalsWaitingRepository;
  final LeaveApprovalRepository leaveApprovalRepository;
  final NotificationInboxRepository notificationInboxRepository;
  final MasterDocumentRepository masterDocumentRepository;
  final HseWorkRequestRepository hseWorkRequestRepository;
  final InventoryItemRequestRepository inventoryItemRequestRepository;
  final InventoryStockOpnameRepository inventoryStockOpnameRepository;
  final MeterReadingRepository meterReadingRepository;
  final WeatherRepository weatherRepository;

  @override
  Widget build(BuildContext context) {
    // Repository disediakan ke seluruh pohon widget supaya LoginScreen bisa
    // membuat LoginBloc-nya sendiri saat layar itu dibuka, dan supaya layar
    // atau sheet manapun (mis. form pengumuman) bisa mengambil
    // DepartmentRepository lewat context tanpa perlu diteruskan manual.
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: authRepository),
        RepositoryProvider.value(value: departmentRepository),
        RepositoryProvider.value(value: announcementRepository),
        RepositoryProvider.value(value: procurementRepository),
        RepositoryProvider.value(value: itRequestRepository),
        RepositoryProvider.value(value: estRequestRepository),
        RepositoryProvider.value(value: indentVehicleRepository),
        RepositoryProvider.value(value: observationRepository),
        RepositoryProvider.value(value: estProjectRepository),
        RepositoryProvider.value(value: profilRepository),
        RepositoryProvider.value(value: absensiRepository),
        RepositoryProvider.value(value: pengajuanRepository),
        RepositoryProvider.value(value: overtimeRepository),
        RepositoryProvider.value(value: leavePermissionRepository),
        RepositoryProvider.value(value: approvalsWaitingRepository),
        RepositoryProvider.value(value: leaveApprovalRepository),
        RepositoryProvider.value(value: notificationInboxRepository),
        RepositoryProvider.value(value: masterDocumentRepository),
        RepositoryProvider.value(value: hseWorkRequestRepository),
        RepositoryProvider.value(value: inventoryItemRequestRepository),
        RepositoryProvider.value(value: inventoryStockOpnameRepository),
        RepositoryProvider.value(value: meterReadingRepository),
        RepositoryProvider.value(value: weatherRepository),
      ],
      child: BlocProvider.value(
        value: themeCubit,
        child: BlocProvider(
          create: (_) =>
              AuthBloc(repository: authRepository)..add(const AuthStarted()),
          child: BlocConsumer<ThemeCubit, ThemeMode>(
            // AppColors dibaca lewat getter global, jadi setelah mode berganti
            // seluruh pohon widget perlu dibangun ulang (state & navigasi
            // tetap utuh).
            listener: (context, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) rebuildAllChildren(context);
              });
            },
            builder: (context, mode) => MaterialApp(
              title: 'BIIE Portal',
              debugShowCheckedModeBanner: false,
              locale: const Locale('en'),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: const AuthGate(),
            ),
          ),
        ),
      ),
    );
  }
}
