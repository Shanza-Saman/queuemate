// Contract that the data layer must fulfil. The domain never knows whether
// data comes from SQLite or Firebase.
import 'package:queuemate/features/patients/domain/entities/patient.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

abstract class PatientRepository {
  /// Saves the patient, creates a unique token and adds a waiting queue entry
  /// in one atomic step. Works offline.
  Future<QueueEntry> registerPatient({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
  });

  Future<Patient?> getPatient(String id);
}
