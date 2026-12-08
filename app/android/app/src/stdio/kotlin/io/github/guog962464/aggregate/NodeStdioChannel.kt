package io.github.guog962464.aggregate

import android.app.Activity
import android.content.ComponentName
import android.content.pm.ApplicationInfo
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Build
import android.os.Binder
import android.os.DeadObjectException
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor as Fd
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.view.inputmethod.EditorInfo
import io.flutter.embedding.android.FlutterView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.guog962464.aggregate.nodeprobe.INodeStdioWorker
import io.github.guog962464.aggregate.nodeprobe.INodeIsolatedCliWorker
import io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService
import io.github.guog962464.aggregate.nodeprobe.NodeStdioService
import io.github.guog962464.aggregate.nodeprobe.SecondNodeStdioService
import java.io.Closeable
import java.util.UUID
import java.util.concurrent.Executors

/** One process per session. Pull stdout with backpressure and drain stderr separately. */
internal class NodeStdioChannel(context: Context, messenger: BinaryMessenger) {
    private external fun nativeOpenTerminal(): IntArray?
    private external fun nativeResizeTerminal(master: Int, columns: Int, rows: Int): Boolean

    private val activity = context as? Activity
    private val app = context.applicationContext
    private val channel = MethodChannel(messenger, "aggregate/node_stdio")
    private val main = Handler(Looper.getMainLooper())
    private companion object {
        // Shared by Flutter engines in this app process; a closing owner keeps
        // its service until its local endpoints have been reclaimed.
        val slots = StdioWorkerSlots(listOf(NodeStdioService::class.java, SecondNodeStdioService::class.java))
    }

    private val workers = mutableMapOf<String, Worker>()
    private var isolatedCli: IsolatedCliDeviceProbe.Execution? = null
    private val canTestIsolatedCli get() =
        app.packageName == "io.github.guog962464.aggregate.integration" &&
            app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
    private val canRunIsolatedCli get() = canTestIsolatedCli ||
        (BuildConfig.A4_ISOLATED_NODE_RELEASE &&
            app.packageName == "io.github.guog962464.aggregate.integration") ||
        (BuildConfig.A4_NODE_PRODUCT_CANDIDATE &&
            app.packageName == "io.github.guog962464.aggregate")

    init { channel.setMethodCallHandler(::handle) }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "available") return result.success(true)
        if (call.method == "isolatedCliAvailable" || call.method == "isolatedMcpAvailable") {
            val id = call.argument<String>("packageId")
            val bin = call.argument<String>("bin")
            if (!canRunIsolatedCli || id == null || bin == null ||
                (call.method == "isolatedMcpAvailable" && Build.VERSION.SDK_INT < 29)
            ) return result.success(false)
            Thread({
                val available = runCatching { InstalledCliSnapshot.supports(app, id, bin) }.getOrDefault(false)
                main.post { result.success(available) }
            }, "isolated-cli-capability").start()
            return
        }
        if (call.method == "testAwaitIsolatedCliDeath") {
            if (!canTestIsolatedCli) return result.notImplemented()
            val runId = call.argument<String>("runId")
            val active = isolatedCli?.takeIf { runId != null && it.runId == runId }
            val (binder, pid) = active?.workerForTest
                ?: return result.error("unavailable", "No matching isolated CLI worker", null)
            val timeoutMs = call.argument<Int>("timeoutMs") ?: 7000
            if (timeoutMs !in 1..70_000) {
                return result.error("invalidArgument", "Invalid CLI death observation timeout", null)
            }
            var completed = false
            lateinit var timeout: Runnable
            val recipient = IBinder.DeathRecipient {
                main.post {
                    if (!completed) {
                        completed = true
                        main.removeCallbacks(timeout)
                        result.success(pid)
                    }
                }
            }
            timeout = Runnable {
                if (!completed) {
                    completed = true
                    runCatching { binder.unlinkToDeath(recipient, 0) }
                    result.error("timeout", "Isolated CLI Binder death was not observed", null)
                }
            }
            try {
                binder.linkToDeath(recipient, 0)
            } catch (_: DeadObjectException) {
                return result.error("unavailable", "Isolated CLI worker already exited", null)
            }
            main.postDelayed(timeout, timeoutMs.toLong())
            return
        }
        if (call.method == "cancelInstalledIsolatedCli" || call.method == "testIsolatedCliReady") {
            if (!canRunIsolatedCli || (call.method == "testIsolatedCliReady" && !canTestIsolatedCli)) {
                return result.notImplemented()
            }
            val active = isolatedCli
            val id = call.argument<String>("runId")
            if (id == null || active == null || active.runId != id) {
                return result.error("unavailable", "No matching isolated CLI execution", null)
            }
            if (call.method == "testIsolatedCliReady") return result.success(active.sawOutput)
            active.release()
            return result.success(null)
        }
        if (call.method == "testIsolatedCli" || call.method == "runInstalledIsolatedCli") {
            if (!canRunIsolatedCli || (call.method == "testIsolatedCli" && !canTestIsolatedCli)) {
                return result.notImplemented()
            }
            if (isolatedCli != null) return result.error("busy", "Isolated CLI probe is active", null)
            val mode = call.argument<String>("mode") ?: "normal"
            val runId = call.argument<String>("runId")
            val execution = IsolatedCliDeviceProbe.Execution(runId)
            isolatedCli = execution
            Thread({
                val outcome = runCatching {
                    if (call.method == "testIsolatedCli") {
                        IsolatedCliDeviceProbe.run(app, mode, execution)
                    } else {
                        val id = requireNotNull(call.argument<String>("packageId"))
                        val bin = requireNotNull(call.argument<String>("bin"))
                        val args = requireNotNull(call.argument<List<String>>("arguments"))
                        IsolatedCliDeviceProbe.runInstalled(app, id, bin, args.toTypedArray(), execution)
                    }
                }
                main.post {
                    isolatedCli = null
                    outcome.fold(
                        onSuccess = { result.success(it) },
                        onFailure = {
                            if (it is IsolatedCliDeviceProbe.InvalidInstalledPackage) {
                                result.error("invalidArgument", "Installed CLI input rejected before dispatch", null)
                            } else {
                                result.error("outcomeUnknown",
                                    "Isolated CLI did not return a result: ${it.cause?.javaClass?.simpleName ?: it.javaClass.simpleName}", null)
                            }
                        },
                    )
                }
            }, "isolated-cli-device-probe").start()
            return
        }
        if (call.method == "testImeComposition") {
            return commitTestComposition(result)
        }
        if (call.method == "open") {
            val id = call.argument<String>("packageId")
            val bin = call.argument<String>("bin")
            if (id == null || bin == null) return result.error("invalidArgument", "Missing bin", null)
            val args = call.argument<Any>("arguments") ?: emptyList<String>()
            if (args !is List<*> || args.size > 32 || args.any { it !is String }) {
                return result.error("invalidArgument", "Invalid startup arguments", null)
            }
            val terminal = call.argument<Boolean>("terminal") ?: false
            val isolated = call.argument<Boolean>("isolated") ?: false
            if (BuildConfig.A4_REQUIRE_ISOLATED_NPM && !isolated) {
                return result.error("unavailable", "This build requires an isolated Node process", null)
            }
            if (isolated && (terminal || !canRunIsolatedCli || Build.VERSION.SDK_INT < 29)) {
                return result.error("unavailable", "Isolated MCP worker is unavailable", null)
            }
            val session = UUID.randomUUID().toString()
            val service = slots.acquire(session)
                ?: return result.error("stdioCapacity", "All local MCP workers are in use", null)
            val next = Worker(session, service, id, bin, args.map { it as String }.toTypedArray(), terminal, isolated, result)
            workers[session] = next
            next.bind()
            return
        }
        val worker = workers[call.argument<String>("session")]
        if (worker == null) {
            if (call.method == "close") return result.success(null)
            return result.error("closed", "Worker closed", null)
        }
        when (call.method) {
            "read" -> worker.read(result)
            "write" -> worker.write(call.argument<ByteArray>("bytes"), result)
            "resize" -> worker.resize(call.argument<Any>("columns"), call.argument<Any>("rows"), result)
            "interrupt" -> worker.interrupt(result)
            "close" -> worker.release(result)
            else -> result.notImplemented()
        }
    }

    // Exercise the native input connection with a fixed IME composition in
    // the isolated integration APK. Never inject input into another window.
    private fun commitTestComposition(result: MethodChannel.Result) {
        if (app.packageName != "io.github.guog962464.aggregate.integration" ||
            app.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0
        ) return result.notImplemented()

        val view = activity?.currentFocus as? FlutterView
        if (view == null || !view.hasWindowFocus()) {
            return result.error("testFocus", "Isolated Flutter window is not focused", null)
        }
        val connection = view.onCreateInputConnection(EditorInfo())
        if (connection == null ||
            !connection.setComposingText("nihao", 1) ||
            !connection.commitText("你好", 1)
        ) return result.error("testIme", "Native input connection rejected composition", null)
        result.success(null)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        isolatedCli?.release()
        workers.values.toList().forEach { it.release(null) }
    }

    private inner class Worker(val id: String, val service: Class<out NodeStdioService>, val pkg: String, val bin: String, val args: Array<String>, val terminal: Boolean, val isolated: Boolean, var opening: MethodChannel.Result?) : ServiceConnection {
        private val owner = Binder()
        private val control = Executors.newSingleThreadExecutor()
        private val reader = Executors.newSingleThreadExecutor()
        private val writer = Executors.newSingleThreadExecutor()
        private var bound = false
        private val closing = StdioWorkerClose()
        private val disposed get() = closing.started
        private var reading = false
        private var writing = false
        private var remote: INodeStdioWorker? = null
        private var isolatedStarted = false
        @Volatile private var isolatedClosing = false
        private var isolatedDone: Boolean? = null
        private var isolatedClose: ((Boolean) -> Unit)? = null
        private var terminalMaster: Fd? = null
        private var stdin: Fd.AutoCloseOutputStream? = null
        private var stdout: Fd.AutoCloseInputStream? = null
        private var stderr: Fd.AutoCloseInputStream? = null
        private val deadline = Runnable { if (opening != null) release(null) }

        fun bind() {
            bound = try {
                if (isolated && Build.VERSION.SDK_INT >= 29) {
                    app.bindIsolatedService(Intent(app, NodeIsolatedCliService::class.java), Context.BIND_AUTO_CREATE,
                        id.replace("-", ""), app.mainExecutor, this)
                } else {
                    app.bindService(Intent(app, service), this, Context.BIND_AUTO_CREATE)
                }
            } catch (_: RuntimeException) { false }
            if (!bound) release(null) else main.postDelayed(deadline, 5000)
        }

        override fun onServiceConnected(name: ComponentName, binder: IBinder) {
            if (disposed || remote != null || isolatedStarted) return
            if (isolated) {
                isolatedStarted = true
                val api = INodeIsolatedCliWorker.Stub.asInterface(binder)
                openStdio { input, output, diagnostic, ready ->
                    val uid = api.workerIdentity()[0]
                    check(uid != app.applicationInfo.uid) { "MCP worker is not isolated" }
                    val snapshot = InstalledCliSnapshot.read(app, pkg, bin)
                    snapshot.withDescriptors(app) { script, modules ->
                        check(!isolatedClosing) { "MCP worker was unbound" }
                        ready()
                        try {
                            api.run(script, modules, args, input, output, diagnostic) >= 0
                        } catch (_: DeadObjectException) {
                            !binder.isBinderAlive
                        }
                    }
                }
                return
            }
            val api = INodeStdioWorker.Stub.asInterface(binder)
            remote = api
            if (terminal) {
                openTerminal(api)
            } else {
                openStdio { input, output, diagnostic, ready ->
                    api.start(owner, pkg, bin, args, input, output, diagnostic)
                    ready()
                    true
                }
            }
        }

        private fun openStdio(start: (Fd, Fd, Fd, () -> Unit) -> Boolean) {
            val owned = mutableListOf<Fd>()
            fun pipe() = Fd.createPipe().also { owned.addAll(it) }
            try {
                val input = pipe()
                val output = pipe()
                val diagnostic = pipe()
                stdin = Fd.AutoCloseOutputStream(input[1])
                stdout = Fd.AutoCloseInputStream(output[0])
                val errors = Fd.AutoCloseInputStream(diagnostic[0])
                stderr = errors
                control.execute {
                    var readySent = false
                    var exitObserved = false
                    try {
                        exitObserved = start(input[0], output[1], diagnostic[1]) {
                            readySent = true
                            main.post {
                                if (!disposed) {
                                    Thread({
                                        try {
                                            val bytes = ByteArray(8192)
                                            while (errors.read(bytes) >= 0) { /* Keep stderr out of MCP. */ }
                                        } catch (_: java.io.IOException) { }
                                    }, "mcp-stderr").start()
                                    main.removeCallbacks(deadline)
                                    opening?.success(id)
                                    opening = null
                                }
                            }
                        }
                    } catch (_: Exception) {
                        // The caller observes startup failure or stdout EOF.
                    } finally {
                        listOf(input[0], output[1], diagnostic[1]).forEach { it.closeQuietly() }
                        if (isolated || !readySent) main.post {
                            if (isolated) {
                                isolatedDone = isolatedDone == true || exitObserved
                                isolatedClose?.invoke(isolatedDone == true)
                            }
                            if (!readySent && opening != null) release(null)
                        }
                    }
                }
            } catch (_: Exception) {
                owned.forEach { it.closeQuietly() }
                release(null)
            }
        }

        private fun openTerminal(api: INodeStdioWorker) {
            val owned = mutableListOf<Fd>()
            try {
                System.loadLibrary("aggregate_node_probe")
                val endpoints = nativeOpenTerminal()
                    ?: throw IllegalStateException("PTY unavailable")
                val master = Fd.adoptFd(endpoints[0]).also { owned.add(it) }
                val slave = Fd.adoptFd(endpoints[1]).also { owned.add(it) }
                terminalMaster = master
                val readEnd = Fd.dup(master.fileDescriptor).also { owned.add(it) }
                stdin = Fd.AutoCloseOutputStream(master)
                stdout = Fd.AutoCloseInputStream(readEnd)
                control.execute {
                    try {
                        api.startTerminal(owner, pkg, bin, args, slave)
                        main.post {
                            if (!disposed) {
                                main.removeCallbacks(deadline)
                                opening?.success(id)
                                opening = null
                            }
                        }
                    } catch (_: Exception) {
                        main.post { release(null) }
                    } finally {
                        slave.closeQuietly()
                    }
                }
            } catch (_: Exception) {
                owned.forEach { it.closeQuietly() }
                release(null)
            } catch (_: LinkageError) {
                owned.forEach { it.closeQuietly() }
                release(null)
            }
        }

        override fun onServiceDisconnected(name: ComponentName) {
            // Preserve buffered stdout after peer exit. Do not auto-bind a new PID.
            unbind()
            if (isolated) {
                isolatedDone = true
                isolatedClose?.invoke(true)
            }
            if (opening != null) release(null)
        }
        override fun onNullBinding(name: ComponentName) = release(null)
        override fun onBindingDied(name: ComponentName) = onServiceDisconnected(name)

        fun read(result: MethodChannel.Result) {
            val source = stdout
            if (disposed || source == null || reading) return result.error("closed", "Cannot read", null)
            reading = true
            reader.execute {
                try {
                    val bytes = ByteArray(16384)
                    val count = if (terminal) {
                        try {
                            Os.read(source.fd, bytes, 0, bytes.size)
                        } catch (failure: ErrnoException) {
                            // The PTY master reports EIO after the last slave closes.
                            if (failure.errno != OsConstants.EIO) throw failure
                            0
                        }
                    } else {
                        source.read(bytes)
                    }
                    main.post { reading = false; result.success(if (count <= 0) null else bytes.copyOf(count)) }
                } catch (_: Exception) {
                    main.post { reading = false; result.error("closed", "Read failed", null) }
                }
            }
        }

        fun write(bytes: ByteArray?, result: MethodChannel.Result) {
            val dest = stdin
            if (disposed || dest == null || writing || bytes == null || bytes.size > 16384) {
                return result.error("invalidWrite", "Cannot write", null)
            }
            writing = true
            writer.execute {
                try {
                    dest.write(bytes)
                    main.post { writing = false; result.success(null) }
                } catch (_: Exception) {
                    main.post { writing = false; result.error("closed", "Write failed", null) }
                }
            }
        }

        fun resize(columns: Any?, rows: Any?, result: MethodChannel.Result) {
            if (columns !is Int || columns !in 1..400 || rows !is Int || rows !in 1..200) {
                return result.error("invalidArgument", "Invalid terminal size", null)
            }
            val master = terminalMaster
            // Binder can disconnect before the reader drains the PTY.
            if (disposed || master == null || opening != null) {
                return result.error("closed", "No active terminal", null)
            }
            if (!nativeResizeTerminal(master.fd, columns, rows)) {
                return result.error("resizeFailed", "Could not resize terminal", null)
            }
            result.success(null)
        }

        fun interrupt(result: MethodChannel.Result) {
            val api = remote
            if (!terminal || disposed || api == null || opening != null || !bound) {
                return result.error("closed", "No active terminal", null)
            }
            control.execute {
                try {
                    api.interruptTerminal(owner)
                    main.post { result.success(null) }
                } catch (_: Exception) {
                    main.post { result.error("interruptFailed", "Could not interrupt terminal", null) }
                }
            }
        }

        private fun unbind() {
            if (bound) {
                bound = false
                if (isolated) isolatedClosing = true
                app.unbindService(this)
            }
        }

        fun release(result: MethodChannel.Result?) {
            val reply = result?.let { pending ->
                { exitUnconfirmed: Boolean ->
                    if (exitUnconfirmed) pending.error("timeout", "Worker exit unconfirmed", null)
                    else pending.success(null)
                }
            }
            if (!closing.request(reply)) return
            if (isolated) isolatedClosing = true
            main.removeCallbacks(deadline)
            opening?.error("unavailable", "Worker could not start", null)
            opening = null
            val api = remote
            // Send EOF first. A peer that ignores EOF is terminated with its owner token.
            stdin?.closeQuietly()
            // Binder transactions have no application-level timeout. Reclaim the
            // local endpoints even if the remote process stops answering.
            fun finish(exitUnconfirmed: Boolean) = closing.finish(exitUnconfirmed) {
                unbind()
                stdout?.closeQuietly()
                stderr?.closeQuietly()
                reader.shutdown()
                writer.shutdown()
                control.shutdown()
                workers.remove(id)
                slots.release(id)
            }
            if (isolated) {
                if (!isolatedStarted || isolatedDone != null) {
                    finish(isolatedDone == false)
                    return
                }
                // The control executor is waiting for the stream's Binder receipt.
                // Close stdin first, then unbind independently of that executor.
                val watchdog = Runnable {
                    isolatedClose = null
                    finish(true)
                }
                isolatedClose = { observed ->
                    main.removeCallbacks(watchdog)
                    isolatedClose = null
                    finish(!observed)
                }
                main.postDelayed(watchdog, 3000)
                main.postDelayed({ unbind() }, 200)
                return
            }
            val watchdog = Runnable { finish(true) }
            main.postDelayed(watchdog, 3000)
            main.postDelayed({
                control.execute {
                    val exitUnconfirmed = try {
                        api?.terminate(owner)
                        false
                    } catch (_: DeadObjectException) {
                        // A worker can die before its terminate reply reaches us.
                        api?.asBinder()?.isBinderAlive == true
                    } catch (_: Exception) {
                        true
                    }
                    main.post {
                        main.removeCallbacks(watchdog)
                        finish(exitUnconfirmed)
                    }
                }
            }, if (api == null) 0L else 200L)
        }
    }
}

private fun Closeable.closeQuietly() { try { close() } catch (_: java.io.IOException) { } }
