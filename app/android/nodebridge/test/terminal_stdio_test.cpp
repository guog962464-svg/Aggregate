// POSIX behavior of attaching a PTY slave to a dedicated worker's stdio.
#include "../src/main/cpp/stdio_pipes.h"
#include <cassert>
#include <cstdlib>
#include <fcntl.h>
#include <termios.h>
#include <sys/wait.h>
#include <unistd.h>

int main() {
  const int master = posix_openpt(O_RDWR | O_NOCTTY);
  assert(master > 2 && grantpt(master) == 0 && unlockpt(master) == 0);
  const char* path = ptsname(master);
  assert(path);
  const int slave = open(path, O_RDWR | O_NOCTTY);
  const int read_only = open(path, O_RDONLY | O_NOCTTY);
  assert(slave > 2 && read_only > 2);
  struct termios settings;
  assert(tcgetattr(slave, &settings) == 0);
  cfmakeraw(&settings);
  assert(tcsetattr(slave, TCSANOW, &settings) == 0);
  const pid_t child = fork();
  assert(child >= 0);
  if (child == 0) {
    const int null_fd = open("/dev/null", O_RDWR);
    assert(null_fd > 2);
    assert(!aggregate_node::connect_terminal(null_fd));
    assert(!aggregate_node::connect_terminal(master));
    assert(!aggregate_node::connect_terminal(read_only));
    assert(aggregate_node::connect_terminal(slave));
    assert(isatty(0) && isatty(1) && isatty(2));
    assert(getsid(0) == getpid());
    assert(tcgetpgrp(0) == getpgrp());
    close(master); close(slave); close(read_only); close(null_fd);
    char c;
    assert(read(0, &c, 1) == 1 && c == 'I');
    assert(write(1, "O", 1) == 1);
    assert(write(2, "E", 1) == 1);
    _exit(0);
  }
  close(slave); close(read_only);
  assert(write(master, "I", 1) == 1);
  char data[2];
  int count = 0;
  while (count < 2) {
    const auto n = read(master, data + count, 2 - count);
    assert(n > 0);
    count += static_cast<int>(n);
  }
  assert(data[0] == 'O' && data[1] == 'E');
  int status;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
  close(master);
}
