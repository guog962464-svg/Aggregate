package io.github.guog962464.aggregate.uidprobe;
import android.app.Activity;
import android.os.*;
import android.content.*;
import android.util.Log;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;
public class Probe extends Activity {
 private static final String MCP_SCRIPT = """
   const lines = require('node:fs').readFileSync(0,'utf8').trim().split('\\n');
   const [init, ready, list, call] = lines.map(JSON.parse);
   if (init.method !== 'initialize' || ready.method !== 'notifications/initialized' ||
       list.method !== 'tools/list' || call.method !== 'tools/call' ||
       call.params.name !== 'echo') { process.exitCode = 24; }
   else {
     const results = [
       [init.id, {protocolVersion: init.params.protocolVersion, serverInfo: {name:'fixture',version:'1'}, capabilities:{tools:{}}}],
       [list.id, {tools:[{name:'echo',inputSchema:{type:'object'}}]}],
       [call.id, {content:[{type:'text',text:'Echo: '+call.params.arguments.message}]}],
     ];
     for (const [id,result] of results) process.stdout.write(JSON.stringify({jsonrpc:'2.0',id,result})+'\\n');
     process.stderr.write('fixture-diagnostic');
     process.exitCode = process.version === 'v26.14.0' ? 23 : 24;
   }
   """;
 private static final String MCP_INPUT = """
   {"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"fixture","version":"1"}}}
   {"jsonrpc":"2.0","method":"notifications/initialized"}
   {"jsonrpc":"2.0","id":2,"method":"tools/list"}
   {"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"echo","arguments":{"message":"binder"}}}
   """;

 public void onCreate(Bundle b) {
  super.onCreate(b);
  try {
   boolean mcp = getIntent().getBooleanExtra("mcp", false);
   File f=new File(getFilesDir(),"sentinel");
   String program = mcp ? MCP_SCRIPT
       : "const n = require('node:fs').readFileSync(0)[0]; process.stdout.write(Buffer.from([n + 1])); process.stderr.write('E'); process.exitCode = process.version === 'v26.14.0' ? 23 : 24;";
   try (FileOutputStream o = new FileOutputStream(f)) { o.write(program.getBytes(StandardCharsets.UTF_8)); }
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
       if (mcp) writer.write(MCP_INPUT.getBytes(StandardCharsets.UTF_8));
       else writer.write('I');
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
      int uid = r.readInt(), direct = r.readInt(), passed = r.readInt();
      if (mcp) {
       String[] lines = readAvailable(reader).split("\n");
       String diagnosticText = readAvailable(errors);
       if (lines.length != 3 || !"fixture-diagnostic".equals(diagnosticText)
           || uid == android.os.Process.myUid() || direct != -1 || passed != 23) {
        throw new IOException("MCP fixture boundary check failed");
       }
       JSONObject init = mcpResult(lines[0], 1);
       JSONObject list = mcpResult(lines[1], 2);
       JSONObject call = mcpResult(lines[2], 3);
       if (!"2024-11-05".equals(init.getString("protocolVersion"))
           || !"echo".equals(list.getJSONArray("tools").getJSONObject(0).getString("name"))
           || !"Echo: binder".equals(call.getJSONArray("content").getJSONObject(0).getString("text"))) {
        throw new IOException("MCP fixture response mismatch");
       }
       Log.i("AggregateUidProbe", "MCP initialize/list/call passed; stderr separate; nodeExit=23");
      } else {
       outputByte = reader.available() == 1 ? reader.read() : -1;
       error = errors.available() == 1 ? errors.read() : -1;
       Log.i("AggregateUidProbe","distinct="+(uid!=android.os.Process.myUid())+" direct="+direct+" nodeExit="+passed+" stdout="+outputByte+" stderr="+error);
      }
      }
     } catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
     finally {q.recycle();r.recycle();try{fd.close();}catch(IOException ignored){}}
    }
   },BIND_AUTO_CREATE)) throw new IOException("bind rejected");
  }catch(Exception e){Log.e("AggregateUidProbe","failure",e);}
 }

 private static String readAvailable(InputStream response) throws IOException {
  int size = response.available();
  if (size <= 0 || size > 4096) throw new IOException("Unexpected fixture output size");
  byte[] bytes = new byte[size];
  new DataInputStream(response).readFully(bytes);
  return new String(bytes, StandardCharsets.UTF_8);
 }

 private static JSONObject mcpResult(String line, int id) throws Exception {
  JSONObject response = new JSONObject(line);
  if (!"2.0".equals(response.getString("jsonrpc")) || response.getInt("id") != id) {
   throw new IOException("Unexpected fixture response envelope");
  }
  return response.getJSONObject("result");
 }
}
