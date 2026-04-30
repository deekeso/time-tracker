/// UI / repository progress while talking to Postgres.
enum SyncProgressPhase { idle, connecting, syncing }

/// Returned after a successful remote sync attempt (connection + schema OK).
class SyncToRemoteResult {
  const SyncToRemoteResult({
    required this.entriesPushed,
    required this.message,
  });

  final int entriesPushed;
  final String message;
}
