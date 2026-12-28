// Use case: load one patient by id.
import 'package:queuemate/features/patients/domain/entities/patient.dart';
import 'package:queuemate/features/patients/domain/repositories/patient_repository.dart';

class GetPatient {
  GetPatient(this._repository);
  final PatientRepository _repository;
  Future<Patient?> call(String id) => _repository.getPatient(id);
}
