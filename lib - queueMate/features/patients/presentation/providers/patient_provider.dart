// UI state for the Add Patient form.
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/patients/domain/usecases/register_patient.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class PatientProvider extends ChangeNotifier {
  PatientProvider(this._registerPatient);
  final RegisterPatient _registerPatient;

  bool isSaving = false;
  String? error;

  /// Returns the new queue entry (with its token) or null on failure.
  Future<QueueEntry?> register({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
  }) async {
    isSaving = true;
    error = null;
    notifyListeners();
    try {
      return await _registerPatient(
          name: name, age: age, gender: gender, contact: contact, reason: reason);
    } on AppException catch (e) {
      error = e.message;
      return null;
    } catch (_) {
      error = 'Could not save the patient. Please try again.';
      return null;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }
}
