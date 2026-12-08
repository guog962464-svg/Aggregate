import 'models.dart';

abstract interface class RuntimePort {
  bool get isPreview;
  RuntimeFeatures get features;
  List<String> get startupNotices;
  Future<UserPreferences> loadPreferences();
  Future<void> savePreferences(UserPreferences preferences);
  Future<void> clearActivity();
  Future<List<Connection>> listConnections();
  Future<Connection> addConnection(ConnectionSpec spec);
  Future<void> removeConnection(ConnectionId id);
  Future<void> moveConnection(ConnectionId id, int offset);
  Future<Connection> refreshConnection(ConnectionId id);
  Future<JsonMap?> loadActionManifest(ConnectionId id);
  Future<JsonMap> readActionManifestFile(String path);
  Future<void> saveActionManifest(ConnectionId id, JsonMap manifest);
  Future<void> exportActionManifest(
    ConnectionId id,
    JsonMap manifest,
    String path,
  );
  Future<List<Capability>> searchCapabilities(SearchQuery query);
  Future<RunHandle> invoke(
    CapabilityId id,
    JsonMap arguments, {
    bool permissionGranted = false,
  });
  Stream<RunEvent> watchRun(RunId id);
  Future<List<RunSummary>> listRecentRuns();
  Future<void> cancel(RunId id);
  Future<List<ResultBlock>> readResource(ResourceRef ref);
  Future<List<ResultBlock>> getPrompt(PromptRef ref, JsonMap arguments);
  Future<List<ResultBlock>> previewLocalFile(String path);
  Future<void> revealLocalFile(String path);
  Future<TerminalSession> openTerminal(CliCommand command);
  Stream<String> watchTerminal(TerminalSession session);
  Future<void> writeTerminal(TerminalSession session, String text);
  Future<void> resizeTerminal(TerminalSession session, int columns, int rows);
  Future<void> interruptTerminal(TerminalSession session);
  Future<void> closeTerminal(TerminalSession session);
}

/// Resolves a live run handle to its activity record without starting a run.
abstract interface class RunActivityLookupPort {
  Future<RunSummary?> lookupRunActivity(RunId id);
}

/// Lets a runtime declare which actions can open an interactive terminal
/// without changing their persistent capability IDs.
abstract interface class TerminalCapabilityPort {
  bool canOpenTerminal(CapabilityId id);
}

/// Optional, platform-neutral capability for managing npm packages in the
/// runtime that owns a connection. Implementations keep installation paths,
/// registry configuration, and process handles private to that runtime.
/// They must validate [NpmPackageSpec] before starting side effects.
///
/// This is intentionally separate from [RuntimePort]: existing adapters do
/// not claim npm support, and UI can expose package management only when a
/// runtime object implements this interface.
abstract interface class LocalNpmPackagePort {
  /// Whether this runtime build currently has the npm worker packaged.
  Future<bool> isLocalNpmPackageManagementAvailable();
  Future<List<InstalledNpmPackage>> listInstalledNpmPackages();

  /// Returns saved local connections that currently depend on [id]. A runtime
  /// must recheck references atomically when removing a package.
  Future<List<NpmPackageConnectionReference>> listNpmPackageConnections(
    NpmPackageId id,
  );
  Future<NpmPackageOperationId> installNpmPackage(NpmPackageSpec spec);
  Future<NpmPackageOperationId> removeNpmPackage(NpmPackageId id);
  Stream<NpmPackageOperationEvent> watchNpmPackageOperation(
    NpmPackageOperationId id,
  );
  Future<void> cancelNpmPackageOperation(NpmPackageOperationId id);
}

/// An explicit retry for file cleanup after a recorded successful removal.
final class NpmPendingCleanup {
  const NpmPendingCleanup({required this.operationId, required this.packageId});
  final NpmPackageOperationId operationId;
  final NpmPackageId packageId;
}

abstract interface class LocalNpmCleanupPort {
  Future<List<NpmPendingCleanup>> listPendingNpmCleanups();

  /// Call only after the user confirms the specific ID to clean.
  Future<void> retryNpmCleanup(NpmPackageOperationId operationId);

  /// Requests cancellation without claiming the cleanup has stopped.
  Future<void> cancelNpmCleanup(NpmPackageOperationId operationId);
}

/// Optional signal for shells that need to reload catalogs after an external
/// runtime changes, such as a paired remote host connecting or disconnecting.
abstract interface class RuntimeChangeSource {
  Stream<void> get changes;
}

/// Optional labels for opaque or source-qualified IDs shown in activity views.
abstract interface class RuntimePresentationPort {
  String? capabilityDisplayName(CapabilityId capability);
  String? connectionDisplayName(ConnectionId connection);
}

abstract interface class McpClientPort<Session> {
  Future<Session> connect(Connection connection);
  Future<List<Capability>> listTools(Session session);
  Future<List<ResultBlock>> callTool(
    Session session,
    String name,
    JsonMap arguments,
  );
  Future<List<Capability>> listResources(Session session);
  Future<List<ResultBlock>> readResource(Session session, Uri uri);
  Future<List<Capability>> listPrompts(Session session);
  Future<List<ResultBlock>> getPrompt(
    Session session,
    String name,
    JsonMap arguments,
  );
  Future<void> close(Session session);
}
