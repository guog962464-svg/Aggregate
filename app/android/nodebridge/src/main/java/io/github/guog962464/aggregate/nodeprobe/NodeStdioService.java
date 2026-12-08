package io.github.guog962464.aggregate.nodeprobe;

import android.app.Service;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.os.Binder;
import android.os.IBinder;
import android.os.ParcelFileDescriptor;
import android.os.Process;
import android.os.RemoteException;
import android.system.Os;
import android.util.Log;

import io.github.guog962464.aggregate.nodebridge.BuildConfig;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;

/** Embedded Node worker. Its descriptors and process lifetime belong to one MCP session. */
public class NodeStdioService extends Service {
    private static final AtomicReference<IBinder> owner = new AtomicReference<>();
    private static volatile IBinder terminalOwner;
    private static volatile boolean terminalConnected;
    private static native boolean nativeConnectStdio(int input, int output, int diagnostic);
    private static native boolean nativeConnectTerminal(int slave);
    private static native boolean nativeInterruptTerminal();
    private static native void nativeRun(String entry, String id, String bin, byte[][] arguments);

    private void requireClient() {
        boolean debuggable = (getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0;
        boolean isolatedRelease = BuildConfig.A4_ISOLATED_NODE_RELEASE &&
                "io.github.guog962464.aggregate.integration".equals(getPackageName());
        if (BuildConfig.A4_REQUIRE_ISOLATED_NPM ||
                Binder.getCallingUid() != Process.myUid() || !(debuggable || isolatedRelease)) {
            throw new SecurityException("Local Node worker unavailable");
        }
    }

    private final INodeStdioWorker.Stub worker = new INodeStdioWorker.Stub() {
        @Override public void start(IBinder token, String id, String bin, String[] arguments, ParcelFileDescriptor input,
                ParcelFileDescriptor output, ParcelFileDescriptor diagnostic) throws RemoteException {
            boolean handedOff = false;
            try {
                requireClient();
                if (token == null || id == null || id.length() > 128 || !id.matches("[0-9]+-[a-f0-9]{8}") ||
                        bin == null || !bin.matches("[a-z0-9][a-z0-9._-]{0,127}") ||
                        input == null || output == null || diagnostic == null) {
                    throw new IllegalArgumentException("Invalid stdio worker request");
                }
                final byte[][] argv = encodeArguments(arguments);
                if (!owner.compareAndSet(null, token)) throw new IllegalStateException("Worker busy");
                IBinder.DeathRecipient death = () -> stopOwnedWorker(token);
                try {
                    token.linkToDeath(death, 0);
                    new Thread(() -> runWorker(id, bin, argv, input, output, diagnostic, false), "mcp-node").start();
                } catch (RemoteException | RuntimeException | Error failure) {
                    owner.compareAndSet(token, null);
                    throw failure;
                }
                handedOff = true;
            } finally {
                if (!handedOff) {
                    close(input);
                    close(output);
                    close(diagnostic);
                }
            }
        }

        @Override public void startTerminal(IBinder token, String id, String bin,
                String[] arguments, ParcelFileDescriptor slave) throws RemoteException {
            boolean handedOff = false;
            try {
                requireClient();
                if (token == null || id == null || id.length() > 128 || !id.matches("[0-9]+-[a-f0-9]{8}") ||
                        bin == null || !bin.matches("[a-z0-9][a-z0-9._-]{0,127}") || slave == null) {
                    throw new IllegalArgumentException("Invalid terminal worker request");
                }
                final byte[][] argv = encodeArguments(arguments);
                if (!owner.compareAndSet(null, token)) throw new IllegalStateException("Worker busy");
                IBinder.DeathRecipient death = () -> stopOwnedWorker(token);
                try {
                    token.linkToDeath(death, 0);
                    terminalOwner = token;
                    new Thread(() -> runWorker(id, bin, argv, slave, null, null, true), "terminal-node").start();
                } catch (RemoteException | RuntimeException | Error failure) {
                    terminalOwner = null;
                    owner.compareAndSet(token, null);
                    throw failure;
                }
                handedOff = true;
            } finally {
                if (!handedOff) close(slave);
            }
        }

        @Override public void interruptTerminal(IBinder token) {
            requireClient();
            if (token == null || !terminalConnected || !token.equals(terminalOwner) || !token.equals(owner.get())) {
                throw new IllegalStateException("Terminal worker is not owned by this caller");
            }
            if (!nativeInterruptTerminal()) {
                throw new IllegalStateException("Could not interrupt the terminal foreground group");
            }
        }

        @Override public void terminate(IBinder token) {
            requireClient();
            stopOwnedWorker(token);
        }
    };

    private static void stopOwnedWorker(IBinder token) {
        if (token != null && token.equals(owner.get())) Process.killProcess(Process.myPid());
    }

    static byte[][] encodeArguments(String[] args) {
        if (args == null || args.length > 32) throw new IllegalArgumentException("Invalid argv");
        byte[][] bytes = new byte[args.length][];
        int total = 0;
        for (int i = 0; i < args.length; ++i) {
            String arg = args[i];
            if (arg == null || arg.length() > 2048 || arg.indexOf(0) >= 0 ||
                    (total += arg.length()) > 8192 || !StandardCharsets.UTF_8.newEncoder().canEncode(arg)) {
                throw new IllegalArgumentException("Invalid argv");
            }
            bytes[i] = arg.getBytes(StandardCharsets.UTF_8);
        }
        return bytes;
    }

    private void runWorker(String id, String bin, byte[][] arguments, ParcelFileDescriptor input,
            ParcelFileDescriptor output, ParcelFileDescriptor diagnostic, boolean terminal) {
        try {
            File dir = getFilesDir().getCanonicalFile();
            File entry = new File(dir, "aggregate-stdio-worker.cjs");
            File temporary = File.createTempFile("stdio-", ".tmp", dir);
            try {
                try (InputStream source = getAssets().open("a4-user-package-probe.js");
                        FileOutputStream dest = new FileOutputStream(temporary)) {
                    byte[] buf = new byte[8192];
                    int n;
                    while ((n = source.read(buf)) != -1) dest.write(buf, 0, n);
                }
                Os.rename(temporary.getPath(), entry.getPath());
            } finally {
                temporary.delete();
            }
            System.loadLibrary("aggregate_node_probe");
            boolean connected = terminal ? nativeConnectTerminal(input.getFd()) :
                    nativeConnectStdio(input.getFd(), output.getFd(), diagnostic.getFd());
            if (!connected) throw new IOException("Invalid worker descriptors");
            if (terminal) terminalConnected = true;
            close(input);
            close(output);
            close(diagnostic);
            nativeRun(entry.getPath(), id, bin, arguments);
        } catch (Exception | LinkageError e) {
            Log.w("NodeStdio", "Worker startup failed: " + e.getClass().getSimpleName());
        } finally {
            // node::Start is one-shot. Never re-enter Node in this PID.
            close(input);
            close(output);
            close(diagnostic);
            Process.killProcess(Process.myPid());
        }
    }

    private static void close(ParcelFileDescriptor fd) {
        if (fd != null) try { fd.close(); } catch (IOException ignored) { }
    }

    @Override public IBinder onBind(Intent intent) { return worker; }

    // Unbind has no owner token; only terminate(owner) and owner death may force-stop.
}
