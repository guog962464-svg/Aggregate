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
   try(FileOutputStream o=new FileOutputStream(f)){ o.write("const n = require('node:fs').readFileSync(0)[0]; process.stdout.write(Buffer.from([n + 1])); process.stderr.write('E'); process.exitCode = process.version === 'v26.14.0' ? 23 : 24;".getBytes(java.nio.charset.StandardCharsets.UTF_8)); }
   ParcelFileDescriptor fd=ParcelFileDescriptor.open(f,ParcelFileDescriptor.MODE_READ_ONLY);
   if (!bindService(new Intent(this,Worker.class),new ServiceConnection(){
    public void onServiceDisconnected(ComponentName n){}
    public void onServiceConnected(ComponentName n,IBinder remote){
     Parcel q=Parcel.obtain(), r=Parcel.obtain();
     try {
      ParcelFileDescriptor[] input = ParcelFileDescriptor.createPipe();
      ParcelFileDescriptor[] output = ParcelFileDescriptor.createPipe();
      ParcelFileDescriptor[] diagnostic = ParcelFileDescriptor.createPipe();
      int outputByte;
      int error;
      try (OutputStream writer = new ParcelFileDescriptor.AutoCloseOutputStream(input[1])) {
       writer.write('I');
      }
      try (ParcelFileDescriptor readEnd = input[0];
           ParcelFileDescriptor writeEnd = output[1];
           ParcelFileDescriptor errorEnd = diagnostic[1];
           InputStream reader = new ParcelFileDescriptor.AutoCloseInputStream(output[0]);
           InputStream errors = new ParcelFileDescriptor.AutoCloseInputStream(diagnostic[0])) {
      q.writeString(f.getPath());
      q.writeTypedObject(fd,0);
      q.writeTypedObject(readEnd,0);
      q.writeTypedObject(writeEnd,0);
      q.writeTypedObject(errorEnd,0);
      if (!remote.transact(1,q,r,0)) throw new IOException("transaction rejected");
      outputByte = reader.available() == 1 ? reader.read() : -1;
      error = errors.available() == 1 ? errors.read() : -1;
      int uid=r.readInt(), direct=r.readInt(), passed=r.readInt();
      Log.i("AggregateUidProbe","distinct="+(uid!=android.os.Process.myUid())+" direct="+direct+" nodeExit="+passed+" stdout="+outputByte+" stderr="+error);
      }
     } catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
     finally {q.recycle();r.recycle();try{fd.close();}catch(IOException ignored){}}
    }
   },BIND_AUTO_CREATE)) throw new IOException("bind rejected");
  }catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
 }
}
