// The single place that decides which copy of a record wins.
//   1. A COMPLETED visit is final: older data can never reopen it.
//   2. Otherwise the copy with the newer `updatedAt` wins (last-write-wins).
//   3. On a tie the local copy is kept.
class ConflictResolver {
  static const _terminal = 'completed';

  static bool remoteWins({
    required DateTime localUpdatedAt,
    required DateTime remoteUpdatedAt,
    String? localStatus,
    String? remoteStatus,
  }) {
    if (localStatus != null && remoteStatus != null) {
      if (remoteStatus == _terminal && localStatus != _terminal) return true;
      if (localStatus == _terminal && remoteStatus != _terminal) return false;
    }
    return remoteUpdatedAt.isAfter(localUpdatedAt);
  }
}
