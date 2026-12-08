package io.github.guog962464.aggregate.nodeprobe;

import io.github.guog962464.aggregate.nodebridge.BuildConfig;

import android.app.Service;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.system.ErrnoException;
import android.system.Os;
import android.system.OsConstants;
import android.system.StructStat;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Message;
import android.os.Messenger;
import android.os.RemoteException;
import android.util.Log;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

public final class NodeProbeService extends Service {
    public static final int RUN = 1;
    public static final int STARTED = 2;
    public static final int RESULT = 3;
    public static final int ERROR = 4;
    public static final int CLOSING = 5;
    public static final int CRASH = 6;
    public static final int EVENT = 7;
    public static final int CANCEL = 8;
    public static final int CAPABILITIES = 9;
    public static final int CAPABILITIES_RESULT = 10;
    private static final String TAG = "A3NodeProbe";
    private static final int MAX_PACKAGE_RESULT_BYTES = 128 * 1024;
    private static final int MAX_PACKAGE_METADATA_BYTES = 128 * 1024;
    private static final int MAX_PACKAGE_CAPABILITY_BYTES = 96 * 1024;
    private static final int MAX_EVENT_BYTES = 64 * 1024;
    private static final int MAX_EVENT_LINES = 256;

    private static native int nativeStart(String entry, String output, int delayMs,
            String events, boolean fail, String requestFilePath);
    private static native String nativeHeaderVersion();

    // The native Node runtime and delayed PID shutdown outlive a bound Service instance.
    // Keep one-shot state process-wide so a recreated Service cannot reset those gates.
    private static final String PROCESS_GENERATION = UUID.randomUUID().toString();
    private static final AtomicBoolean PROCESS_STARTED = new AtomicBoolean();
    private static final AtomicBoolean PROCESS_WORKER_ACTIVE = new AtomicBoolean();
    private static final AtomicBoolean PROCESS_CLOSE_SCHEDULED = new AtomicBoolean();
    private final Messenger incoming = new Messenger(new Handler(Looper.getMainLooper(), this::handle));
    private static volatile Messenger activeReply;
    private static volatile int activeRequestId;

    @Override
    public android.os.IBinder onBind(Intent intent) {
        return incoming.getBinder();
    }

    private boolean handle(Message request) {
        boolean node26Release = BuildConfig.A4_NODE26_PROBE &&
                (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) == 0;
        boolean supportedRelease = (BuildConfig.A4_ISOLATED_NODE_RELEASE &&
                "io.github.guog962464.aggregate.integration".equals(getPackageName())) ||
                (BuildConfig.A4_NODE_PRODUCT_CANDIDATE &&
                "io.github.guog962464.aggregate".equals(getPackageName()));
        if (node26Release && (!supportedRelease || request.sendingUid != android.os.Process.myUid())) {
            return true;
        }
        if (node26Release && request.what == CRASH) return true;
        if (request.what == CRASH || request.what == CANCEL) {
            if (isActiveControlRequest(request)) {
                if (request.what == CRASH) {
                    PROCESS_CLOSE_SCHEDULED.set(true);
                    android.os.Process.killProcess(android.os.Process.myPid());
                    return true;
                }
                PROCESS_CLOSE_SCHEDULED.set(true);
                send(activeReply, EVENT, "{\"type\":\"cancelRequested\"}", 0, 0, activeRequestId);
                new Handler(Looper.getMainLooper()).postDelayed(
                        () -> android.os.Process.killProcess(android.os.Process.myPid()), 80);
            }
            return true;
        }
        if (PROCESS_CLOSE_SCHEDULED.get()) {
            if (request.replyTo != null) {
                send(request.replyTo, ERROR, "Node process is closing", -1, 0,
                        request.arg1, "closing", true);
            }
            return true;
        }
        if (request.what == CAPABILITIES && request.replyTo != null) {
            int id = request.arg1;
            try {
                System.loadLibrary("aggregate_node_probe");
                JSONArray entrypoints = new JSONArray();
                JSONArray actions = new JSONArray();
                if (!node26Release) {
                    entrypoints.put("a3-fixed").put("a4-node-version");
                    actions.put("nodeVersion").put("npmVersion").put("json5CliVersion").put("npmInstallFixture");
                }
                entrypoints.put("a4-user-package");
                actions.put("npmInstallPackage").put("npmRemovePackage")
                        .put("npmCleanupRemovedPackage").put("runInstalledCli");
                JSONObject detail = new JSONObject()
                        .put("packaged", true)
                        .put("protocol", 1)
                        .put("applicationId", getPackageName())
                        .put("entrypoints", entrypoints)
                        .put("headerVersion", nativeHeaderVersion())
                        .put("npm", false)
                        .put("cli", false)
                        .put("profiles", false)
                        .put("probeActions", actions);
                JSONArray installedPackages = readInstalledPackagesCapability(getDataDir(), getFilesDir());
                detail.put("installedPackages", installedPackages);
                if (installedPackages.length() > 0) {
                    JSONObject installedPackage = installedPackages.getJSONObject(installedPackages.length() - 1);
                    JSONObject spec = installedPackage.getJSONObject("spec");
                    detail.put("installedPackageSpec", spec.getString("name") + "@" + spec.getString("version"));
                    detail.put("packageCliBins", installedPackage.getJSONArray("bins"));
                }
                boolean willClose = request.getData().getBoolean("autoClose", false)
                        && !PROCESS_WORKER_ACTIVE.get();
                send(request.replyTo, CAPABILITIES_RESULT, detail.toString(), 0, 0, id,
                        null, willClose);
            } catch (Throwable failure) {
                send(request.replyTo, ERROR, failure.toString(), -1, 0, id, "unavailable",
                        request.getData().getBoolean("autoClose", false)
                                && !PROCESS_WORKER_ACTIVE.get());
            }
            closeIfRequested(request.getData().getBoolean("autoClose", false), request.replyTo, id);
            return true;
        }
        if (request.what != RUN || request.replyTo == null) return false;
        final Messenger reply = request.replyTo;
        final int requestId = request.arg1;
        final boolean autoClose = request.getData().getBoolean("autoClose", false);
        final int delayMs = request.getData().getInt("delayMs", 0);
        final boolean fail = request.getData().getBoolean("fail", false);
        final String entrypoint = request.getData().getString("entrypoint", "a3-fixed");
        if (node26Release && (!"a4-user-package".equals(entrypoint) || delayMs != 0 || fail)) {
            send(reply, ERROR, "Only package operations are available in isolated Release",
                    -1, 0, requestId, "invalidEntrypoint", false);
            return true;
        }
        String cliArgsJson = request.getData().getString("cliArgsJson", "[\"--version\"]");
        final String npmAction = request.getData().getString("npmAction");
        final String packageSpec = request.getData().getString("packageSpec");
        final String packageId = request.getData().getString("packageId");
        final String packageCliBin = request.getData().getString("packageCliBin");
        final int npmFixturePort = request.getData().getInt("npmFixturePort", 0);
        final String npmFixtureIntegrity = request.getData().getString("npmFixtureIntegrity");
        final String boundaryAction = request.getData().getString("boundaryAction");
        final String ncmAction = request.getData().getString("ncmAction");
        final String ncmPlayArgumentsJson = request.getData().getString("ncmPlayArgumentsJson");
        final String profileRef = request.getData().getString("profileRef");
        final String draftId = request.getData().getString("draftId");
        final String expectedGeneration = request.getData().getString("expectedGeneration");
        if (!"a3-fixed".equals(entrypoint) && !"a4-node-version".equals(entrypoint)
                && !"a4-json5".equals(entrypoint)
                && !"a4-json5-cli".equals(entrypoint) && !"a4-npm".equals(entrypoint)
                && !"a4-user-package".equals(entrypoint)
                && !"a4-boundary".equals(entrypoint) && !"a4-ncm".equals(entrypoint)) {
            reject(reply, requestId, autoClose, "invalidEntrypoint", "entrypoint is not allowed");
            return true;
        }
        if ("a4-npm".equals(entrypoint) && !isNpmActionAllowed(npmAction)) {
            reject(reply, requestId, autoClose, "invalidArgument", "npm action is not in the fixed allowlist");
            return true;
        }
        if ("a4-user-package".equals(entrypoint)
                && !("install".equals(npmAction) || "remove".equals(npmAction)
                || "run-cli".equals(npmAction) || "cleanup-removed".equals(npmAction))) {
            reject(reply, requestId, autoClose, "invalidArgument", "package action is not supported");
            return true;
        }
        if ("a4-user-package".equals(entrypoint) && "install".equals(npmAction)
                && !isPinnedPackageSpec(packageSpec)) {
            reject(reply, requestId, autoClose, "invalidArgument", "an exact npm package version is required");
            return true;
        }
        if ("a4-user-package".equals(entrypoint) && ("remove".equals(npmAction) || "cleanup-removed".equals(npmAction))
                && !isValidPackageId(packageId)) {
            reject(reply, requestId, autoClose, "invalidArgument", "package ID is invalid");
            return true;
        }
        if ("a4-user-package".equals(entrypoint) && "run-cli".equals(npmAction)) {
            if (BuildConfig.A4_REQUIRE_ISOLATED_NPM) {
                reject(reply, requestId, autoClose, "invalidArgument", "This build requires an isolated Node process");
                return true;
            }
            try {
                cliArgsJson = validatePackageCliArgs(cliArgsJson);
            } catch (JSONException failure) {
                reject(reply, requestId, autoClose, "invalidArgument", "CLI arguments are invalid");
                return true;
            }
            if (!isValidPackageBin(packageCliBin)) {
                reject(reply, requestId, autoClose, "invalidArgument", "CLI command name is invalid");
                return true;
            }
            if (!isValidPackageId(packageId)) {
                reject(reply, requestId, autoClose, "invalidArgument", "package ID is invalid");
                return true;
            }
        }
        if ("a4-npm".equals(entrypoint)
                && ("integrity-transaction".equals(npmAction) || "promotion-transaction".equals(npmAction))
                && (npmFixturePort < 1 || npmFixturePort > 65535)) {
            reject(reply, requestId, autoClose, "invalidArgument", "npm fixture port is invalid");
            return true;
        }
        if ("a4-npm".equals(entrypoint) && "promotion-transaction".equals(npmAction)
                && (npmFixtureIntegrity == null || !npmFixtureIntegrity.matches("sha512-[A-Za-z0-9+/]{86}=="))) {
            reject(reply, requestId, autoClose, "invalidArgument", "npm fixture integrity is invalid");
            return true;
        }
        if ("a4-boundary".equals(entrypoint) && !isBoundaryActionAllowed(boundaryAction)) {
            reject(reply, requestId, autoClose, "invalidArgument", "boundary action is not in the fixed allowlist");
            return true;
        }
        if ("a4-ncm".equals(entrypoint) && (!isNcmActionAllowed(ncmAction)
                || ("play".equals(ncmAction) && !isValidNcmPlayArguments(ncmPlayArgumentsJson)))) {
            reject(reply, requestId, autoClose, "invalidArgument", "ncm action or fixed play IDs are invalid");
            return true;
        }
        if (profileRef != null || draftId != null) {
            reject(reply, requestId, autoClose, "invalidReference", "profile and draft references are not supported");
            return true;
        }
        if (expectedGeneration != null && !PROCESS_GENERATION.equals(expectedGeneration)) {
            reject(reply, requestId, autoClose, "staleGeneration", "Node process generation changed");
            return true;
        }
        if ("a4-json5-cli".equals(entrypoint)) {
            try {
                cliArgsJson = validateCliArgs(cliArgsJson);
            } catch (JSONException failure) {
                reject(reply, requestId, autoClose, "invalidArgument", "invalid fixed CLI arguments");
                return true;
            }
        }
        if (delayMs < 0 || delayMs > 90000) {
            reject(reply, requestId, autoClose, "invalidArgument", "invalid delay");
            return true;
        }
        if (requestId <= 0) {
            reject(reply, requestId, autoClose, "invalidArgument", "request ID required");
            return true;
        }
        if (!PROCESS_STARTED.compareAndSet(false, true)) {
            reject(reply, requestId, autoClose, "busy", "Node instance already started");
            return true;
        }
        activeReply = reply;
        activeRequestId = requestId;
        PROCESS_WORKER_ACTIVE.set(true);
        send(reply, STARTED, "worker started", 0, 0, requestId);
        final String safeCliArgsJson = cliArgsJson;
        new Thread(() -> run(reply, requestId, autoClose, delayMs, fail, entrypoint,
                safeCliArgsJson, npmAction, packageSpec, packageId, packageCliBin,
                npmFixturePort, npmFixtureIntegrity, boundaryAction, ncmAction,
                ncmPlayArgumentsJson), "a3-node-worker").start();
        return true;
    }

    private void run(Messenger reply, int requestId, boolean autoClose, int delayMs, boolean fail,
                     String entrypoint, String cliArgsJson, String npmAction,
                     String packageSpec, String packageId, String packageCliBin, int npmFixturePort,
                     String npmFixtureIntegrity,
                     String boundaryAction,
                     String ncmAction, String ncmPlayArgumentsJson) {
        long startedAt = System.nanoTime();
        boolean nativeExecutionStarted = false;
        try {
            boolean packageProbe = entrypoint.startsWith("a4-json5");
            boolean nodeVersionProbe = "a4-node-version".equals(entrypoint);
            boolean cliProbe = "a4-json5-cli".equals(entrypoint);
            boolean npmProbe = "a4-npm".equals(entrypoint);
            boolean userPackageProbe = "a4-user-package".equals(entrypoint);
            boolean boundaryProbe = "a4-boundary".equals(entrypoint);
            boolean ncmProbe = "a4-ncm".equals(entrypoint);
            File entry = new File(getFilesDir(), userPackageProbe ? "a4-user-package-probe.js"
                    : ncmProbe ? "a4-ncm-probe.js"
                    : boundaryProbe ? "a4-boundary-probe.js"
                    : nodeVersionProbe ? "a4-node-version-probe.js"
                    : npmProbe ? "a4-npm-probe.js" : packageProbe
                    ? (cliProbe ? "a4-cli-probe.js" : "a4-probe.js") : "a3-probe.js");
            File output = userPackageProbe
                    ? packageResultFile(requestId)
                    : new File(getFilesDir(), "a3-result.json");
            File events = new File(getFilesDir(), "a3-events.jsonl");
            if (packageProbe) {
                File packageDirectory = new File(getFilesDir(), "node_modules/json5");
                deleteTree(packageDirectory);
                copyAssetTree("a4-json5", packageDirectory);
                copyAsset("a4-json5-esbuild.cjs", new File(getFilesDir(), "a4-json5-esbuild.cjs"));
                if (cliProbe) {
                    File argsFile = new File(getFilesDir(), "a4-cli-args.json");
                    try (FileOutputStream args = new FileOutputStream(argsFile, false)) {
                        args.write(cliArgsJson.getBytes(StandardCharsets.UTF_8));
                    }
                }
            } else if (npmProbe || userPackageProbe) {
                // The Node 26 candidate supports embedded JS with scripts disabled.
                // The separate npm lifecycle probe still needs the standalone launcher.
                if (!BuildConfig.A4_NODE26_PROBE || npmProbe) {
                    ensureNodeCommandAliases();
                }
                File npmCliDirectory = new File(getFilesDir(), "a4-npm-cli");
                File npmCliEntry = new File(npmCliDirectory, "bin/npm-cli.js");
                File npmManifestFile = new File(getFilesDir(), "a4-npm-manifest.json");
                JSONObject packagedManifest = new JSONObject(readAssetText("a4-npm-manifest.json"));
                String packagedNpmVersion = packagedManifest.getString("version");
                String installedNpmVersion = npmManifestFile.isFile()
                        ? new JSONObject(readFile(npmManifestFile)).optString("version", null) : null;
                boolean refreshNpmAssets = !npmCliEntry.isFile()
                        || !packagedNpmVersion.equals(installedNpmVersion);
                if (refreshNpmAssets) {
                    deleteTree(npmCliDirectory);
                    copyAssetTree("a4-npm-cli", npmCliDirectory);
                }
                File generatedDirectory = new File(npmCliDirectory,
                        "node_modules/@sigstore/protobuf-specs/dist/__generated__");
                if (refreshNpmAssets || !new File(generatedDirectory, "envelope.js").isFile()) {
                    deleteTree(generatedDirectory);
                    copyAssetTree("a4-npm-generated", generatedDirectory);
                }
                copyAsset("a4-npm-manifest.json", npmManifestFile);
                if (npmProbe) {
                    copyAsset("a4-npm-install-script.tgz",
                            new File(getFilesDir(), "a4-npm-install-script.tgz"));
                    File actionFile = new File(getFilesDir(), "a4-npm-action.txt");
                    try (FileOutputStream action = new FileOutputStream(actionFile, false)) {
                        action.write(npmAction.getBytes(StandardCharsets.UTF_8));
                    }
                    File fixturePortFile = new File(getFilesDir(), "a4-npm-fixture-port.txt");
                    if ("integrity-transaction".equals(npmAction) || "promotion-transaction".equals(npmAction)) {
                        try (FileOutputStream port = new FileOutputStream(fixturePortFile, false)) {
                            port.write(Integer.toString(npmFixturePort).getBytes(StandardCharsets.UTF_8));
                        }
                    } else if (fixturePortFile.exists() && !fixturePortFile.delete()) {
                        throw new IllegalStateException("Cannot remove stale npm fixture port");
                    }
                    File fixtureIntegrityFile = new File(getFilesDir(), "a4-npm-fixture-integrity.txt");
                    if ("promotion-transaction".equals(npmAction)) {
                        try (FileOutputStream integrity = new FileOutputStream(fixtureIntegrityFile, false)) {
                            integrity.write(npmFixtureIntegrity.getBytes(StandardCharsets.UTF_8));
                        }
                    } else if (fixtureIntegrityFile.exists() && !fixtureIntegrityFile.delete()) {
                        throw new IllegalStateException("Cannot remove stale npm fixture integrity");
                    }
                } else {
                    JSONObject userPackageRequest = new JSONObject()
                            .put("action", npmAction)
                            .put("requestId", requestId)
                            .put("generation", PROCESS_GENERATION)
                            .put("cliArgs", new JSONArray(cliArgsJson));
                    if (packageSpec != null) userPackageRequest.put("packageSpec", packageSpec);
                    if (packageId != null) userPackageRequest.put("packageId", packageId);
                    if (packageCliBin != null) userPackageRequest.put("packageCliBin", packageCliBin);
                    File requestFile = new File(getCacheDir(), "a4-user-package-request.json");
                    try (FileOutputStream requestOutput = new FileOutputStream(requestFile, false)) {
                        requestOutput.write(userPackageRequest.toString().getBytes(StandardCharsets.UTF_8));
                    }
                }
            } else if (boundaryProbe) {
                copyAsset("a4-boundary-native-addon.node",
                        new File(getFilesDir(), "a4-boundary-native-addon.node"));
                copyAsset("a4-boundary-child.js", new File(getFilesDir(), "a4-boundary-child.js"));
                File actionFile = new File(getFilesDir(), "a4-boundary-action.txt");
                try (FileOutputStream action = new FileOutputStream(actionFile, false)) {
                    action.write(boundaryAction.getBytes(StandardCharsets.UTF_8));
                }
            } else if (ncmProbe) {
                File npmCliDirectory = new File(getFilesDir(), "a4-npm-cli");
                File npmCliEntry = new File(npmCliDirectory, "bin/npm-cli.js");
                File npmManifestFile = new File(getFilesDir(), "a4-npm-manifest.json");
                JSONObject packagedManifest = new JSONObject(readAssetText("a4-npm-manifest.json"));
                String packagedNpmVersion = packagedManifest.getString("version");
                String installedNpmVersion = npmManifestFile.isFile()
                        ? new JSONObject(readFile(npmManifestFile)).optString("version", null) : null;
                boolean refreshNpmAssets = !npmCliEntry.isFile()
                        || !packagedNpmVersion.equals(installedNpmVersion);
                if (refreshNpmAssets) {
                    deleteTree(npmCliDirectory);
                    copyAssetTree("a4-npm-cli", npmCliDirectory);
                }
                File generatedDirectory = new File(npmCliDirectory,
                        "node_modules/@sigstore/protobuf-specs/dist/__generated__");
                if (refreshNpmAssets || !new File(generatedDirectory, "envelope.js").isFile()) {
                    deleteTree(generatedDirectory);
                    copyAssetTree("a4-npm-generated", generatedDirectory);
                }
                copyAsset("a4-npm-manifest.json", npmManifestFile);
                File ncmWorkspace = new File(getFilesDir(), "a4-ncm-workspace/install");
                copyAsset("a4-ncm-package.json", new File(ncmWorkspace, "package.json"));
                copyAsset("a4-ncm-package-lock.json", new File(ncmWorkspace, "package-lock.json"));
                copyAsset("a4-ncm-manifest.json", new File(getFilesDir(), "a4-ncm-manifest.json"));
                File actionFile = new File(getFilesDir(), "a4-ncm-action.txt");
                try (FileOutputStream action = new FileOutputStream(actionFile, false)) {
                    action.write(ncmAction.getBytes(StandardCharsets.UTF_8));
                }
                File playArgumentsFile = new File(getFilesDir(), "a4-ncm-play-args.json");
                if ("play".equals(ncmAction)) {
                    try (FileOutputStream arguments = new FileOutputStream(playArgumentsFile, false)) {
                        arguments.write(ncmPlayArgumentsJson.getBytes(StandardCharsets.UTF_8));
                    }
                } else if (playArgumentsFile.exists() && !playArgumentsFile.delete()) {
                    throw new IllegalStateException("Cannot remove stale ncm play arguments");
                }
            }
            String entryAsset = userPackageProbe ? "a4-user-package-probe.js"
                    : ncmProbe ? "a4-ncm-probe.js"
                    : boundaryProbe ? "a4-boundary-probe.js"
                    : nodeVersionProbe ? "a4-node-version-probe.js"
                    : npmProbe ? "a4-npm-probe.js" : packageProbe
                    ? (cliProbe ? "a4-cli-probe.js" : "a4-probe.js") : "probe.js";
            try (InputStream source = getAssets().open(entryAsset);
                 FileOutputStream destination = new FileOutputStream(entry, false)) {
                byte[] buffer = new byte[8192];
                int count;
                while ((count = source.read(buffer)) != -1) destination.write(buffer, 0, count);
            }
            if (output.exists() && !output.delete()) throw new IllegalStateException("old output not removed");
            if (events.exists() && !events.delete()) throw new IllegalStateException("old events not removed");
            System.loadLibrary("aggregate_node_probe");
            AtomicBoolean finished = new AtomicBoolean();
            Thread eventReader = null;
            // User package code may call process.exit(), which ends the isolated :node process
            // before nativeStart() unwinds. Its result is recovered from the request file after
            // Binder death, so a concurrent Java event-reader thread is unnecessary here.
            if (!userPackageProbe) {
                eventReader = new Thread(
                        () -> watchEvents(events, finished, reply, requestId), "a3-event-reader");
                eventReader.start();
            }
            int exitCode;
            try {
                nativeExecutionStarted = true;
                exitCode = nativeStart(entry.getAbsolutePath(), output.getAbsolutePath(), delayMs,
                        events.getAbsolutePath(), fail,
                        new File(getCacheDir(), "a4-user-package-request.json").getAbsolutePath());
            } finally {
                if (eventReader != null) stopEventReader(eventReader, finished);
            }
            long elapsed = (System.nanoTime() - startedAt) / 1_000_000;
            if ((!cliProbe && !npmProbe && !userPackageProbe && !boundaryProbe && !ncmProbe && exitCode != 0)
                    || !output.isFile()) {
                String errorCode = userPackageProbe && !output.isFile() ? "outcomeUnknown" : null;
                send(reply, ERROR, "Node exit=" + exitCode + ", output missing=" + !output.isFile(),
                        exitCode, elapsed, requestId, errorCode, autoClose);
            } else {
                String payload = userPackageProbe
                        ? readFileBounded(output, MAX_PACKAGE_RESULT_BYTES)
                        : readFile(output);
                if (payload == null) {
                    throw new IllegalStateException("Node package result exceeds the size limit");
                }
                send(reply, RESULT, payload, exitCode, elapsed, requestId, null, autoClose);
            }
        } catch (Throwable failure) {
            Log.e(TAG, "Node probe failed", failure);
            String errorCode = "a4-user-package".equals(entrypoint) && nativeExecutionStarted
                    ? "outcomeUnknown" : null;
            send(reply, ERROR, failure.toString(), -1, (System.nanoTime() - startedAt) / 1_000_000,
                    requestId, errorCode, autoClose);
        } finally {
            if ("a4-user-package".equals(entrypoint)) {
                deleteTemporaryFile(new File(getCacheDir(), "a4-user-package-request.json"));
                deleteTemporaryFile(packageResultFile(requestId));
            }
            PROCESS_WORKER_ACTIVE.set(false);
            closeIfRequested(autoClose, reply, requestId);
        }
    }

    private File packageResultFile(int requestId) {
        return new File(getFilesDir(),
                "a4-user-package-result-" + PROCESS_GENERATION + "-" + requestId + ".json");
    }

    private void deleteTemporaryFile(File file) {
        if (file.exists() && !file.delete()) {
            Log.w(TAG, "Could not remove temporary Node package file: " + file.getName());
        }
    }

    private String validateCliArgs(String value) throws JSONException {
        JSONArray arguments = new JSONArray(value);
        if (arguments.length() == 0 || arguments.length() > 2) {
            throw new JSONException("argument count outside allowed range");
        }
        for (int index = 0; index < arguments.length(); index++) {
            String argument = arguments.getString(index);
            if (!"--version".equals(argument) && !"-V".equals(argument)
                    && !"--help".equals(argument) && !"-h".equals(argument)
                    && !"--probe-invalid-json".equals(argument)
                    && !"--probe-large-validate".equals(argument)) {
                throw new JSONException("argument is not in the fixed allowlist");
            }
        }
        return arguments.toString();
    }

    private String validatePackageCliArgs(String value) throws JSONException {
        JSONArray arguments = new JSONArray(value);
        if (arguments.length() > 32) {
            throw new JSONException("argument count exceeds limit");
        }
        int totalLength = 0;
        for (int index = 0; index < arguments.length(); index++) {
            if (!(arguments.get(index) instanceof String argument)
                    || argument.length() > 2048 || argument.indexOf('\u0000') >= 0
                    || !StandardCharsets.UTF_8.newEncoder().canEncode(argument)) {
                throw new JSONException("argument is invalid");
            }
            totalLength += argument.length();
            if (totalLength > 8192) throw new JSONException("argument payload exceeds limit");
        }
        return arguments.toString();
    }

    private static boolean isPinnedPackageSpec(String value) {
        return value != null && value.length() <= 256
                && value.matches("(?:@[a-z0-9][a-z0-9._~-]*/)?[a-z0-9][a-z0-9._~-]*@\\d+\\.\\d+\\.\\d+(?:-[0-9A-Za-z.-]+)?(?:\\+[0-9A-Za-z.-]+)?");
    }

    private static boolean isValidPackageBin(String value) {
        return value != null && value.matches("[a-z0-9][a-z0-9._-]{0,127}");
    }

    private static boolean isValidPackageId(String value) {
        return value != null && value.matches("[0-9]+-[a-f0-9]{8}");
    }

    static JSONArray readInstalledPackagesCapability(File dataDir, File filesDir) throws Exception {
        // Android supplies the data root. Its ancestors can have aliases; every
        // path below it, including the files directory, must stay in place.
        File rootedFiles = new File(dataDir.getCanonicalFile(), filesDir.getName());
        if (!rootedFiles.equals(filesDir.getCanonicalFile())) {
            throw new IllegalStateException("package files root is not canonical");
        }
        File packageStore = new File(rootedFiles, "a4-user-packages");
        File versions = new File(packageStore, "versions");
        JSONArray result = new JSONArray();
        if (!packageStore.exists()) return result;
        if (!packageStore.getCanonicalFile().equals(packageStore.getAbsoluteFile())) {
            throw new IllegalStateException("package store root is not canonical");
        }
        if (versions.exists() && !versions.getCanonicalFile().equals(versions.getAbsoluteFile())) {
            throw new IllegalStateException("package versions root is not canonical");
        }

        File registryFile = new File(packageStore, "packages.json");
        JSONArray packageIds;
        if (registryFile.isFile()) {
            if (!registryFile.getCanonicalFile().equals(registryFile.getAbsoluteFile())) {
                throw new IllegalStateException("package registry is not canonical");
            }
            String payload = readFileBounded(registryFile, MAX_PACKAGE_METADATA_BYTES);
            if (payload == null) throw new IllegalStateException("package registry exceeds the size limit");
            JSONObject registry = new JSONObject(payload);
            packageIds = registry.optJSONArray("packageIds");
            if (registry.optInt("schemaVersion", -1) != 1 || packageIds == null
                    || packageIds.length() > 128) {
                throw new IllegalStateException("package registry is invalid");
            }
        } else {
            File legacyPointer = new File(packageStore, "active.json");
            if (!legacyPointer.isFile()) return result;
            if (!legacyPointer.getCanonicalFile().equals(legacyPointer.getAbsoluteFile())) {
                throw new IllegalStateException("legacy package pointer is not canonical");
            }
            String payload = readFileBounded(legacyPointer, MAX_PACKAGE_METADATA_BYTES);
            if (payload == null) throw new IllegalStateException("legacy package pointer is invalid");
            JSONObject pointer = new JSONObject(payload);
            packageIds = new JSONArray().put(pointer.optString("versionId", ""));
        }

        java.util.HashSet<String> seen = new java.util.HashSet<>();
        for (int i = 0; i < packageIds.length(); i++) {
            String packageId = packageIds.optString(i, "");
            if (!isValidPackageId(packageId) || !seen.add(packageId)) {
                throw new IllegalStateException("package registry contains an invalid package ID");
            }
            File versionRoot = new File(versions, packageId);
            File metadataFile = new File(versionRoot, "aggregate-cli.json");
            if (!versionRoot.getCanonicalFile().equals(versionRoot.getAbsoluteFile())
                    || !metadataFile.isFile()
                    || !metadataFile.getCanonicalFile().equals(metadataFile.getAbsoluteFile())) {
                throw new IllegalStateException("installed package metadata path is invalid");
            }
            String packagePayload = readFileBounded(metadataFile, MAX_PACKAGE_METADATA_BYTES);
            if (packagePayload == null) throw new IllegalStateException("installed package metadata exceeds the size limit");
            JSONObject packageInfo = new JSONObject(packagePayload);
            String name = packageInfo.optString("packageName", "");
            String version = packageInfo.optString("packageVersion", "");
            String spec = packageInfo.optString("packageSpec", "");
            JSONArray bins = packageInfo.optJSONArray("packageCliBins");
            if (packageInfo.optInt("schemaVersion", 1) != 1
                    || !isPinnedPackageSpec(spec)
                    || !spec.equals(name + "@" + version)
                    || bins == null || bins.length() > 128) {
                throw new IllegalStateException("installed package metadata is invalid");
            }
            JSONObject packageSpec = new JSONObject()
                    .put("schemaVersion", 1).put("name", name).put("version", version);
            JSONArray safeBins = new JSONArray();
            java.util.HashSet<String> seenBins = new java.util.HashSet<>();
            for (int binIndex = 0; binIndex < bins.length(); binIndex++) {
                String bin = bins.optString(binIndex, "");
                if (!isValidPackageBin(bin) || !seenBins.add(bin)) {
                    throw new IllegalStateException("installed package bin list is invalid");
                }
                safeBins.put(bin);
            }
            result.put(new JSONObject().put("schemaVersion", 1)
                    .put("id", new JSONObject().put("value", packageId))
                    .put("spec", packageSpec).put("bins", safeBins));
        }
        if (result.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8).length
                > MAX_PACKAGE_CAPABILITY_BYTES) {
            throw new IllegalStateException("installed package capability exceeds the size limit");
        }
        return result;
    }

    private boolean isNpmActionAllowed(String action) {
        return "version".equals(action) || "install".equals(action) || "offline".equals(action)
                || "cache-verify".equals(action) || "script-ignored".equals(action)
                || "script-default".equals(action) || "script-allowed".equals(action)
                || "script-allowed-offline".equals(action)
                || "integrity-bad".equals(action) || "integrity-transaction".equals(action)
                || "promotion-transaction".equals(action)
                || "upgrade-old".equals(action)
                || "upgrade-new".equals(action) || "uninstall".equals(action);
    }

    private void ensureNodeCommandAliases() throws Exception {
        File nativeDirectory = new File(getApplicationInfo().nativeLibraryDir);
        File nodeLauncher = new File(nativeDirectory, "libnode_cli.so");
        File nodeLibrary = new File(nativeDirectory, "libnode.so");
        File cppRuntime = new File(nativeDirectory, "libc++_shared.so");
        if (!nodeLauncher.isFile() || !nodeLauncher.canExecute()
                || !nodeLibrary.isFile() || !cppRuntime.isFile()) {
            throw new IllegalStateException("NodeProbe executable or sibling libraries are unavailable");
        }

        File aliasDirectory = new File(getFilesDir(), "node-bin");
        if (!aliasDirectory.exists() && !aliasDirectory.mkdirs()) {
            throw new IllegalStateException("Cannot create Node command alias directory");
        }
        StructStat directoryStat = Os.lstat(aliasDirectory.getAbsolutePath());
        if ((directoryStat.st_mode & OsConstants.S_IFMT) != OsConstants.S_IFDIR) {
            throw new IllegalStateException("Node command alias path is not a private directory");
        }

        ensureSymbolicLink(new File(aliasDirectory, "node"), nodeLauncher);
        ensureSymbolicLink(new File(aliasDirectory, "libnode.so"), nodeLibrary);
        ensureSymbolicLink(new File(aliasDirectory, "libc++_shared.so"), cppRuntime);
    }

    private void ensureSymbolicLink(File link, File target) throws Exception {
        String linkPath = link.getAbsolutePath();
        String targetPath = target.getCanonicalPath();
        try {
            StructStat stat = Os.lstat(linkPath);
            if ((stat.st_mode & OsConstants.S_IFMT) != OsConstants.S_IFLNK) {
                throw new IllegalStateException("Unexpected non-symlink at Node alias path: " + link.getName());
            }
            if (targetPath.equals(Os.readlink(linkPath))) return;
            Os.remove(linkPath);
        } catch (ErrnoException failure) {
            if (failure.errno != OsConstants.ENOENT) throw failure;
        }
        Os.symlink(targetPath, linkPath);
    }

    private boolean isBoundaryActionAllowed(String action) {
        return "runtime".equals(action) || "child-process".equals(action)
                || "spawn".equals(action) || "fork".equals(action)
                || "media-tools".equals(action) || "stdio".equals(action)
                || "tui".equals(action) || "native-addon".equals(action);
    }

    private boolean isNcmActionAllowed(String action) {
        return "install".equals(action) || "version".equals(action) || "help".equals(action)
                || "configure".equals(action) || "login-help".equals(action)
                || "search".equals(action) || "tui".equals(action) || "play".equals(action);
    }

    private boolean isValidNcmPlayArguments(String value) {
        try {
            JSONObject arguments = new JSONObject(value);
            String encryptedId = arguments.getString("encryptedId");
            String originalId = arguments.getString("originalId");
            return encryptedId.matches("[A-Za-z0-9_-]{1,160}")
                    && originalId.matches("[0-9]{1,24}");
        } catch (JSONException failure) {
            return false;
        }
    }

    private void copyAsset(String assetPath, File destination) throws Exception {
        File parent = destination.getParentFile();
        if (parent == null || (!parent.isDirectory() && !parent.mkdirs())) {
            throw new IllegalStateException("Cannot create asset directory");
        }
        try (InputStream source = getAssets().open(assetPath);
             FileOutputStream target = new FileOutputStream(destination, false)) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = source.read(buffer)) != -1) target.write(buffer, 0, count);
        }
    }

    private void deleteTree(File path) {
        if (!path.exists()) return;
        File[] children = path.listFiles();
        if (children != null) {
            for (File child : children) deleteTree(child);
        }
        if (!path.delete()) throw new IllegalStateException("Cannot remove stale package file");
    }

    private void copyAssetTree(String assetPath, File destination) throws Exception {
        String[] children = getAssets().list(assetPath);
        if (children == null || children.length == 0) {
            File parent = destination.getParentFile();
            if (parent == null || (!parent.isDirectory() && !parent.mkdirs())) {
                throw new IllegalStateException("Cannot create package directory");
            }
            try (InputStream source = getAssets().open(assetPath);
                 FileOutputStream target = new FileOutputStream(destination, false)) {
                byte[] buffer = new byte[8192];
                int count;
                while ((count = source.read(buffer)) != -1) target.write(buffer, 0, count);
            }
            return;
        }
        if (!destination.isDirectory() && !destination.mkdirs()) {
            throw new IllegalStateException("Cannot create package directory");
        }
        for (String child : children) {
            copyAssetTree(assetPath + "/" + child, new File(destination, child));
        }
    }

    private void reject(Messenger reply, int requestId, boolean autoClose, String code, String detail) {
        send(reply, ERROR, detail, -1, 0, requestId, code,
                autoClose && !PROCESS_WORKER_ACTIVE.get());
        closeIfRequested(autoClose, reply, requestId);
    }

    private void closeIfRequested(boolean autoClose, Messenger reply, int requestId) {
        if (!autoClose || PROCESS_WORKER_ACTIVE.get()
                || !PROCESS_CLOSE_SCHEDULED.compareAndSet(false, true)) return;
        send(reply, CLOSING, "Node process closing", 0, 0, requestId, null, true);
        new Handler(Looper.getMainLooper()).postDelayed(
                () -> android.os.Process.killProcess(android.os.Process.myPid()), 200);
    }

    private void stopEventReader(Thread eventReader, AtomicBoolean finished) {
        // Let an in-flight poll finish and take its final bounded snapshot before joining.
        finished.set(true);
        boolean interrupted = false;
        while (eventReader.isAlive()) {
            try {
                eventReader.join();
            } catch (InterruptedException ignored) {
                interrupted = true;
            }
        }
        if (interrupted) Thread.currentThread().interrupt();
    }

    private boolean isActiveControlRequest(Message request) {
        if (!PROCESS_WORKER_ACTIVE.get() || activeReply == null || request.replyTo == null
                || request.arg1 != activeRequestId
                || !activeReply.getBinder().equals(request.replyTo.getBinder())) {
            return false;
        }
        String requestedGeneration = request.getData().getString("generation");
        return requestedGeneration == null || PROCESS_GENERATION.equals(requestedGeneration);
    }

    private void watchEvents(File file, AtomicBoolean finished, Messenger reply, int requestId) {
        int delivered = 0;
        while (true) {
            try {
                delivered = drainAvailableEvents(file, delivered, reply, requestId);
                if (delivered < 0) return;
                if (finished.get()) {
                    drainAvailableEvents(file, delivered, reply, requestId);
                    return;
                }
                Thread.sleep(10);
            } catch (InterruptedException stopped) {
                try {
                    drainAvailableEvents(file, delivered, reply, requestId);
                } catch (Exception failure) {
                    Log.e(TAG, "Node final event drain failed", failure);
                }
                Thread.currentThread().interrupt();
                return;
            } catch (Exception failure) {
                Log.e(TAG, "Node event reader failed", failure);
                return;
            }
        }
    }

    private int drainAvailableEvents(File file, int delivered, Messenger reply, int requestId)
            throws Exception {
        if (!file.isFile()) return delivered;
        if (file.length() > MAX_EVENT_BYTES) {
            send(reply, EVENT, "{\"type\":\"truncated\"}", 0, 0, requestId);
            return -1;
        }
        String payload = readFileBounded(file, MAX_EVENT_BYTES);
        if (payload == null) {
            send(reply, EVENT, "{\"type\":\"truncated\"}", 0, 0, requestId);
            return -1;
        }
        String[] lines = payload.split("\\n", -1);
        if (lines.length - 1 > MAX_EVENT_LINES) {
            send(reply, EVENT, "{\"type\":\"truncated\"}", 0, 0, requestId);
            return -1;
        }
        for (int index = delivered; index < lines.length - 1; index++) {
            if (!lines[index].isEmpty()) send(reply, EVENT, lines[index], 0, 0, requestId);
        }
        return lines.length - 1;
    }

    private String readFile(File file) throws Exception {
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        try (InputStream source = new FileInputStream(file)) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = source.read(buffer)) != -1) bytes.write(buffer, 0, count);
        }
        return new String(bytes.toByteArray(), StandardCharsets.UTF_8);
    }

    private static String readFileBounded(File file, int maximumBytes) throws Exception {
        if (maximumBytes < 0 || file.length() > maximumBytes) return null;
        ByteArrayOutputStream bytes = new ByteArrayOutputStream(Math.min(maximumBytes, 8192));
        try (InputStream source = new FileInputStream(file)) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = source.read(buffer)) != -1) {
                if (bytes.size() > maximumBytes - count) return null;
                bytes.write(buffer, 0, count);
            }
        }
        return new String(bytes.toByteArray(), StandardCharsets.UTF_8);
    }

    private String readAssetText(String assetPath) throws Exception {
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        try (InputStream source = getAssets().open(assetPath)) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = source.read(buffer)) != -1) bytes.write(buffer, 0, count);
        }
        return new String(bytes.toByteArray(), StandardCharsets.UTF_8);
    }

    private void send(Messenger reply, int kind, String detail, int exitCode, long elapsed, int requestId) {
        send(reply, kind, detail, exitCode, elapsed, requestId, null, false);
    }

    private void send(Messenger reply, int kind, String detail, int exitCode, long elapsed, int requestId, String errorCode) {
        send(reply, kind, detail, exitCode, elapsed, requestId, errorCode, false);
    }

    private void send(Messenger reply, int kind, String detail, int exitCode, long elapsed,
                      int requestId, String errorCode, boolean willClose) {
        Message event = Message.obtain(null, kind);
        event.arg1 = requestId;
        Bundle data = new Bundle();
        data.putString("generation", PROCESS_GENERATION);
        data.putString("detail", detail);
        data.putInt("exitCode", exitCode);
        data.putLong("elapsedMs", elapsed);
        if (errorCode != null) data.putString("errorCode", errorCode);
        data.putBoolean("willClose", willClose);
        event.setData(data);
        try {
            reply.send(event);
        } catch (RemoteException failure) {
            Log.w(TAG, "Probe client disconnected", failure);
        }
    }
}
