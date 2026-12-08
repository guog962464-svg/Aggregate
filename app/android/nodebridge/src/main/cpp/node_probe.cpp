#include <jni.h>
#include <node.h>

#include "stdio_pipes.h"

#include <sys/ioctl.h>

#include <string>
#include <vector>

static int start_node(const std::vector<std::string>& arguments) {
  size_t storage_size = 0;
  for (const auto& argument : arguments) storage_size += argument.size() + 1;
  std::string argv_storage;
  argv_storage.reserve(storage_size);
  for (const auto& argument : arguments) {
    argv_storage.append(argument);
    argv_storage.push_back('\0');
  }
  std::vector<char*> argv;
  argv.reserve(arguments.size() + 1);
  size_t argument_offset = 0;
  for (const auto& argument : arguments) {
    argv.push_back(argv_storage.data() + argument_offset);
    argument_offset += argument.size() + 1;
  }
  argv.push_back(nullptr);
  const int result = node::Start(static_cast<int>(argv.size() - 1), argv.data());
  return result;
}

extern "C" JNIEXPORT jstring JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeProbeService_nativeHeaderVersion(
    JNIEnv* env, jclass) {
  return env->NewStringUTF(NODE_VERSION);
}

extern "C" JNIEXPORT jint JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeProbeService_nativeStart(
    JNIEnv* env, jclass, jstring entry, jstring output, jint delay_ms,
    jstring events, jboolean fail, jstring request_file) {
  const char* entry_chars = env->GetStringUTFChars(entry, nullptr);
  const char* output_chars = env->GetStringUTFChars(output, nullptr);
  const char* event_chars = env->GetStringUTFChars(events, nullptr);
  const char* request_chars = env->GetStringUTFChars(request_file, nullptr);
  std::vector<std::string> arguments = {
      "node", entry_chars, output_chars, std::to_string(delay_ms),
      event_chars, fail ? "1" : "0", request_chars};
  env->ReleaseStringUTFChars(entry, entry_chars);
  env->ReleaseStringUTFChars(output, output_chars);
  env->ReleaseStringUTFChars(events, event_chars);
  env->ReleaseStringUTFChars(request_file, request_chars);
  return start_node(arguments);
}

// PTY endpoints belong to the debug-only caller and its one-shot worker.
extern "C" JNIEXPORT jintArray JNICALL
Java_io_github_guog962464_aggregate_NodeStdioChannel_nativeOpenTerminal(
    JNIEnv* env, jobject) {
  int master = posix_openpt(O_RDWR | O_NOCTTY | O_CLOEXEC);
  if (master < 0) return nullptr;
  char path[128];
  if (grantpt(master) != 0 || unlockpt(master) != 0 ||
      ptsname_r(master, path, sizeof(path)) != 0) {
    close(master);
    return nullptr;
  }
  int slave = open(path, O_RDWR | O_NOCTTY | O_CLOEXEC);
  if (slave < 0) {
    close(master);
    return nullptr;
  }
  jintArray result = env->NewIntArray(2);
  if (!result) {
    close(master);
    close(slave);
    return nullptr;
  }
  jint fds[] = {master, slave};
  env->SetIntArrayRegion(result, 0, 2, fds);
  if (env->ExceptionCheck()) {
    close(master);
    close(slave);
    return nullptr;
  }
  return result;
}

extern "C" JNIEXPORT jboolean JNICALL
Java_io_github_guog962464_aggregate_NodeStdioChannel_nativeResizeTerminal(
    JNIEnv*, jobject, jint master, jint columns, jint rows) {
  struct winsize size = {};
  size.ws_col = static_cast<unsigned short>(columns);
  size.ws_row = static_cast<unsigned short>(rows);
  return ioctl(master, TIOCSWINSZ, &size) == 0;
}

extern "C" JNIEXPORT jboolean JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeStdioService_nativeConnectTerminal(
    JNIEnv*, jclass, jint slave) {
  return aggregate_node::connect_terminal(slave);
}

extern "C" JNIEXPORT jboolean JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeStdioService_nativeInterruptTerminal(
    JNIEnv*, jclass) {
  return aggregate_node::interrupt_terminal();
}

// Called only in the dedicated, one-shot :mcp_node service process.
extern "C" JNIEXPORT jboolean JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeStdioService_nativeConnectStdio(
    JNIEnv*, jclass, jint input, jint output, jint diagnostic) {
  return aggregate_node::connect_stdio(input, output, diagnostic);
}

extern "C" JNIEXPORT void JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeStdioService_nativeRun(
    JNIEnv* env, jclass, jstring entry, jstring id, jstring bin, jobjectArray arguments) {
  auto append_string = [&](std::vector<std::string>& args, jstring value) {
    const char* text = env->GetStringUTFChars(value, nullptr);
    if (!text) return false;
    args.emplace_back(text);
    env->ReleaseStringUTFChars(value, text);
    return true;
  };
  std::vector<std::string> args{"node"};
  if (!append_string(args, entry)) return;
  args.emplace_back("--aggregate-stdio");
  if (!append_string(args, id) || !append_string(args, bin)) return;
  // POSIX argv requires standard UTF-8, including four-byte characters.
  const auto count = env->GetArrayLength(arguments);
  for (jsize i = 0; i < count; ++i) {
    auto bytes = static_cast<jbyteArray>(env->GetObjectArrayElement(arguments, i));
    if (!bytes) return;
    const auto size = env->GetArrayLength(bytes);
    auto& arg = args.emplace_back(size, '\0');
    if (size) env->GetByteArrayRegion(bytes, 0, size, reinterpret_cast<jbyte*>(arg.data()));
    env->DeleteLocalRef(bytes);
    if (env->ExceptionCheck()) return;
  }
  _exit(start_node(args));
}
