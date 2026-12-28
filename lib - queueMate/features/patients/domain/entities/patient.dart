// Domain entity: a registered patient. Pure Dart, no database code.
import 'package:queuemate/core/constants/sync_status.dart';

class Patient {
  final String id; // UUID
  final String name;
  final int age;
  final String gender;
  final String? contact;
  final String? reason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  const Patient({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    this.contact,
    this.reason,
    required this.createdAt,
    required this.updatedAt,
    required this.syncStatus,
  });
}
