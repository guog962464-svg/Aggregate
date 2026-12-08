// POSIX host check for the descriptor wiring used by the Android JNI entry.
#include "../src/main/cpp/stdio_pipes.h"
#include <cassert>
#include <cstdlib>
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
    int file = open("/dev/null", O_WRONLY);
    assert(!connect_stdio(in[0], out[1], file));
    close(file);
    assert(connect_stdio(in[0], out[1], diag[1]));
    for (auto pair : {in, out, diag}) { close(pair[0]); close(pair[1]); }
    char byte;
    assert(read(0, &byte, 1) == 1 && write(1, &byte, 1) == 1);
    assert(read(0, &byte, 1) == 0 && write(2, "E", 1) == 1);
    _exit(0);
  }
  close(in[0]); close(out[1]); close(diag[1]);
  assert(write(in[1], "X", 1) == 1);
  close(in[1]);
  char byte;
  assert(read(out[0], &byte, 1) == 1 && byte == 'X');
  assert(read(diag[0], &byte, 1) == 1 && byte == 'E');
  int status;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
}
