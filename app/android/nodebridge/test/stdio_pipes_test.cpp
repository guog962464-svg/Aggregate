// POSIX host check for the descriptor wiring used by the Android JNI entry.
#include "../src/main/cpp/stdio_pipes.h"
#include <cassert>
#include <cstdlib>
#include <string>
#include <initializer_list>
#include <sys/wait.h>

int main() {
  int in[2], out[2], diag[2];
  assert(pipe(in) == 0 && pipe(out) == 0 && pipe(diag) == 0);
  pid_t child = fork();
  assert(child != -1);
  if (child == 0) {
    using aggregate_node::connect_stdio;
    assert(!connect_stdio(in[1], out[1], diag[1]));
    assert(!connect_stdio(in[0], out[0], diag[1]));
    assert(!connect_stdio(in[0], out[1], out[1]));
    int alias = dup(out[1]);
    assert(alias >= 0 && !connect_stdio(in[0], out[1], alias));
    close(alias);
#ifdef __linux__
    // Android and Linux give both ends of one pipe the same device/inode.
    assert(!connect_stdio(in[0], in[1], diag[1]));
#endif
    // Named FIFOs have stable identity on both Darwin and Linux.
    char dir[] = "/tmp/aggregate-fifo-XXXXXX";
    assert(mkdtemp(dir));
    std::string path = std::string(dir) + "/pipe";
    assert(mkfifo(path.c_str(), 0600) == 0);
    int r = open(path.c_str(), O_RDONLY | O_NONBLOCK);
    int w = open(path.c_str(), O_WRONLY | O_NONBLOCK);
    assert(r >= 0 && w >= 0 && !connect_stdio(r, w, diag[1]));
    close(r); close(w); unlink(path.c_str()); rmdir(dir);
    int file = open("/dev/null", O_WRONLY);
    assert(!connect_stdio(in[0], out[1], file));
    close(file);
    assert(connect_stdio(in[0], out[1], diag[1]));
    for (auto pair : {in, out, diag}) { close(pair[0]); close(pair[1]); }
    char byte;
    assert(read(0, &byte, 1) == 1 && write(1, &byte, 1) == 1);
    close(1);
    assert(read(0, &byte, 1) == 0 && write(2, "E", 1) == 1);
    _exit(0);
  }
  close(in[0]); close(out[1]); close(diag[1]);
  assert(write(in[1], "X", 1) == 1);
  char byte;
  assert(read(out[0], &byte, 1) == 1 && byte == 'X');
  assert(read(out[0], &byte, 1) == 0);  // Child still waits for stdin EOF.
  close(in[1]);
  assert(read(diag[0], &byte, 1) == 1 && byte == 'E');
  int status;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
}
