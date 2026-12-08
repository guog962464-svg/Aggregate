package io.github.guog962464.aggregate.uidprobe;
import android.app.Service;
import android.os.*;
import android.content.*;
import java.io.*;
public class Worker extends Service {
 private static native int runNode(int fd);
 public IBinder onBind(Intent i) {
  return new Binder(){
   protected boolean onTransact(int code,Parcel q,Parcel r,int flags) {
    String path=q.readString();
    ParcelFileDescriptor fd=q.readTypedObject(ParcelFileDescriptor.CREATOR);
    int direct=-1,passed=-1;
    try(FileInputStream f=new FileInputStream(path)){direct=f.read();}catch(IOException|SecurityException ignored){}
    try (ParcelFileDescriptor script = fd) { System.loadLibrary("uidnode"); passed = runNode(script.getFd()); } catch (IOException | LinkageError e) { android.util.Log.e("AggregateUidProbe", "Node worker failed", e); }
    r.writeInt(android.os.Process.myUid()); r.writeInt(direct); r.writeInt(passed);
    return true;
   }
  };
 }
}
