// Dependency wiring: creates every object once and hands them to Provider.
// Reading this file shows how the three layers connect:
//   data sources -> repositories (data) -> use cases (domain) -> providers (UI)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:queuemate/core/database/app_settings_dao.dart';
import 'package:queuemate/core/database/database_helper.dart';
import 'package:queuemate/core/database/remote_store.dart';
import 'package:queuemate/core/database/sync_queue_dao.dart';
import 'package:queuemate/core/network/connectivity_service.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/services/device_prefix_service.dart';
import 'package:queuemate/core/services/sync_service.dart';
import 'package:queuemate/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:queuemate/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:queuemate/features/authentication/domain/usecases/auth_usecases.dart';
import 'package:queuemate/features/authentication/presentation/providers/auth_provider.dart';
import 'package:queuemate/features/history/presentation/providers/history_provider.dart';
import 'package:queuemate/features/patients/data/datasources/patient_local_datasource.dart';
import 'package:queuemate/features/patients/data/datasources/patient_remote_datasource.dart';
import 'package:queuemate/features/patients/data/repositories/patient_repository_impl.dart';
import 'package:queuemate/features/patients/domain/usecases/get_patient.dart';
import 'package:queuemate/features/patients/domain/usecases/register_patient.dart';
import 'package:queuemate/features/patients/presentation/providers/patient_provider.dart';
import 'package:queuemate/features/queue/data/datasources/queue_local_datasource.dart';
import 'package:queuemate/features/queue/data/datasources/queue_remote_datasource.dart';
import 'package:queuemate/features/queue/data/repositories/queue_repository_impl.dart';
import 'package:queuemate/features/queue/domain/usecases/queue_usecases.dart';
import 'package:queuemate/features/queue/presentation/providers/queue_provider.dart';
import 'package:queuemate/features/settings/data/datasources/clinic_remote_datasource.dart';
import 'package:queuemate/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:queuemate/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:queuemate/features/settings/domain/usecases/settings_usecases.dart';
import 'package:queuemate/features/settings/presentation/providers/settings_provider.dart';

List<SingleChildWidget> buildProviders() {
  // ---- core
  final changes = DataChangeNotifier();
  final db = DatabaseHelper.instance;
  final settingsDao = AppSettingsDao(db);
  final syncDao = SyncQueueDao(db);
  final connectivity = ConnectivityService();
  final firestore = FirebaseFirestore.instance;
  final remoteStore = RemoteStore(firestore);
  final prefixService = DevicePrefixService(settingsDao: settingsDao);

  // ---- data sources
  final patientLocal = PatientLocalDataSource(db, changes);
  final queueLocal = QueueLocalDataSource(db, changes);
  final settingsLocal = SettingsLocalDataSource(db, settingsDao, changes);
  final patientRemote = PatientRemoteDataSource(remoteStore);
  final queueRemote = QueueRemoteDataSource(remoteStore);
  final clinicRemote = ClinicRemoteDataSource(firestore);
  final authRemote = AuthRemoteDataSource(FirebaseAuth.instance);

  // ---- repositories
  final authRepo = AuthRepositoryImpl(authRemote);
  final patientRepo = PatientRepositoryImpl(patientLocal, prefixService);
  final queueRepo = QueueRepositoryImpl(queueLocal);
  final settingsRepo = SettingsRepositoryImpl(settingsLocal);

  // ---- use cases
  final getQueue = GetQueueForDate(queueRepo);
  final getHistory = GetHistory(queueRepo);
  final getEntry = GetQueueEntry(queueRepo);
  final getPatient = GetPatient(patientRepo);
  final getAverage = GetAverageDuration(settingsRepo);
  final setAverage = SetAverageDuration(settingsRepo);
  final registerPatient = RegisterPatient(patientRepo);

  return [
    Provider<DataChangeNotifier>.value(value: changes),
    Provider<GetQueueForDate>.value(value: getQueue),
    Provider<GetQueueEntry>.value(value: getEntry),
    Provider<GetPatient>.value(value: getPatient),
    Provider<GetAverageDuration>.value(value: getAverage),

    ChangeNotifierProvider<SyncService>(
      create: (_) => SyncService(
        connectivity: connectivity,
        syncQueueDao: syncDao,
        settingsDao: settingsDao,
        patientLocal: patientLocal,
        queueLocal: queueLocal,
        patientRemote: patientRemote,
        queueRemote: queueRemote,
        clinicRemote: clinicRemote,
        prefixService: prefixService,
        changes: changes,
        isSignedIn: () => FirebaseAuth.instance.currentUser != null,
      ),
    ),
    ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(
        signInUseCase: SignIn(authRepo),
        signOutUseCase: SignOut(authRepo),
        getCurrentUser: GetCurrentUser(authRepo),
        watchAuthState: WatchAuthState(authRepo),
      ),
    ),
    ChangeNotifierProvider<QueueProvider>(
      create: (_) => QueueProvider(
        getQueue: getQueue,
        getAverage: getAverage,
        callNextUseCase: CallNextPatient(queueRepo),
        startUseCase: StartConsultation(queueRepo),
        completeUseCase: CompleteConsultation(queueRepo),
        skipUseCase: SkipPatient(queueRepo),
        returnUseCase: ReturnToQueue(queueRepo),
        changes: changes,
      ),
    ),
    ChangeNotifierProvider<PatientProvider>(
        create: (_) => PatientProvider(registerPatient)),
    ChangeNotifierProvider<HistoryProvider>(
        create: (_) => HistoryProvider(getHistory: getHistory, changes: changes)),
    ChangeNotifierProvider<SettingsProvider>(
        create: (_) => SettingsProvider(getAverage: getAverage, setAverage: setAverage)),
  ];
}
