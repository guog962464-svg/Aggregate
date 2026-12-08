package io.github.guog962464.aggregate.nodeprobe;

import android.os.ParcelFileDescriptor;

// One call per process. A returned value is a Node exit code. A lost Binder
// reply leaves the caller without an exit code.
interface INodeIsolatedCliWorker {
    int[] workerIdentity();
    int run(in ParcelFileDescriptor script, in ParcelFileDescriptor modules, in String[] arguments,
            in ParcelFileDescriptor input, in ParcelFileDescriptor output,
            in ParcelFileDescriptor diagnostic);
}
