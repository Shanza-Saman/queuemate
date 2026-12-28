// Data model: converts Patient <-> SQLite map <-> Firestore map.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:queuemate/core/constants/sync_status.dart';
import 'package:queuemate/features/patients/domain/entities/patient.dart';

class PatientModel extends Patient {
  const PatientModel({
    required super.id,
    required super.name,
    required super.age,
    required super.gender,
    super.contact,
    super.reason,
    required super.createdAt,
    required super.updatedAt,
    required super.syncStatus,
  });

  factory PatientModel.fromMap(Map<String, Object?> m) => PatientModel(
        id: m['id'] as String,
        name: m['name'] as String,
        age: m['age'] as int,
        gender: m['gender'] as String,
        contact: m['contact'] as String?,
        reason: m['reason'] as String?,
        createdAt: DateTime.parse(m['createdAt'] as String),
        updatedAt: DateTime.parse(m['updatedAt'] as String),
        syncStatus: SyncStatus.fromName(m['syncStatus'] as String?),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'contact': contact,
        'reason': reason,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'syncStatus': syncStatus.name,
      };

  /// Document sent to Firestore. serverUpdatedAt is filled in by the server.
  Map<String, dynamic> toFirestore() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'contact': contact,
        'reason': reason,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'serverUpdatedAt': FieldValue.serverTimestamp(),
      };

  factory PatientModel.fromFirestore(Map<String, dynamic> d) => PatientModel(
        id: d['id'] as String,
        name: d['name'] as String,
        age: (d['age'] as num).toInt(),
        gender: d['gender'] as String,
        contact: d['contact'] as String?,
        reason: d['reason'] as String?,
        createdAt: DateTime.parse(d['createdAt'] as String),
        updatedAt: DateTime.parse(d['updatedAt'] as String),
        syncStatus: SyncStatus.synced,
      );
}
