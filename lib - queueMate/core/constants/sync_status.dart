// Sync state stored on every local record.
// pending = changed locally, not yet uploaded
// synced  = identical to the server copy
// failed  = last upload attempt failed (will be retried)
enum SyncStatus {
  pending,
  synced,
  failed;

  static SyncStatus fromName(String? name) => SyncStatus.values.firstWhere(
        (e) => e.name == name,
        orElse: () => SyncStatus.pending,
      );
}
