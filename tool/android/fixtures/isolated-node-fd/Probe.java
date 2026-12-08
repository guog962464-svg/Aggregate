package io.github.guog962464.aggregate.uidprobe;
import android.app.Activity;
import android.os.*;
import android.content.*;
import android.util.Log;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
public class Probe extends Activity {
 private static final String MCP_SCRIPT = """
   const reader = require('node:readline').createInterface({input:process.stdin});
   let stage = 0;
   let complete = false;
   const deadline = setTimeout(() => { reader.close(); process.stdin.pause(); }, 6000);
   reader.on('line', line => {
     const request = JSON.parse(line);
     let result;
     switch (stage++) {
       case 0:
         if (request.method !== 'initialize') throw Error('initialize');
         result = {protocolVersion:request.params.protocolVersion,serverInfo:{name:'fixture',version:'1'},capabilities:{tools:{}}};
         break;
       case 1:
         if (request.method !== 'notifications/initialized') throw Error('initialized');
         return;
       case 2:
         if (request.method !== 'tools/list') throw Error('tools/list');
         result = {tools:[{name:'echo',inputSchema:{type:'object'}}]};
         break;
       case 3:
         if (request.method !== 'tools/call' || request.params.name !== 'echo') throw Error('tools/call');
         result = {content:[{type:'text',text:'Echo: '+request.params.arguments.message}]};
         complete = true;
         break;
       default: throw Error('extra request');
     }
     process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:request.id,result})+'\\n');
   });
   reader.on('close', () => {
     clearTimeout(deadline);
     process.stderr.write('fixture-diagnostic');
     process.exitCode = complete && process.version === 'v26.14.0' ? 23 : 24;
   });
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
   boolean cancel = getIntent().getBooleanExtra("cancel", false);
   boolean semver = getIntent().getBooleanExtra("semver", false);
   boolean npm = getIntent().getBooleanExtra("npm", false);
   boolean mcp = npm || getIntent().getBooleanExtra("mcp", false);
   File f=new File(getFilesDir(),"sentinel");
   String program = cancel
       ? "process.stdout.write('ready\\n'); setTimeout(() => process.exit(42), 20000);"
       : mcp ? MCP_SCRIPT
       : "const n = require('node:fs').readFileSync(0)[0]; process.stdout.write(Buffer.from([n + 1])); process.stderr.write('E'); process.exitCode = process.version === 'v26.14.0' ? 23 : 24;";
   try (FileOutputStream o = new FileOutputStream(f)) {
    if (npm || semver) {
     try (InputStream source = getAssets().open(semver ? "semver-bundle.js" : "server-bundle.js")) {
      byte[] chunk = new byte[8192];
      for (int count; (count = source.read(chunk)) != -1;) o.write(chunk, 0, count);
     }
    } else o.write(program.getBytes(StandardCharsets.UTF_8));
   }
   ParcelFileDescriptor fd=ParcelFileDescriptor.open(f,ParcelFileDescriptor.MODE_READ_ONLY);
   if (!bindService(new Intent(this,Worker.class),new ServiceConnection(){
    public void onServiceDisconnected(ComponentName n){}
    public void onServiceConnected(ComponentName n,IBinder remote){
     new Thread(() -> runProbe(remote), "uid-fixture-client").start();
    }
    private void runProbe(IBinder remote) {
     Parcel q=Parcel.obtain(), r=Parcel.obtain();
     try {
      ParcelFileDescriptor[] input = ParcelFileDescriptor.createPipe();
      ParcelFileDescriptor[] output = ParcelFileDescriptor.createPipe();
      ParcelFileDescriptor[] diagnostic = ParcelFileDescriptor.createPipe();
      int outputByte;
      int error;
      if (!mcp) {
       try (OutputStream writer = new ParcelFileDescriptor.AutoCloseOutputStream(input[1])) {
        writer.write('I');
       }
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
      FutureTask<Void> exchange = null;
      if (mcp) {
       exchange = new FutureTask<>(() -> {
        try (OutputStream writer = new ParcelFileDescriptor.AutoCloseOutputStream(input[1])) {
         exchangeMcp(writer, reader, npm);
        }
        return null;
       });
       new Thread(exchange, "mcp-fixture-client").start();
      }
      if (cancel) {
       verifyCancellation(this, remote, q, reader);
       return;
      }
      if (!remote.transact(1,q,r,0)) throw new IOException("transaction rejected");
      int uid = r.readInt(), direct = r.readInt(), passed = r.readInt();
      if (mcp) {
       exchange.get(7, TimeUnit.SECONDS);
       String diagnosticText = readAvailable(errors);
       if (reader.available() != 0 || !"fixture-diagnostic".equals(diagnosticText)
           || uid == android.os.Process.myUid() || direct != -1 || passed != 23) {
        throw new IOException("MCP fixture boundary check failed");
       }
       Log.i("AggregateUidProbe", (npm ? "npm Echo: " : "") + "MCP sequential responses before EOF; stderr separate; nodeExit=23");
      } else if (semver) {
       String stdout = readAvailable(reader);
       if (!"1.2.3\n".equals(stdout) || errors.available() != 0
           || uid == android.os.Process.myUid() || direct != -1 || passed != 0) {
        throw new IOException("semver module fixture result mismatch");
       }
       Log.i("AggregateUidProbe", "semver original bin resolved modules; stdout=1.2.3; nodeExit=0");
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

 private void verifyCancellation(ServiceConnection connection, IBinder remote,
                                 Parcel request, InputStream stdout) throws Exception {
  CountDownLatch died = new CountDownLatch(1);
  IBinder.DeathRecipient recipient = died::countDown;
  remote.linkToDeath(recipient, 0);
  Parcel runRequest = Parcel.obtain(), runReply = Parcel.obtain();
  runRequest.appendFrom(request, 0, request.dataSize());
  runRequest.setDataPosition(0);
  FutureTask<Boolean> run = new FutureTask<>(() -> {
   try { return remote.transact(1, runRequest, runReply, 0); }
   finally { runRequest.recycle(); runReply.recycle(); }
  });
  new Thread(run, "uid-fixture-transaction").start();
  long started = SystemClock.elapsedRealtime();
  try {
   if (!"ready".equals(readLine(stdout))) throw new IOException("Node did not report readiness");
   Log.i("AggregateUidProbe", "cancel: Node ready; unbinding");
  } finally {
   unbindService(connection);
  }
  try {
   run.get(14, TimeUnit.SECONDS);
  } catch (ExecutionException failure) {
   long elapsed = SystemClock.elapsedRealtime() - started;
   boolean disconnected = died.await(2, TimeUnit.SECONDS);
   if (failure.getCause() instanceof DeadObjectException && !remote.isBinderAlive() && elapsed < 16000) {
    Log.i("AggregateUidProbe", "cancel passed: Binder unavailable before scheduled exit; ms=" + elapsed
        + "; deathCallback=" + disconnected);
    return;
   }
   Log.e("AggregateUidProbe", "cancel unconfirmed: Binder death=" + disconnected + "; ms=" + elapsed);
   throw failure;
  } finally {
   if (remote.isBinderAlive()) remote.unlinkToDeath(recipient, 0);
  }
  throw new IOException("Worker returned a normal receipt after binding was released");
 }

 private static void exchangeMcp(OutputStream writer, InputStream reader, boolean npm) throws Exception {
  String[] requests = MCP_INPUT.trim().split("\n");
  send(writer, requests[0]);
  JSONObject init = mcpResult(readLine(reader), 1);
  if (npm && !"isolated-everything-echo".equals(init.getJSONObject("serverInfo").getString("name"))) {
   throw new IOException("Unexpected npm server identity");
  }
  send(writer, requests[1]);
  send(writer, requests[2]);
  JSONObject list = mcpResult(readLine(reader), 2);
  send(writer, requests[3]);
  JSONObject call = mcpResult(readLine(reader), 3);
  if (!"2024-11-05".equals(init.getString("protocolVersion"))
      || !"echo".equals(list.getJSONArray("tools").getJSONObject(0).getString("name"))
      || !"Echo: binder".equals(call.getJSONArray("content").getJSONObject(0).getString("text"))) {
   throw new IOException("MCP fixture response mismatch");
  }
 }

 private static void send(OutputStream writer, String line) throws IOException {
  writer.write((line + "\n").getBytes(StandardCharsets.UTF_8));
 }

 private static String readLine(InputStream reader) throws Exception {
  ByteArrayOutputStream line = new ByteArrayOutputStream();
  long deadline = SystemClock.elapsedRealtime() + 2000;
  while (SystemClock.elapsedRealtime() < deadline && line.size() < 4096) {
   if (reader.available() == 0) {
    Thread.sleep(10);
    continue;
   }
   int value = reader.read();
   if (value == '\n') return new String(line.toByteArray(), StandardCharsets.UTF_8);
   if (value < 0) break;
   line.write(value);
  }
  throw new IOException("Missing complete MCP response before deadline");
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
