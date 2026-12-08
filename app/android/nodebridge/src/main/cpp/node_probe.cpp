#include <jni.h>
#include <node.h>

#include "stdio_pipes.h"

#include <sys/ioctl.h>

#include <cerrno>
#include <cstdint>
#include <optional>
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

static bool append_argv(JNIEnv* env, jobjectArray arguments, std::vector<std::string>& args) {
  // POSIX argv requires standard UTF-8, including four-byte characters.
  const auto count = env->GetArrayLength(arguments);
  for (jsize i = 0; i < count; ++i) {
    auto bytes = static_cast<jbyteArray>(env->GetObjectArrayElement(arguments, i));
    if (!bytes) return false;
    const auto size = env->GetArrayLength(bytes);
    auto& arg = args.emplace_back(size, '\0');
    if (size) env->GetByteArrayRegion(bytes, 0, size, reinterpret_cast<jbyte*>(arg.data()));
    env->DeleteLocalRef(bytes);
    if (env->ExceptionCheck()) return false;
  }
  return true;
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
  if (!append_argv(env, arguments, args)) return;
  _exit(start_node(args));
}

extern "C" JNIEXPORT jboolean JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeIsolatedCliService_nativeConnectStdio(
    JNIEnv*, jclass, jint input, jint output, jint diagnostic) {
  return aggregate_node::connect_stdio(input, output, diagnostic);
}

static int run_node_environment(const std::vector<std::string>& args,
                                const std::string& source) {
  const auto initialization = node::InitializeOncePerProcess(args, {
      node::ProcessInitializationFlags::kDisableNodeOptionsEnv,
      node::ProcessInitializationFlags::kNoDefaultSignalHandling,
  });
  if (initialization->early_return()) return initialization->exit_code();

  int exit_code = -1;
  {
    std::vector<std::string> errors;
    std::optional<int> requested_exit;
    auto setup = node::CommonEnvironmentSetup::Create(
        initialization->platform(), &errors, initialization->args(),
        initialization->exec_args());
    if (setup) {
      auto* isolate = setup->isolate();
      auto* environment = setup->env();
      v8::Locker locker(isolate);
      v8::Isolate::Scope isolate_scope(isolate);
      v8::HandleScope handle_scope(isolate);
      v8::Context::Scope context_scope(setup->context());
      // Let Node stop executing without running the Android process's libc
      // exit handlers. The Binder transaction still owns the exit receipt.
      node::SetProcessExitHandler(environment, [&](node::Environment* target, int code) {
        requested_exit = code;
        node::Stop(target);
      });
      const auto loaded = node::LoadEnvironment(environment, source.c_str());
      const int loop_exit = loaded.IsEmpty() ? 1 : node::SpinEventLoop(environment).FromMaybe(1);
      exit_code = requested_exit.value_or(loop_exit);
      node::Stop(environment);
    }
  }
  node::TearDownOncePerProcess();
  return exit_code;
}

static int run_isolated_cli(JNIEnv* env, int script, int modules, jobjectArray arguments) {
  constexpr size_t max_script_bytes = 512 * 1024;
  struct stat info{};
  const int flags = fcntl(script, F_GETFL);
  if (script <= STDERR_FILENO || flags < 0 || (flags & O_ACCMODE) != O_RDONLY ||
      fstat(script, &info) != 0 || !S_ISREG(info.st_mode) ||
      info.st_size <= 0 || static_cast<uint64_t>(info.st_size) > max_script_bytes) {
    return -1;
  }
  std::string source(static_cast<size_t>(info.st_size) + 1, '\0');
  size_t offset = 0;
  while (offset < source.size()) {
    const ssize_t count = pread(script, source.data() + offset, source.size() - offset, offset);
    if (count < 0 && errno == EINTR) continue;
    if (count < 0) return -1;
    if (count == 0) break;
    offset += static_cast<size_t>(count);
  }
  if (offset != static_cast<size_t>(info.st_size)) return -1;
  source.resize(offset);
  if (source.find('\0') != std::string::npos) return -1;
  if (modules != -1) {
    constexpr uint64_t max_module_bytes = 16 * 1024 * 1024;
    struct stat module_info{};
    const int module_flags = fcntl(modules, F_GETFL);
    if (modules <= STDERR_FILENO || module_flags < 0 || (module_flags & O_ACCMODE) != O_RDONLY ||
        fstat(modules, &module_info) != 0 || !S_ISREG(module_info.st_mode) ||
        module_info.st_size <= 0 || static_cast<uint64_t>(module_info.st_size) > max_module_bytes ||
        (module_info.st_dev == info.st_dev && module_info.st_ino == info.st_ino)) {
      return -1;
    }
    source.insert(0, "function readSnapshotModules() {\n"
        "  const fs = require('node:fs');\n"
        "  const fd = " + std::to_string(modules) + ";\n"
        "  const expected = " + std::to_string(module_info.st_size) + ";\n"
        "  const bytes = Buffer.alloc(expected + 1);\n"
        "  let size = 0;\n"
        "  while (size < bytes.length) {\n"
        "    const count = fs.readSync(fd, bytes, size, bytes.length - size, size);\n"
        "    if (count === 0) break;\n"
        "    size += count;\n"
        "  }\n"
        "  if (size !== expected) throw new Error('Snapshot module data changed size');\n"
        "  return JSON.parse(new TextDecoder('utf-8', {fatal: true}).decode(bytes.subarray(0, size)));\n"
        "}\n");
  }
  std::vector<std::string> args{"node", "aggregate-isolated-cli"};
  if (!append_argv(env, arguments, args)) return -1;
  return run_node_environment(args, source);
}

extern "C" JNIEXPORT jint JNICALL
Java_io_github_guog962464_aggregate_nodeprobe_NodeIsolatedCliService_nativeRun(
    JNIEnv* env, jclass, jint script, jint modules, jobjectArray arguments) {
  const int code = run_isolated_cli(env, script, modules, arguments);
  close(STDIN_FILENO);
  close(STDOUT_FILENO);
  close(STDERR_FILENO);
  return code;
}
