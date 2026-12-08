package io.github.guog962464.aggregate

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.RemoteException
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream

internal const val INSTALLED_CLI_TIMEOUT_MS = 60_000

/** Debug-only transport to the isolated, one-shot Node experiment. */
internal class NodeProbeChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, ServiceConnection {
    private companion object {
        const val MAX_PACKAGE_RESULT_BYTES = 128 * 1024
        const val SERVICE_CANCEL = 8
        const val SERVICE_CRASH = 6
    }

    private val channel = MethodChannel(messenger, "aggregate/node_probe")
    private val handler = Handler(Looper.getMainLooper()) { event -> onEvent(event) }
    private val incoming = Messenger(handler)
    private val cancellation = PendingNodeProbeCancellation()
    private var pending: MethodChannel.Result? = null
    private var terminal: Map<String, Any?>? = null
    private var requestId = 0
    private var generation: String? = null
    private var bound = false
    private var recovering = false
    private var remote: Messenger? = null
    private var delayMs = 0
    private var fail = false
    private var command = 1
    private var entrypoint = "a3-fixed"
    private var npmAction: String? = null
    private var packageSpec: String? = null
    private var packageId: String? = null
    private var packageCliBin: String? = null
    private var cliArgsJson: String? = null
    private var profileRef: String? = null
    private var draftId: String? = null
    private var expectedGeneration: String? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) {
            val supportedRelease =
                (BuildConfig.A4_ISOLATED_NODE_RELEASE &&
                    context.packageName == "io.github.guog962464.aggregate.integration") ||
                (BuildConfig.A4_NODE_PRODUCT_CANDIDATE &&
                    context.packageName == "io.github.guog962464.aggregate")
            if (!supportedRelease) {
                if (call.method == "capabilities") {
                    result.success(mapOf("packaged" to false, "entrypoints" to emptyList<String>()))
                } else {
                    result.error("unavailable", "Local Node runtime is unavailable in this build", null)
                }
                return
            }
            // Keep the lab entrypoints and deliberate crash hook out of Release.
            val packageAction = call.method == "runAllowlistedAction" &&
                call.argument<String>("action") in setOf(
                    "npmInstallPackage", "npmRemovePackage", "npmCleanupRemovedPackage", "runInstalledCli",
                )
            if (call.method != "capabilities" && call.method != "cancel" && !packageAction) {
                result.notImplemented()
                return
            }
        }
        if (BuildConfig.A4_REQUIRE_ISOLATED_NPM && call.method == "runAllowlistedAction" &&
            call.argument<String>("action") == "runInstalledCli"
        ) {
            result.error("invalidArgument", "This build requires an isolated Node process", null)
            return
        }
        if (call.method == "crash") {
            val service = remote
            if (pending == null || service == null) {
                result.error("unavailable", "No active Node probe", null)
                return
            }
            try {
                service.send(controlRequest(SERVICE_CRASH, requestId))
                result.success(null)
            } catch (failure: RemoteException) {
                result.error("transport", failure.message, null)
            }
            return
        }
        if (call.method == "cancel") {
            if (pending == null) {
                result.error("unavailable", "No active Node probe", null)
                return
            }
            val service = remote
            try {
                val runId = call.argument<String>("runId")
                val operationId = call.argument<String>("operationId")
                if (runId != null && operationId != null) {
                    result.error("invalidArgument", "Expected one cancellation owner", null)
                    return
                }
                val accepted = cancellation.requestCancel(
                    owner = operationId?.let { NodeProbeCancellationOwner.PackageOperation(it) }
                        ?: runId?.let { NodeProbeCancellationOwner.CliRun(it) },
                    connected = service != null,
                    bindingPending = bound,
                    recovering = recovering,
                ) {
                    service?.send(controlRequest(SERVICE_CANCEL, requestId))
                }
                if (accepted) result.success(null)
                else result.error("unavailable", "Node probe is not accepting cancellation", null)
            } catch (failure: RemoteException) {
                result.error("transport", failure.message, null)
            }
            return
        }
        if (call.method != "run" &&
            call.method != "runAllowlistedAction" &&
            call.method != "capabilities") {
            result.notImplemented()
            return
        }
        if (pending != null) {
            result.error("busy", "Node probe already running", null)
            return
        }
        command = if (call.method == "capabilities") 9 else 1
        if (command == 1) {
            npmAction = null
            packageSpec = null
            packageId = null
            packageCliBin = null
            cliArgsJson = null
            profileRef = null
            draftId = null
            expectedGeneration = null
            if (call.method == "runAllowlistedAction") {
                delayMs = 0
                fail = false
                when (call.argument<String>("action")) {
                    "nodeVersion" -> entrypoint = "a4-node-version"
                    "npmVersion" -> {
                        entrypoint = "a4-npm"
                        npmAction = "version"
                    }
                    "json5CliVersion" -> {
                        entrypoint = "a4-json5-cli"
                        cliArgsJson = "[\"--version\"]"
                    }
                    "npmInstallFixture" -> {
                        entrypoint = "a4-npm"
                        npmAction = "script-allowed-offline"
                    }
                    "npmInstallPackage" -> {
                        val requestedSpec = call.argument<String>("packageSpec")
                        if (!isPinnedPackageSpec(requestedSpec)) {
                            result.error(
                                "invalidArgument",
                                "An exact npm package version is required",
                                null,
                            )
                            return
                        }
                        entrypoint = "a4-user-package"
                        npmAction = "install"
                        packageSpec = requestedSpec
                    }
                    "npmRemovePackage", "npmCleanupRemovedPackage" -> {
                        val requestedId = call.argument<String>("packageId")
                        if (!isValidPackageId(requestedId)) {
                            result.error("invalidArgument", "Package ID is invalid", null)
                            return
                        }
                        entrypoint = "a4-user-package"
                        npmAction = if (call.argument<String>("action") == "npmRemovePackage") "remove" else "cleanup-removed"
                        packageId = requestedId
                    }
                    "runInstalledCli" -> {
                        val requestedBin = call.argument<String>("bin")
                        val requestedId = call.argument<String>("packageId")
                        val rawArguments = call.argument<List<*>>("arguments")
                        val arguments = rawArguments?.filterIsInstance<String>()
                        if (!isValidPackageBin(requestedBin) ||
                            rawArguments == null || arguments == null ||
                            arguments.size != rawArguments.size ||
                            arguments.size > 32 ||
                            arguments.any {
                                it.length > 2048 || it.contains('\u0000') ||
                                    !Charsets.UTF_8.newEncoder().canEncode(it)
                            } ||
                            arguments.sumOf { it.length } > 8192
                        ) {
                            result.error("invalidArgument", "CLI command or arguments are invalid", null)
                            return
                        }
                        if (!isValidPackageId(requestedId)) {
                            result.error("invalidArgument", "Package ID is invalid", null)
                            return
                        }
                        entrypoint = "a4-user-package"
                        npmAction = "run-cli"
                        packageId = requestedId
                        packageCliBin = requestedBin
                        cliArgsJson = JSONArray(arguments).toString()
                    }
                    else -> {
                        result.error("invalidArgument", "Action is not in the fixed allowlist", null)
                        return
                    }
                }
            } else {
                val requestedDelay = call.argument<Int>("delayMs") ?: 0
                if (requestedDelay !in 0..90_000) {
                    result.error("invalidArgument", "delayMs must be 0..90000", null)
                    return
                }
                delayMs = requestedDelay
                fail = call.argument<Boolean>("fail") ?: false
                entrypoint = call.argument<String>("entrypoint") ?: "a3-fixed"
                profileRef = call.argument<String>("profileRef")
                draftId = call.argument<String>("draftId")
                expectedGeneration = call.argument<String>("expectedGeneration")
            }
        }
        cancellation.begin(
            when (if (command == 1) npmAction else null) {
                "run-cli" -> call.argument<String>("runId")?.let { NodeProbeCancellationOwner.CliRun(it) }
                "install", "remove", "cleanup-removed" -> call.argument<String>("operationId")?.let {
                    NodeProbeCancellationOwner.PackageOperation(it)
                }
                else -> null
            },
        )
        pending = result
        terminal = null
        recovering = false
        generation = null
        requestId++
        val id = requestId
        val intent = Intent().setClassName(
            context,
            "io.github.guog962464.aggregate.nodeprobe.NodeProbeService",
        )
        bound = context.bindService(intent, this, Context.BIND_AUTO_CREATE)
        if (!bound) {
            if (command == 9) {
                pending?.success(mapOf("packaged" to false, "entrypoints" to emptyList<String>()))
                clear()
            } else {
                finishError("unavailable", "Node probe library is not in this APK")
            }
            return
        }
        val timeoutMs = when {
            command != 1 -> 15_000
            npmAction == "install" -> 180_000
            npmAction == "run-cli" -> INSTALLED_CLI_TIMEOUT_MS
            else -> maxOf(15_000, delayMs + 15_000)
        }
        handler.postDelayed({
            if (pending != null && requestId == id) {
                timeoutRequest(id, timeoutMs)
            }
        }, timeoutMs.toLong())
    }

    override fun onServiceConnected(name: ComponentName, binder: IBinder) {
        if (pending == null || recovering) return
        remote = Messenger(binder)
        val request = Message.obtain(null, command, requestId, 0)
        request.replyTo = incoming
        request.data = Bundle().apply {
            putBoolean("autoClose", true)
            putInt("delayMs", delayMs)
            putBoolean("fail", fail)
            if (command == 1) {
                putString("entrypoint", entrypoint)
                if (npmAction != null) putString("npmAction", npmAction)
                if (packageSpec != null) putString("packageSpec", packageSpec)
                if (packageId != null) putString("packageId", packageId)
                if (packageCliBin != null) putString("packageCliBin", packageCliBin)
                if (cliArgsJson != null) putString("cliArgsJson", cliArgsJson)
                if (profileRef != null) putString("profileRef", profileRef)
                if (draftId != null) putString("draftId", draftId)
                if (expectedGeneration != null) putString("expectedGeneration", expectedGeneration)
            }
        }
        try {
            val service = remote ?: return
            service.send(request)
            cancellation.afterRunDispatched {
                service.send(controlRequest(SERVICE_CANCEL, requestId))
            }
        } catch (failure: RemoteException) {
            val errorCode = if (entrypoint == "a4-user-package") "outcomeUnknown" else "transport"
            finishError(errorCode, failure.message ?: "Node service disconnected")
        }
    }

    override fun onServiceDisconnected(name: ComponentName) {
        remote = null
        if (pending == null || recovering) return
        recovering = true
        if (bound) {
            context.unbindService(this)
            bound = false
        }
        val completed = terminal
        if (completed == null) {
            recoverPackageResultAfterProcessExit(requestId, entrypoint)
        } else {
            completeTerminal(completed)
        }
    }

    /**
     * `process.exit()` ends the isolated `:node` Android process. Read its
     * request-specific terminal result off the UI thread after Binder death.
     */
    private fun recoverPackageResultAfterProcessExit(id: Int, expectedEntrypoint: String) {
        val expectedGeneration = generation
        val expectedAction = npmAction
        val expectedPackageSpec = packageSpec
        val expectedPackageId = packageId
        val expectedBin = packageCliBin
        Thread({
            val packageResult = readPackageResultAfterProcessExit(
                id,
                expectedEntrypoint,
                expectedGeneration,
                expectedAction,
                expectedPackageSpec,
                expectedPackageId,
                expectedBin,
            )
            handler.post {
                if (pending == null || requestId != id) return@post
                if (packageResult != null) {
                    pending?.success(packageResult)
                    clear()
                } else {
                    finishError("outcomeUnknown", "Node process exited before returning a result")
                }
            }
        }, "node-probe-result-recovery").start()
    }

    private fun readPackageResultAfterProcessExit(
        id: Int,
        expectedEntrypoint: String,
        expectedGeneration: String?,
        expectedAction: String?,
        expectedPackageSpec: String?,
        expectedPackageId: String?,
        expectedBin: String?,
    ): Map<String, Any?>? {
        if (expectedEntrypoint != "a4-user-package" ||
            expectedGeneration == null ||
            !expectedGeneration.matches(Regex("[0-9a-f-]{36}"))
        ) {
            return null
        }
        val output = File(
            context.filesDir,
            "a4-user-package-result-$expectedGeneration-$id.json",
        )
        return try {
            val payload = readBoundedText(output) ?: return null
            val result = JSONObject(payload)
            if (result.optString("action") != expectedAction ||
                result.optInt("requestId", -1) != id ||
                result.optString("generation") != expectedGeneration ||
                result.optInt("exitCode", Int.MIN_VALUE) == Int.MIN_VALUE
            ) {
                return null
            }
            if (expectedAction == "install" &&
                result.optString("packageSpec") != expectedPackageSpec
            ) {
                return null
            }
            if ((expectedAction == "remove" || expectedAction == "cleanup-removed") && result.optString("packageId") != expectedPackageId) {
                return null
            }
            if (expectedAction == "run-cli" && result.optString("bin") != expectedBin) {
                return null
            }
            if (expectedAction == "run-cli" &&
                (expectedPackageId == null || result.optString("packageId") != expectedPackageId)
            ) {
                return null
            }
            mapOf(
                "kind" to 3,
                "requestId" to id,
                "generation" to expectedGeneration,
                "detail" to payload,
                "exitCode" to result.getInt("exitCode"),
                "elapsedMs" to 0L,
                "errorCode" to null,
                "processExitRecovered" to true,
            )
        } catch (_: Exception) {
            null
        } finally {
            if (output.exists()) output.delete()
        }
    }

    private fun readBoundedText(file: File): String? {
        if (!file.isFile || file.length() > MAX_PACKAGE_RESULT_BYTES) return null
        val bytes = ByteArrayOutputStream()
        FileInputStream(file).use { source ->
            val buffer = ByteArray(8192)
            while (true) {
                val count = source.read(buffer)
                if (count == -1) break
                if (bytes.size() > MAX_PACKAGE_RESULT_BYTES - count) return null
                bytes.write(buffer, 0, count)
            }
        }
        return String(bytes.toByteArray(), Charsets.UTF_8)
    }

    private fun onEvent(event: Message): Boolean {
        if (pending == null || event.arg1 != requestId) return true
        val data = event.data
        val eventGeneration = data.getString("generation") ?: return true
        if (generation == null && (event.what == 2 || event.what == 4 || event.what == 10)) {
            generation = eventGeneration
        }
        if (eventGeneration != generation) return true
        val payload: Map<String, Any?> = mapOf(
            "kind" to event.what,
            "requestId" to event.arg1,
            "generation" to eventGeneration,
            "detail" to data.getString("detail"),
            "exitCode" to data.getInt("exitCode"),
            "elapsedMs" to data.getLong("elapsedMs"),
            "errorCode" to data.getString("errorCode"),
            "willClose" to data.getBoolean("willClose", false),
        )
        channel.invokeMethod("event", payload)
        if (event.what == 3 || event.what == 4 || event.what == 10) terminal = payload
        val willClose = data.getBoolean("willClose", false)
        when (event.what) {
            3, 4, 10 -> if (!willClose) completeTerminal(payload)
        }
        return true
    }

    private fun completeTerminal(payload: Map<String, Any?>) {
        if (payload["kind"] == 3 || payload["kind"] == 10) {
            pending?.success(payload)
            clear()
        } else {
            finishError(
                payload["errorCode"] as? String ?: "nodeFailure",
                payload["detail"] as? String ?: "Node failed",
            )
        }
    }

    private fun controlRequest(what: Int, id: Int): Message =
        Message.obtain(null, what, id, 0).apply {
            replyTo = incoming
            data = Bundle().apply {
                generation?.let { putString("generation", it) }
            }
        }

    private fun timeoutRequest(id: Int, timeoutMs: Int) {
        if (pending == null || requestId != id) return
        val completed = terminal
        if (completed != null && completed["willClose"] == true) {
            completeTerminal(completed)
            return
        }
        if (recovering) {
            finishError("outcomeUnknown", "Node probe disconnected before its result was recovered")
            return
        }
        val service = remote
        if (service == null) {
            finishError("timeout", "Node probe did not finish in ${timeoutMs / 1000} seconds")
            return
        }
        try {
            service.send(controlRequest(SERVICE_CANCEL, id))
        } catch (_: RemoteException) {
            // The service may already be exiting; the bounded fallback reports uncertainty.
        }
        handler.postDelayed({
            if (pending == null || requestId != id) return@postDelayed
            try {
                remote?.send(controlRequest(SERVICE_CRASH, id))
            } catch (_: RemoteException) {
                // The process may already have died; wait once more for onServiceDisconnected.
            }
            handler.postDelayed({
                if (pending != null && requestId == id) {
                    finishError(
                        "outcomeUnknown",
                        "Node probe timed out and its final operation state is unknown",
                    )
                }
            }, 1000)
        }, 1000)
    }

    private fun finishError(code: String, message: String) {
        pending?.error(code, message, null)
        clear()
    }

    private fun isPinnedPackageSpec(value: String?): Boolean =
        value != null && value.length <= 256 && value.matches(
            Regex("(?:@[a-z0-9][a-z0-9._~-]*/)?[a-z0-9][a-z0-9._~-]*@\\d+\\.\\d+\\.\\d+(?:-[0-9A-Za-z.-]+)?(?:\\+[0-9A-Za-z.-]+)?"),
        )

    private fun isValidPackageBin(value: String?): Boolean =
        value != null && value.matches(Regex("[a-z0-9][a-z0-9._-]{0,127}"))

    private fun isValidPackageId(value: String?): Boolean =
        value != null && value.matches(Regex("[0-9]+-[a-f0-9]{8}"))

    private fun clear() {
        pending = null
        terminal = null
        cancellation.clear()
        recovering = false
        generation = null
        remote = null
        delayMs = 0
        fail = false
        command = 1
        entrypoint = "a3-fixed"
        npmAction = null
        packageSpec = null
        packageId = null
        packageCliBin = null
        cliArgsJson = null
        profileRef = null
        draftId = null
        expectedGeneration = null
        if (bound) {
            context.unbindService(this)
            bound = false
        }
    }

    fun close() {
        if (pending != null) {
            try {
                remote?.send(controlRequest(SERVICE_CANCEL, requestId))
            } catch (_: RemoteException) {
                // The Service is already gone; the pending result remains unknown.
            }
            finishError("outcomeUnknown", "Flutter engine closed during Node run")
        }
        channel.setMethodCallHandler(null)
    }
}
