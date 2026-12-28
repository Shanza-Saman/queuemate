// Data model: QueueEntry <-> SQLite map <-> Firestore map.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:queuemate/core/constants/sync_status.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class QueueEntryModel extends QueueEntry {
  const QueueEntryModel({
    required super.id,
    required super.patientId,
    required super.patientName,
    required super.tokenNumber,
    required super.queueDate,
    required super.status,
    required super.registeredAt,
    required super.queuedAt,
    super.calledAt,
    super.startedAt,
    super.completedAt,
    required super.updatedAt,
    required super.syncStatus,
  });

  factory QueueEntryModel.fromEntity(QueueEntry e) => QueueEntryModel(
        id: e.id,
        patientId: e.patientId,
        patientName: e.patientName,
        tokenNumber: e.tokenNumber,
        queueDate: e.queueDate,
        status: e.status,
        registeredAt: e.registeredAt,
        queuedAt: e.queuedAt,
        calledAt: e.calledAt,
        startedAt: e.startedAt,
        completedAt: e.completedAt,
        updatedAt: e.updatedAt,
        syncStatus: e.syncStatus,
      );

  static DateTime? _d(Object? v) => v == null ? null : DateTime.parse(v as String);
  static String? _s(DateTime? d) => d?.toUtc().toIso8601String();

  factory QueueEntryModel.fromMap(Map<String, Object?> m) => QueueEntryModel(
        id: m['id'] as String,
        patientId: m['patientId'] as String,
        patientName: m['patientName'] as String,
        tokenNumber: m['tokenNumber'] as String,
        queueDate: m['queueDate'] as String,
        status: QueueStatus.fromName(m['status'] as String?),
        registeredAt: DateTime.parse(m['registeredAt'] as String),
        queuedAt: DateTime.parse(m['queuedAt'] as String),
        calledAt: _d(m['calledAt']),
        startedAt: _d(m['startedAt']),
        completedAt: _d(m['completedAt']),
        updatedAt: DateTime.parse(m['updatedAt'] as String),
        syncStatus: SyncStatus.fromName(m['syncStatus'] as String?),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'patientId': patientId,
        'patientName': patientName,
        'tokenNumber': tokenNumber,
        'queueDate': queueDate,
        'status': status.name,
        'registeredAt': _s(registeredAt),
        'queuedAt': _s(queuedAt),
        'calledAt': _s(calledAt),
        'startedAt': _s(startedAt),
        'completedAt': _s(completedAt),
        'updatedAt': _s(updatedAt),
        'syncStatus': syncStatus.name,
      };

  Map<String, dynamic> toFirestore() => {
        ...toMap()..remove('syncStatus'),
        'serverUpdatedAt': FieldValue.serverTimestamp(),
      };

  factory QueueEntryModel.fromFirestore(Map<String, dynamic> d) =>
      QueueEntryModel.fromMap({...d, 'syncStatus': SyncStatus.synced.name});
}
