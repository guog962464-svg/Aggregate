package io.github.guog962464.aggregate

import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Build
import android.os.IBinder
import android.os.ParcelFileDescriptor
import io.github.guog962464.aggregate.nodeprobe.INodeIsolatedCliWorker
import io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException

/** A fixed integration test of the app's actual isolated Binder service. */
internal object IsolatedCliDeviceProbe {
    class Execution(val runId: String?) {
        private var stopped = false
        private var unbind: (() -> Unit)? = null

        @Volatile var sawOutput = false
        @Volatile var workerForTest: Pair<IBinder, Int>? = null

        @Synchronized fun requireActive() {
            check(!stopped) { "Isolated CLI binding was released" }
        }

        fun attach(release: () -> Unit) {
            val stoppedBeforeAttach = synchronized(this) {
                if (stopped) true else {
                    unbind = release
                    false
                }
            }
            if (stoppedBeforeAttach) release()
        }

        fun release() {
            val action = synchronized(this) {
                stopped = true
                unbind.also { unbind = null }
            }
            action?.invoke()
        }
    }

    private const val script = """
        const fs = require('node:fs');
        try {
          if (fs.readFileSync(0, 'utf8') !== 'input') throw new Error('stdin mismatch');
          fs.writeSync(1, JSON.stringify([process.pid, process.version, ...process.argv.slice(2)]) + '\n');
          fs.writeSync(2, 'isolated diagnostic\n');
          process.exitCode = 23;
        } catch (error) {
          fs.writeSync(2, 'probe error: ' + error.name + ' ' + (error.code || error.message) + '\n');
          process.exitCode = 24;
        }
    """

    fun run(app: Context, mode: String, execution: Execution): Map<String, Any?> {
        if (mode == "snapshot-data") {
            val modules = JSONObject().put("fixture", "x".repeat(768 * 1024)).toString()
            val program = InstalledCliSnapshot.Program(
                "console.log(readSnapshotModules().fixture.length);",
                modules,
            )
            return execute(app, program, emptyArray(), "", execution)
        }
        val program = when (mode) {
            "normal" -> script
            "exit" -> """
                const fs = require('node:fs');
                fs.writeSync(1, 'before exit\n');
                process.exit(17);
                fs.writeSync(1, 'after exit\n');
            """
            "wait" -> """
                require('node:fs').writeSync(1, 'ready\n');
                setTimeout(() => { process.exitCode = 42; }, 20000);
            """
            "throw" -> """
                require('node:fs').writeSync(1, 'before exception\n');
                setImmediate(() => { throw new Error('isolated probe exception'); });
            """
            else -> throw IllegalArgumentException("Unknown isolated CLI probe mode")
        }
        return execute(app, InstalledCliSnapshot.Program(program), arrayOf("中文", "😀", "--help"), "input", execution)
    }

    class InvalidInstalledPackage : IllegalArgumentException("Installed CLI did not match its snapshot")

    fun runInstalled(app: Context, packageId: String, bin: String, args: Array<String>,
            execution: Execution): Map<String, Any?> {
        val program = try {
            InstalledCliSnapshot.read(app, packageId, bin)
        } catch (_: Exception) {
            throw InvalidInstalledPackage()
        }
        val receipt = execute(
            app, program, args, "", execution, timeoutMs = INSTALLED_CLI_TIMEOUT_MS.toLong(),
        )
        val exitCode = receipt["exitCode"] as? Int
        check(exitCode != null && exitCode >= 0) { "No valid isolated CLI exit receipt" }
        return mapOf(
            "kind" to 3,
            "exitCode" to exitCode,
            "detail" to JSONObject(mapOf(
                "action" to "run-cli",
                "packageId" to packageId,
                "bin" to bin,
                "exitCode" to exitCode,
                "stdout" to receipt["stdout"],
                "stderr" to receipt["stderr"],
                "outputTruncated" to false,
            )).toString(),
        )
    }

    private fun execute(
        app: Context,
        program: InstalledCliSnapshot.Program,
        args: Array<String>,
        stdin: String,
        execution: Execution,
        timeoutMs: Long = 10_000,
    ): Map<String, Any?> = program.withDescriptors(app) { scriptFd, modulesFd ->
        val ready = CompletableFuture<INodeIsolatedCliWorker>()
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, binder: IBinder) {
                ready.complete(INodeIsolatedCliWorker.Stub.asInterface(binder))
            }

            override fun onServiceDisconnected(name: ComponentName) = Unit

            override fun onNullBinding(name: ComponentName) {
                ready.completeExceptionally(IllegalStateException("Isolated worker refused binding"))
            }
        }

        val executor = Executors.newFixedThreadPool(3)
        val owned = mutableListOf<ParcelFileDescriptor>()
        fun pipe() = ParcelFileDescriptor.createPipe().also { owned.addAll(it) }
        try {
            val intent = Intent(app, NodeIsolatedCliService::class.java)
            execution.requireActive()
            val bound = if (Build.VERSION.SDK_INT >= 29) {
                app.bindIsolatedService(intent, Context.BIND_AUTO_CREATE, UUID.randomUUID().toString().replace("-", ""),
                    app.mainExecutor, connection)
            } else {
                app.bindService(intent, connection, Context.BIND_AUTO_CREATE)
            }
            check(bound) { "Could not bind isolated CLI worker" }
            execution.attach {
                ready.completeExceptionally(IllegalStateException("Isolated CLI binding was released"))
                runCatching { app.unbindService(connection) }
            }
            val worker = ready.get(5, TimeUnit.SECONDS)
            val input = pipe()
            val output = pipe()
            val diagnostic = pipe()
            ParcelFileDescriptor.AutoCloseOutputStream(input[1]).use { it.write(stdin.toByteArray()) }
            val stdout = executor.submit<String> {
                readOutput(output[0]) { execution.sawOutput = true }
            }
            val stderr = executor.submit<String> { readOutput(diagnostic[0]) }
            val identity = executor.submit<IntArray> { worker.workerIdentity() }.get(5, TimeUnit.SECONDS)
            check(identity.size == 2 && identity[1] > 0) { "Invalid CLI worker identity" }
            val (workerUid, workerPid) = identity
            check(workerUid != app.applicationInfo.uid) { "CLI worker shares the application UID" }
            execution.workerForTest = worker.asBinder() to workerPid
            val startedAt = System.currentTimeMillis()
            val transaction = executor.submit<Int> {
                try {
                    execution.requireActive()
                    worker.run(scriptFd, modulesFd, args, input[0], output[1], diagnostic[1])
                } finally {
                    output[1].close()
                    diagnostic[1].close()
                }
            }
            val exit = runCatching { transaction.get(timeoutMs, TimeUnit.MILLISECONDS) }
            if (exit.exceptionOrNull() is TimeoutException) execution.release()
            mapOf(
                "exitCode" to exit.getOrNull(),
                "error" to exit.exceptionOrNull()?.let { it.cause?.javaClass?.simpleName ?: it.javaClass.simpleName },
                "appUid" to app.applicationInfo.uid,
                "workerUid" to workerUid,
                "workerPid" to workerPid,
                "exitInfo" to if (exit.isFailure) workerExitInfo(app, workerUid, workerPid, startedAt) else null,
                "stdout" to stdout.get(3, TimeUnit.SECONDS),
                "stderr" to stderr.get(3, TimeUnit.SECONDS),
            )
        } finally {
            execution.release()
            for (fd in owned) runCatching { fd.close() }
            executor.shutdownNow()
        }
    }

    private fun workerExitInfo(app: Context, uid: Int, pid: Int, startedAt: Long): Map<String, Int>? {
        if (Build.VERSION.SDK_INT < 30) return null
        val manager = app.getSystemService(ActivityManager::class.java) ?: return null
        // The system records the exit asynchronously. Match this process
        // before unbinding so cleanup cannot supply the diagnostic record.
        repeat(5) {
            val info = runCatching {
                manager.getHistoricalProcessExitReasons(app.packageName, pid, 1)
            }.getOrNull()?.firstOrNull()
            if (info != null && info.realUid == uid && info.timestamp >= startedAt) {
                return mapOf("reason" to info.reason, "status" to info.status)
            }
            Thread.sleep(100)
        }
        return null
    }

    private fun readOutput(fd: ParcelFileDescriptor, onData: () -> Unit = {}): String =
        ParcelFileDescriptor.AutoCloseInputStream(fd).use { stream ->
            val bytes = ByteArray(4097)
            var size = 0
            while (size < bytes.size) {
                val count = stream.read(bytes, size, bytes.size - size)
                if (count < 0) break
                size += count
                onData()
            }
            check(size < bytes.size) { "Worker output exceeds probe limit" }
            String(bytes, 0, size, Charsets.UTF_8)
        }
}
