package io.github.guog962464.aggregate.uidprobe;
import android.app.Activity;
import android.os.*;
import android.content.*;
import android.util.Log;
import java.io.*;
public class Probe extends Activity {
 public void onCreate(Bundle b) {
  super.onCreate(b);
  try {
   File f=new File(getFilesDir(),"sentinel");
   try(FileOutputStream o=new FileOutputStream(f)){ o.write("process.exitCode = process.version === 'v26.14.0' ? 23 : 24;".getBytes(java.nio.charset.StandardCharsets.UTF_8)); }
   ParcelFileDescriptor fd=ParcelFileDescriptor.open(f,ParcelFileDescriptor.MODE_READ_ONLY);
   if (!bindService(new Intent(this,Worker.class),new ServiceConnection(){
    public void onServiceDisconnected(ComponentName n){}
    public void onServiceConnected(ComponentName n,IBinder remote){
     Parcel q=Parcel.obtain(), r=Parcel.obtain();
     try {
      q.writeString(f.getPath());
      q.writeTypedObject(fd,0);
      remote.transact(1,q,r,0);
      int uid=r.readInt(), direct=r.readInt(), passed=r.readInt();
      Log.i("AggregateUidProbe","distinct="+(uid!=android.os.Process.myUid())+" direct="+direct+" nodeExit="+passed);
     } catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
     finally {q.recycle();r.recycle();try{fd.close();}catch(IOException ignored){}}
    }
   },BIND_AUTO_CREATE)) throw new IOException("bind rejected");
  }catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
 }
}
