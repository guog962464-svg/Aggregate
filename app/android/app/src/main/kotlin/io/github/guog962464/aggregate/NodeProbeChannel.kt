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
import java.io.File

/** Debug-only transport to the isolated, one-shot Node experiment. */
internal class NodeProbeChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, ServiceConnection {
    private val channel = MethodChannel(messenger, "aggregate/node_probe")
    private val handler = Handler(Looper.getMainLooper()) { event -> onEvent(event) }
    private val incoming = Messenger(handler)
    private var pending: MethodChannel.Result? = null
    private var terminal: Map<String, Any?>? = null
    private var requestId = 0
    private var generation: String? = null
    private var bound = false
    private var remote: Messenger? = null
    private var delayMs = 0
    private var fail = false
    private var command = 1
    private var entrypoint = "a3-fixed"
    private var npmAction: String? = null
    private var packageSpec: String? = null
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
            if (call.method == "capabilities") {
                result.success(mapOf("packaged" to false, "entrypoints" to emptyList<String>()))
            } else {
                result.error("unavailable", "Node probe is debug-only", null)
            }
            return
        }
        if (call.method == "crash" || call.method == "cancel") {
            val service = remote
            if (pending == null || service == null) {
                result.error("unavailable", "No active Node probe", null)
                return
            }
            try {
                service.send(Message.obtain(null, if (call.method == "cancel") 8 else 6, requestId, 0))
                result.success(null)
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
                    "runInstalledCli" -> {
                        val requestedBin = call.argument<String>("bin")
                        val rawArguments = call.argument<List<*>>("arguments")
                        val arguments = rawArguments?.filterIsInstance<String>()
                        if (!isValidPackageBin(requestedBin) ||
                            rawArguments == null || arguments == null ||
                            arguments.size != rawArguments.size ||
                            arguments.size > 32 ||
                            arguments.any { it.length > 2048 || it.contains('\u0000') } ||
                            arguments.sumOf { it.length } > 8192
                        ) {
                            result.error("invalidArgument", "CLI command or arguments are invalid", null)
                            return
                        }
                        entrypoint = "a4-user-package"
                        npmAction = "run-cli"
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
        pending = result
        terminal = null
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
            npmAction == "run-cli" -> 60_000
            else -> maxOf(15_000, delayMs + 15_000)
        }
        handler.postDelayed({
            if (pending != null && requestId == id) {
                finishError("timeout", "Node probe did not finish in ${timeoutMs / 1000} seconds")
            }
        }, timeoutMs.toLong())
    }

    override fun onServiceConnected(name: ComponentName, binder: IBinder) {
        if (pending == null) return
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
                if (packageCliBin != null) putString("packageCliBin", packageCliBin)
                if (cliArgsJson != null) putString("cliArgsJson", cliArgsJson)
                if (profileRef != null) putString("profileRef", profileRef)
                if (draftId != null) putString("draftId", draftId)
                if (expectedGeneration != null) putString("expectedGeneration", expectedGeneration)
            }
        }
        try {
            remote?.send(request)
        } catch (failure: RemoteException) {
            finishError("transport", failure.message ?: "Node service disconnected")
        }
    }

    override fun onServiceDisconnected(name: ComponentName) {
        remote = null
        val completed = terminal
        if (completed == null) {
            val packageResult = readPackageResultAfterProcessExit()
            if (packageResult != null) {
                pending?.success(packageResult)
                clear()
                return
            }
            finishError("outcomeUnknown", "Node process exited before returning a result")
        } else if (completed["kind"] == 3 || completed["kind"] == 10) {
            pending?.success(completed)
            clear()
        } else {
            finishError(
                completed["errorCode"] as? String ?: "nodeFailure",
                completed["detail"] as? String ?: "Node failed",
            )
        }
    }

    /**
     * `process.exit()` ends the isolated `:node` Android process. The JS entry
     * point writes its terminal result first; recover it here after Binder death.
     */
    private fun readPackageResultAfterProcessExit(): Map<String, Any?>? {
        if (entrypoint != "a4-user-package") return null
        val output = File(context.filesDir, "a3-result.json")
        return try {
            if (!output.isFile) return null
            val payload = output.readText(Charsets.UTF_8)
            val result = JSONObject(payload)
            if (result.optString("action") != npmAction ||
                result.optInt("requestId", -1) != requestId ||
                result.optString("generation") != generation ||
                result.optInt("exitCode", Int.MIN_VALUE) == Int.MIN_VALUE
            ) {
                return null
            }
            if (npmAction == "install" && result.optString("packageSpec") != packageSpec) return null
            if (npmAction == "run-cli" && result.optString("bin") != packageCliBin) return null
            mapOf(
                "kind" to 3,
                "requestId" to requestId,
                "generation" to generation,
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
        )
        channel.invokeMethod("event", payload)
        if (event.what == 3 || event.what == 4 || event.what == 10) terminal = payload
        return true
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

    private fun clear() {
        pending = null
        terminal = null
        generation = null
        remote = null
        delayMs = 0
        fail = false
        command = 1
        entrypoint = "a3-fixed"
        npmAction = null
        packageSpec = null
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
                remote?.send(Message.obtain(null, 8, requestId, 0))
            } catch (_: RemoteException) {
                // The Service is already gone; the pending result remains unknown.
            }
            finishError("outcomeUnknown", "Flutter engine closed during Node run")
        }
        channel.setMethodCallHandler(null)
    }
}
