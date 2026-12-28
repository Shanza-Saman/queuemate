// Implements the domain's PatientRepository using SQLite.
// (Uploading to Firebase is done later by the SyncService.)
import 'package:queuemate/core/services/device_prefix_service.dart';
import 'package:queuemate/features/patients/data/datasources/patient_local_datasource.dart';
import 'package:queuemate/features/patients/domain/entities/patient.dart';
import 'package:queuemate/features/patients/domain/repositories/patient_repository.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class PatientRepositoryImpl implements PatientRepository {
  PatientRepositoryImpl(this._local, this._prefixService);
  final PatientLocalDataSource _local;
  final DevicePrefixService _prefixService;

  @override
  Future<QueueEntry> registerPatient({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
  }) async {
    final prefix = await _prefixService.requirePrefix();
    return _local.registerWithToken(
      name: name,
      age: age,
      gender: gender,
      contact: contact,
      reason: reason,
      prefix: prefix,
    );
  }

  @override
  Future<Patient?> getPatient(String id) => _local.getById(id);
}
