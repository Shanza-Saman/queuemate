// =====================================================================
// DOMAIN LAYER (pure Dart: no Flutter widgets, no Firebase, no SQLite)
// Contains: entities, status rules, queue/wait-time logic, token format,
// conflict rule, validators and formatting helpers.
// Used by: data layer (to build/read objects) and presentation layer.
// =====================================================================
import 'package:intl/intl.dart';

// ---------------------------- constants ------------------------------
const kDefaultAvg = 10;
const kMinAvg = 1;
const kMaxAvg = 60;
const kGenders = ['Male', 'Female', 'Other'];
const kTimeout = Duration(seconds: 12); // every network call uses this
const kPending = 'pending'; // changed locally, not uploaded yet
const kSynced = 'synced'; // same as the server copy
const kFailed = 'failed'; // last upload failed, will retry
const kEstimateNote =
    'Waiting times are estimates based on the average consultation duration. '
    'They are not guaranteed consultation times.';

/// Error whose message is safe to show to the user.
class AppException implements Exception {
  final String message;
  const AppException(this.message);
  @override
  String toString() => message;
}

enum QueueStatus {
  waiting,
  called,
  inConsultation,
  completed,
  skipped;

  static QueueStatus from(String? n) => QueueStatus.values
      .firstWhere((e) => e.name == n, orElse: () => QueueStatus.waiting);

  String get label {
    switch (this) {
      case QueueStatus.waiting:
        return 'Waiting';
      case QueueStatus.called:
        return 'Called';
      case QueueStatus.inConsultation:
        return 'In Consultation';
      case QueueStatus.completed:
        return 'Completed';
      case QueueStatus.skipped:
        return 'Skipped';
    }
  }
}

DateTime? _dt(Object? v) => v == null ? null : DateTime.parse(v as String);
String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

// ----------------------------- entities ------------------------------
class Patient {
  final String id; // UUID
  final String name, gender;
  final int age;
  final String? contact, reason;
  final DateTime createdAt, updatedAt;
  final String syncStatus;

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

  /// Same map is used for SQLite and (minus syncStatus) for Firestore.
  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'contact': contact,
        'reason': reason,
        'createdAt': _iso(createdAt),
        'updatedAt': _iso(updatedAt),
        'syncStatus': syncStatus,
      };

  factory Patient.fromMap(Map<String, dynamic> m, {String? sync}) => Patient(
        id: m['id'] as String,
        name: m['name'] as String,
        age: (m['age'] as num).toInt(),
        gender: m['gender'] as String,
        contact: m['contact'] as String?,
        reason: m['reason'] as String?,
        createdAt: DateTime.parse(m['createdAt'] as String),
        updatedAt: DateTime.parse(m['updatedAt'] as String),
        syncStatus: sync ?? (m['syncStatus'] as String? ?? kPending),
      );
}

/// One visit in the queue. There is NO stored queue position: it is always
/// calculated (see Rules.position), so it can never be stale or duplicated.
class QueueEntry {
  final String id; // UUID = real identity
  final String patientId, patientName;
  final String tokenNumber; // label such as A-003
  final String queueDate; // yyyy-MM-dd
  final QueueStatus status;
  final DateTime registeredAt;
  final DateTime queuedAt; // queue ordering time
  final DateTime? calledAt, startedAt, completedAt;
  final DateTime updatedAt;
  final String syncStatus;

  const QueueEntry({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.tokenNumber,
    required this.queueDate,
    required this.status,
    required this.registeredAt,
    required this.queuedAt,
    this.calledAt,
    this.startedAt,
    this.completedAt,
    required this.updatedAt,
    required this.syncStatus,
  });

  /// Copy with a new status and correct timestamps, marked pending.
  QueueEntry withStatus(QueueStatus s, DateTime now) => QueueEntry(
        id: id,
        patientId: patientId,
        patientName: patientName,
        tokenNumber: tokenNumber,
        queueDate: queueDate,
        status: s,
        registeredAt: registeredAt,
        // a skipped patient who returns goes to the BACK of the queue
        queuedAt: s == QueueStatus.waiting ? now : queuedAt,
        calledAt: s == QueueStatus.called ? now : calledAt,
        startedAt: s == QueueStatus.inConsultation ? now : startedAt,
        completedAt: s == QueueStatus.completed ? now : completedAt,
        updatedAt: now,
        syncStatus: kPending,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'patientId': patientId,
        'patientName': patientName,
        'tokenNumber': tokenNumber,
        'queueDate': queueDate,
        'status': status.name,
        'registeredAt': _iso(registeredAt),
        'queuedAt': _iso(queuedAt),
        'calledAt': _iso(calledAt),
        'startedAt': _iso(startedAt),
        'completedAt': _iso(completedAt),
        'updatedAt': _iso(updatedAt),
        'syncStatus': syncStatus,
      };

  factory QueueEntry.fromMap(Map<String, dynamic> m, {String? sync}) =>
      QueueEntry(
        id: m['id'] as String,
        patientId: m['patientId'] as String,
        patientName: m['patientName'] as String,
        tokenNumber: m['tokenNumber'] as String,
        queueDate: m['queueDate'] as String,
        status: QueueStatus.from(m['status'] as String?),
        registeredAt: DateTime.parse(m['registeredAt'] as String),
        queuedAt: DateTime.parse(m['queuedAt'] as String),
        calledAt: _dt(m['calledAt']),
        startedAt: _dt(m['startedAt']),
        completedAt: _dt(m['completedAt']),
        updatedAt: DateTime.parse(m['updatedAt'] as String),
        syncStatus: sync ?? (m['syncStatus'] as String? ?? kPending),
      );
}

// ------------------------- business rules ----------------------------
class Rules {
  // waiting -> called -> inConsultation -> completed
  // waiting/called -> skipped -> waiting
  static const Map<QueueStatus, Set<QueueStatus>> _allowed = {
    QueueStatus.waiting: {QueueStatus.called, QueueStatus.skipped},
    QueueStatus.called: {QueueStatus.inConsultation, QueueStatus.skipped},
    QueueStatus.inConsultation: {QueueStatus.completed},
    QueueStatus.skipped: {QueueStatus.waiting},
    QueueStatus.completed: {},
  };

  static void validateTransition(QueueStatus from, QueueStatus to) {
    if (!_allowed[from]!.contains(to)) {
      throw AppException(
          'A patient who is "${from.label}" cannot be changed to "${to.label}".');
    }
  }

  /// Extra rule: only one consultation at a time (single doctor).
  static void checkChange(
      QueueEntry e, QueueStatus to, List<QueueEntry> dayEntries) {
    validateTransition(e.status, to);
    if (to == QueueStatus.inConsultation &&
        dayEntries.any(
            (x) => x.status == QueueStatus.inConsultation && x.id != e.id)) {
      throw const AppException(
          'Another consultation is in progress. Complete it first.');
    }
  }

  /// "Call Next Patient": first waiting patient in queue order.
  static QueueEntry nextToCall(List<QueueEntry> entries) {
    if (entries.any((e) => e.status == QueueStatus.called)) {
      throw const AppException(
          'A patient has already been called. Start or skip that patient first.');
    }
    final waiting = entries.where((e) => e.status == QueueStatus.waiting).toList()
      ..sort(compare);
    if (waiting.isEmpty) throw const AppException('No patients are waiting.');
    return waiting.first;
  }

  // ---- queue order, position and waiting time -------------------------
  static int compare(QueueEntry a, QueueEntry b) {
    final c = a.queuedAt.compareTo(b.queuedAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  static bool isActive(QueueEntry e) =>
      e.status == QueueStatus.waiting || e.status == QueueStatus.called;

  static List<QueueEntry> active(List<QueueEntry> all) =>
      all.where(isActive).toList()..sort(compare);

  static bool _busy(List<QueueEntry> all) =>
      all.any((e) => e.status == QueueStatus.inConsultation);

  /// 1-based position among active patients, or null.
  static int? position(QueueEntry e, List<QueueEntry> all) {
    final i = active(all).indexWhere((x) => x.id == e.id);
    return i < 0 ? null : i + 1;
  }

  /// Estimated wait = patients ahead x average consultation minutes.
  static int? estimate(QueueEntry e, List<QueueEntry> all, int avg) {
    final pos = position(e, all);
    if (pos == null) return null;
    return ((pos - 1) + (_busy(all) ? 1 : 0)) * avg;
  }

  static int estimateForNew(List<QueueEntry> all, int avg) =>
      (active(all).length + (_busy(all) ? 1 : 0)) * avg;

  // ---- tokens ---------------------------------------------------------
  /// <devicePrefix>-<3-digit daily counter>, e.g. A-001. Different phones
  /// have different prefixes so offline tokens never collide.
  static String token(String prefix, int n) =>
      '$prefix-${n.toString().padLeft(3, '0')}';

  // ---- sync conflict rule ---------------------------------------------
  // 1) a COMPLETED visit is final  2) newer updatedAt wins  3) tie: keep local
  static bool remoteWins({
    required DateTime localUpdatedAt,
    required DateTime remoteUpdatedAt,
    String? localStatus,
    String? remoteStatus,
  }) {
    if (localStatus != null && remoteStatus != null) {
      if (remoteStatus == 'completed' && localStatus != 'completed') return true;
      if (localStatus == 'completed' && remoteStatus != 'completed') return false;
    }
    return remoteUpdatedAt.isAfter(localUpdatedAt);
  }
}

// ---------------------------- validators -----------------------------
class Validators {
  static String? email(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Email is required';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)
        ? null
        : 'Enter a valid email address';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    return v.length < 6 ? 'Password must be at least 6 characters' : null;
  }

  static String? name(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Patient name is required';
    return s.length < 2 ? 'Name is too short' : null;
  }

  static String? age(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if ((v ?? '').trim().isEmpty) return 'Age is required';
    if (n == null) return 'Enter a valid number';
    return (n < 0 || n > 120) ? 'Age must be between 0 and 120' : null;
  }

  static String? optionalPhone(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    final ok = RegExp(r'^[0-9+\-\s()]+$').hasMatch(s) &&
        digits.length >= 7 &&
        digits.length <= 15;
    return ok ? null : 'Enter a valid phone number';
  }
}

// ----------------------------- formatting ----------------------------
class Fmt {
  static String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d.toLocal());
  static String todayKey() => dateKey(DateTime.now());
  static String time(DateTime d) => DateFormat('hh:mm a').format(d.toLocal());
  static String date(DateTime d) => DateFormat('dd MMM yyyy').format(d.toLocal());
  static String dateTime(DateTime d) =>
      DateFormat('dd MMM yyyy, hh:mm a').format(d.toLocal());

  /// 0 -> "Next in line", 25 -> "~25 min", 95 -> "~1 h 35 min"
  static String waitText(int m) {
    if (m <= 0) return 'Next in line';
    if (m < 60) return '~$m min';
    return m % 60 == 0 ? '~${m ~/ 60} h' : '~${m ~/ 60} h ${m % 60} min';
  }
}
