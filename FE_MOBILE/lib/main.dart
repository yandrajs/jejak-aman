import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/network/api_client.dart';
import 'core/repositories/auth_repository.dart';
import 'core/repositories/emergency_contact_repository.dart';
import 'core/repositories/hiking_repository.dart';
import 'core/repositories/impl/auth_repository_impl.dart';
import 'core/repositories/impl/hiking_repository_impl.dart';
import 'core/repositories/impl/member_repository_impl.dart';
import 'core/repositories/impl/sos_repository_impl.dart';
import 'core/repositories/member_repository.dart';
import 'core/repositories/sos_repository.dart';
import 'core/routing/app_router.dart';
import 'core/routing/route_names.dart';
import 'core/services/ble_service.dart';
import 'core/services/storage_service.dart';
import 'data/local/jejak_aman_database.dart';
import 'data/local/local_safety_repository.dart';
import 'data/models/safety_models.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'services/notification/notification_service.dart';
import 'services/safety/safety_monitor_service.dart';
import 'services/ble/ble_proximity_service.dart';
import 'services/sync/sync_coordinator.dart';
import 'services/sync/sync_queue_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await StorageService.init();
  final database = await JejakAmanDatabase.open();
  final apiClient = ApiClient(storage: storage);
  final localSafety = LocalSafetyRepository(database);
  final emergencyContacts = EmergencyContactRepository(localSafety, apiClient);
  final syncQueue = SyncQueueService(database, apiClient);
  await SyncCoordinator(syncQueue).start();
  final bleService = BleService()..init();
  final notificationService = PlatformNotificationService();

  final memberRepository = MemberRepositoryImpl(apiClient);
  final safetyMonitor = SafetyMonitorService(
    notifications: notificationService,
    localSafety: localSafety,
    ble: BleProximityService.create(realBle: bleService),
    bleService: bleService,
    memberRepository: memberRepository,
    storage: storage,
  );

  final authRepository = AuthRepositoryImpl(apiClient, storage);
  final hikingRepository = HikingRepositoryImpl(apiClient);
  final sosRepository = SosRepositoryImpl(apiClient);

  final authProvider = AuthProvider(authRepository, storage);
  await authProvider.loadCachedUser();
  safetyMonitor.localUserId = authProvider.user?.id.toString();
  await safetyMonitor.restoreActiveSession();
  await safetyMonitor.restoreActiveGroup();

  final router = createAppRouter(storage);

  runApp(
    JejakAmanApp(
      authProvider: authProvider,
      apiClient: apiClient,
      bleService: bleService,
      authRepository: authRepository,
      hikingRepository: hikingRepository,
      memberRepository: memberRepository,
      sosRepository: sosRepository,
      safetyMonitor: safetyMonitor,
      notificationService: notificationService,
      database: database,
      localSafety: localSafety,
      emergencyContacts: emergencyContacts,
      syncQueue: syncQueue,
      router: router,
    ),
  );
  if (safetyMonitor.isSessionActive) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      router.go(
        safetyMonitor.mode == HikingMode.group
            ? RouteNames.groupDashboard
            : RouteNames.soloDashboard,
      );
    });
  }
}

class JejakAmanApp extends StatelessWidget {
  const JejakAmanApp({
    super.key,
    required this.authProvider,
    required this.apiClient,
    required this.bleService,
    required this.authRepository,
    required this.hikingRepository,
    required this.memberRepository,
    required this.sosRepository,
    required this.router,
    required this.safetyMonitor,
    required this.notificationService,
    required this.database,
    required this.localSafety,
    required this.emergencyContacts,
    required this.syncQueue,
  });

  final AuthProvider authProvider;
  final ApiClient apiClient;
  final BleService bleService;
  final AuthRepository authRepository;
  final HikingRepository hikingRepository;
  final MemberRepository memberRepository;
  final SosRepository sosRepository;
  final GoRouter router;
  final SafetyMonitorService safetyMonitor;
  final NotificationService notificationService;
  final JejakAmanDatabase database;
  final LocalSafetyRepository localSafety;
  final EmergencyContactRepository emergencyContacts;
  final SyncQueueService syncQueue;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        Provider<BleService>.value(value: bleService),
        Provider<AuthRepository>.value(value: authRepository),
        Provider<ApiClient>.value(value: apiClient),
        Provider<HikingRepository>.value(value: hikingRepository),
        Provider<MemberRepository>.value(value: memberRepository),
        Provider<SosRepository>.value(value: sosRepository),
        ChangeNotifierProvider.value(value: safetyMonitor),
        Provider<NotificationService>.value(value: notificationService),
        Provider<JejakAmanDatabase>.value(value: database),
        Provider<LocalSafetyRepository>.value(value: localSafety),
        Provider<EmergencyContactRepository>.value(value: emergencyContacts),
        Provider<SyncQueueService>.value(value: syncQueue),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'JejakAman',
        theme: AppTheme.light,
        routerConfig: router,
      ),
    );
  }
}
