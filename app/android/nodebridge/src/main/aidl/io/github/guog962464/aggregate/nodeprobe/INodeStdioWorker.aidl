package io.github.guog962464.aggregate.nodeprobe;

import android.os.ParcelFileDescriptor;

// Each worker process serves one installed bin. The caller owns the other
// ends of these pipes. Closing its input requests graceful shutdown.
interface INodeStdioWorker {
    void start(IBinder owner, String packageId, String bin, in String[] arguments, in ParcelFileDescriptor input,
            in ParcelFileDescriptor output, in ParcelFileDescriptor diagnostic);
    void startTerminal(IBinder owner, String packageId, String bin, in String[] arguments,
            in ParcelFileDescriptor slave);
    void terminate(IBinder owner);
    void interruptTerminal(IBinder owner);
}
