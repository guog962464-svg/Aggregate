#include <node_api.h>

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define TRACE_PATH "/data/user/0/io.github.guog962464.aggregate.nodeprobe/files/a3-events.jsonl.signal"
#define MARKER_PATH "/data/user/0/io.github.guog962464.aggregate.nodeprobe/files/a3-sigchain-fault-once.marker"

static uintptr_t handler_address(const struct sigaction *action) {
  uintptr_t address = 0;
  if (action->sa_flags & SA_SIGINFO) {
    memcpy(&address, &action->sa_sigaction, sizeof(address));
  } else {
    memcpy(&address, &action->sa_handler, sizeof(address));
  }
  return address;
}

static int sigchain_mapped(void) {
  FILE *maps = fopen("/proc/self/maps", "r");
  if (maps == NULL) return -1;
  char line[1024];
  int found = 0;
  while (fgets(line, sizeof(line), maps) != NULL) {
    if (strstr(line, "libsigchain") != NULL) {
      found = 1;
      break;
    }
  }
  fclose(maps);
  return found;
}

static int append_snapshot(const char *stage) {
  struct sigaction segv_action;
  struct sigaction bus_action;
  memset(&segv_action, 0, sizeof(segv_action));
  memset(&bus_action, 0, sizeof(bus_action));
  int segv_ok = sigaction(SIGSEGV, NULL, &segv_action) == 0;
  int bus_ok = sigaction(SIGBUS, NULL, &bus_action) == 0;
  Dl_info segv_info;
  Dl_info bus_info;
  memset(&segv_info, 0, sizeof(segv_info));
  memset(&bus_info, 0, sizeof(bus_info));
  uintptr_t segv_handler = segv_ok ? handler_address(&segv_action) : 0;
  uintptr_t bus_handler = bus_ok ? handler_address(&bus_action) : 0;
  int segv_dladdr = segv_handler != 0 && dladdr((void *)segv_handler, &segv_info) != 0;
  int bus_dladdr = bus_handler != 0 && dladdr((void *)bus_handler, &bus_info) != 0;
  FILE *trace = fopen(TRACE_PATH, "a");
  if (trace == NULL) return 0;
  int ok = fprintf(trace,
      "{\"source\":\"node-api-addon\",\"pid\":%ld,\"stage\":\"%s\","
      "\"sigsegvOk\":%s,\"sigsegvFlags\":%d,\"sigsegvHandler\":\"0x%lx\","
      "\"sigsegvModule\":\"%s\",\"sigsegvModuleBase\":\"0x%lx\","
      "\"sigsegvOffset\":\"0x%lx\",\"sigbusOk\":%s,\"sigbusFlags\":%d,"
      "\"sigbusHandler\":\"0x%lx\",\"sigbusModule\":\"%s\","
      "\"sigbusModuleBase\":\"0x%lx\",\"sigbusOffset\":\"0x%lx\","
      "\"libsigchainMapped\":%d}\n",
      (long)getpid(), stage, segv_ok ? "true" : "false", segv_ok ? segv_action.sa_flags : 0,
      (unsigned long)segv_handler, segv_dladdr ? segv_info.dli_fname : "",
      segv_dladdr ? (unsigned long)(uintptr_t)segv_info.dli_fbase : 0,
      segv_dladdr ? (unsigned long)(segv_handler - (uintptr_t)segv_info.dli_fbase) : 0,
      bus_ok ? "true" : "false", bus_ok ? bus_action.sa_flags : 0,
      (unsigned long)bus_handler, bus_dladdr ? bus_info.dli_fname : "",
      bus_dladdr ? (unsigned long)(uintptr_t)bus_info.dli_fbase : 0,
      bus_dladdr ? (unsigned long)(bus_handler - (uintptr_t)bus_info.dli_fbase) : 0,
      sigchain_mapped()) >= 0;
  if (ok && fflush(trace) != 0) ok = 0;
  if (ok && fsync(fileno(trace)) != 0) ok = 0;
  if (fclose(trace) != 0) ok = 0;
  return ok;
}

static void append_fault_state(const char *state, int error_number) {
  FILE *trace = fopen(TRACE_PATH, "a");
  if (trace == NULL) return;
  fprintf(trace, "{\"source\":\"node-api-addon\",\"pid\":%ld,\"faultState\":\"%s\",\"errno\":%d}\n",
          (long)getpid(), state, error_number);
  fflush(trace);
  fsync(fileno(trace));
  fclose(trace);
}

static int append_fault_armed(const volatile uint8_t *address) {
  FILE *trace = fopen(TRACE_PATH, "a");
  if (trace == NULL) return 0;
  int ok = fprintf(trace,
      "{\"source\":\"node-api-addon\",\"pid\":%ld,\"faultState\":\"sync-fault-armed\","
      "\"signal\":\"SIGSEGV\",\"code\":\"SEGV_ACCERR\",\"targetAddress\":\"0x%lx\"}\n",
      (long)getpid(), (unsigned long)(uintptr_t)address) >= 0;
  if (ok && fflush(trace) != 0) ok = 0;
  if (ok && fsync(fileno(trace)) != 0) ok = 0;
  if (fclose(trace) != 0) ok = 0;
  return ok;
}

static void trigger_once_if_unmarked(void) {
  int marker = open(MARKER_PATH, O_WRONLY | O_CREAT | O_EXCL, S_IRUSR | S_IWUSR);
  if (marker < 0) {
    append_fault_state(errno == EEXIST ? "skipped-marker-present" : "skipped-marker-error", errno);
    return;
  }
  const char value[] = "attempted\n";
  if (write(marker, value, sizeof(value) - 1) != (ssize_t)(sizeof(value) - 1) || fsync(marker) != 0) {
    int saved_errno = errno;
    close(marker);
    append_fault_state("skipped-marker-write-error", saved_errno);
    return;
  }
  if (close(marker) != 0) {
    int saved_errno = errno;
    append_fault_state("skipped-marker-close-error", saved_errno);
    return;
  }

  long page_size = sysconf(_SC_PAGESIZE);
  if (page_size <= 0) {
    append_fault_state("skipped-invalid-page-size", errno);
    return;
  }
  void *page = mmap(NULL, (size_t)page_size, PROT_READ | PROT_WRITE,
                    MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (page == MAP_FAILED) {
    append_fault_state("skipped-mmap-error", errno);
    return;
  }
  if (mprotect(page, (size_t)page_size, PROT_NONE) != 0) {
    append_fault_state("skipped-mprotect-error", errno);
    munmap(page, (size_t)page_size);
    return;
  }

  volatile uint8_t *address = (volatile uint8_t *)page;
  if (!append_fault_armed(address)) {
    int saved_errno = errno;
    append_fault_state("skipped-armed-record-error", saved_errno);
    munmap(page, (size_t)page_size);
    return;
  }
  *address = 0x5a;
  append_fault_state("sync-fault-returned", 0);
}

static napi_value get_napi_version(napi_env env, napi_callback_info info) {
  if (append_snapshot("node-running-before-sync-fault")) {
    trigger_once_if_unmarked();
  } else {
    append_fault_state("skipped-snapshot-write-error", errno);
  }
  uint32_t version = 0;
  napi_value result;
  if (napi_get_version(env, &version) != napi_ok ||
      napi_create_uint32(env, version, &result) != napi_ok) {
    return NULL;
  }
  return result;
}

static napi_value initialize(napi_env env, napi_value exports) {
  napi_value function;
  if (napi_create_function(env, "getNapiVersion", NAPI_AUTO_LENGTH,
                           get_napi_version, NULL, &function) != napi_ok ||
      napi_set_named_property(env, exports, "getNapiVersion", function) != napi_ok) {
    return NULL;
  }
  return exports;
}

NAPI_MODULE(a4_boundary_addon, initialize)
