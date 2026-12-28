// Use case: register a walk-in patient. Validates, then asks the repository.
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/patients/domain/repositories/patient_repository.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class RegisterPatient {
  RegisterPatient(this._repository);
  final PatientRepository _repository;

  Future<QueueEntry> call({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
  }) {
    if (name.trim().length < 2) {
      throw const ValidationException('Please enter the patient name.');
    }
    if (age < 0 || age > 120) {
      throw const ValidationException('Age must be between 0 and 120.');
    }
    if (!AppConstants.genders.contains(gender)) {
      throw const ValidationException('Please select a gender.');
    }
    return _repository.registerPatient(
      name: name.trim(),
      age: age,
      gender: gender,
      contact: contact,
      reason: reason,
    );
  }
}
