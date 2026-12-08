package io.github.guog962464.aggregate

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.IBinder
import android.os.ParcelFileDescriptor
import io.github.guog962464.aggregate.nodeprobe.INodeIsolatedCliWorker
import io.github.guog962464.aggregate.nodeprobe.NodeIsolatedCliService
import java.io.File
import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** A fixed integration test of the app's actual isolated Binder service. */
internal object IsolatedCliDeviceProbe {
    private const val script = """
        const {readFileSync} = require('node:fs');
        if (readFileSync(0, 'utf8') !== 'input') throw new Error('stdin mismatch');
        console.log(JSON.stringify([process.getuid(), process.version, ...process.argv.slice(1)]));
        console.error('isolated diagnostic');
        process.exitCode = 23;
    """

    fun run(app: Context): Map<String, Any?> {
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

        val source = File.createTempFile("a4-isolated-cli-", ".js", app.cacheDir)
        val executor = Executors.newFixedThreadPool(3)
        val owned = mutableListOf<ParcelFileDescriptor>()
        var bound = false
        fun pipe() = ParcelFileDescriptor.createPipe().also { owned.addAll(it) }
        try {
            source.writeText(script)
            val scriptFd = ParcelFileDescriptor.open(source, ParcelFileDescriptor.MODE_READ_ONLY)
            owned.add(scriptFd)
            bound = app.bindService(Intent(app, NodeIsolatedCliService::class.java),
                connection, Context.BIND_AUTO_CREATE)
            check(bound) { "Could not bind isolated CLI worker" }
            val worker = ready.get(5, TimeUnit.SECONDS)
            val input = pipe()
            val output = pipe()
            val diagnostic = pipe()
            ParcelFileDescriptor.AutoCloseOutputStream(input[1]).use { it.write("input".toByteArray()) }
            val stdout = executor.submit<String> { readOutput(output[0]) }
            val stderr = executor.submit<String> { readOutput(diagnostic[0]) }
            val workerUid = executor.submit<Int> { worker.workerUid() }.get(5, TimeUnit.SECONDS)
            check(workerUid != app.applicationInfo.uid) { "CLI worker shares the application UID" }
            val transaction = executor.submit<Int> {
                try {
                    worker.run(scriptFd, arrayOf("中文", "😀", "--help"), input[0], output[1], diagnostic[1])
                } finally {
                    output[1].close()
                    diagnostic[1].close()
                }
            }
            val exit = runCatching { transaction.get(10, TimeUnit.SECONDS) }
            return mapOf(
                "exitCode" to exit.getOrNull(),
                "error" to exit.exceptionOrNull()?.let { it.cause?.javaClass?.simpleName ?: it.javaClass.simpleName },
                "appUid" to app.applicationInfo.uid,
                "workerUid" to workerUid,
                "stdout" to stdout.get(3, TimeUnit.SECONDS),
                "stderr" to stderr.get(3, TimeUnit.SECONDS),
            )
        } finally {
            if (bound) runCatching { app.unbindService(connection) }
            for (fd in owned) runCatching { fd.close() }
            executor.shutdownNow()
            source.delete()
        }
    }

    private fun readOutput(fd: ParcelFileDescriptor): String =
        ParcelFileDescriptor.AutoCloseInputStream(fd).use { stream ->
            val bytes = ByteArray(4097)
            var size = 0
            while (size < bytes.size) {
                val count = stream.read(bytes, size, bytes.size - size)
                if (count < 0) break
                size += count
            }
            check(size < bytes.size) { "Worker output exceeds probe limit" }
            String(bytes, 0, size, Charsets.UTF_8)
        }
}
