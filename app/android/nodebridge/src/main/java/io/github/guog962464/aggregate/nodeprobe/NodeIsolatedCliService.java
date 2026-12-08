package io.github.guog962464.aggregate.nodeprobe;

import android.app.Service;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.os.Binder;
import android.os.IBinder;
import android.os.ParcelFileDescriptor;
import android.os.Process;

import io.github.guog962464.aggregate.nodebridge.BuildConfig;

import java.io.IOException;
import java.util.concurrent.atomic.AtomicBoolean;

/** One-shot CLI process. The app supplies a verified script snapshot through Binder. */
public final class NodeIsolatedCliService extends Service {
    private static final AtomicBoolean used = new AtomicBoolean();

    private static native boolean nativeConnectStdio(int input, int output, int diagnostic);
    private static native int nativeRun(int script, int modules, byte[][] arguments);

    private void requireClient() {
        int applicationUid = getApplicationInfo().uid;
        boolean supportedIntegration = "io.github.guog962464.aggregate.integration".equals(getPackageName()) &&
                ((getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0 ||
                BuildConfig.A4_ISOLATED_NODE_RELEASE);
        boolean supportedCandidate = BuildConfig.A4_NODE_PRODUCT_CANDIDATE &&
                "io.github.guog962464.aggregate".equals(getPackageName());
        if (Binder.getCallingUid() != applicationUid || Process.myUid() == applicationUid ||
                !(supportedIntegration || supportedCandidate)) {
            throw new SecurityException("Isolated CLI worker unavailable");
        }
    }

    private final INodeIsolatedCliWorker.Stub worker = new INodeIsolatedCliWorker.Stub() {
        @Override public int[] workerIdentity() {
            requireClient();
            return new int[] {Process.myUid(), Process.myPid()};
        }

        @Override public int run(ParcelFileDescriptor script, ParcelFileDescriptor modules, String[] arguments,
                ParcelFileDescriptor input, ParcelFileDescriptor output,
                ParcelFileDescriptor diagnostic) {
            try (script; modules; input; output; diagnostic) {
                requireClient();
                if (script == null || input == null || output == null || diagnostic == null) {
                    throw new IllegalArgumentException("Missing worker descriptors");
                }
                byte[][] argv = NodeStdioService.encodeArguments(arguments);
                if (!used.compareAndSet(false, true)) {
                    throw new IllegalStateException("Worker already used");
                }
                System.loadLibrary("aggregate_node_probe");
                if (!nativeConnectStdio(input.getFd(), output.getFd(), diagnostic.getFd())) {
                    throw new IllegalArgumentException("Invalid worker descriptors");
                }
                input.close();
                output.close();
                diagnostic.close();
                return nativeRun(script.getFd(), modules == null ? -1 : modules.getFd(), argv);
            } catch (IOException failure) {
                throw new IllegalStateException("Could not close worker descriptors", failure);
            }
        }
    };

    @Override public IBinder onBind(Intent intent) {
        return worker;
    }
}
