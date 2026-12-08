#pragma once
#include <fcntl.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace aggregate_node {

inline bool is_pipe_end(int fd, int mode, struct stat& info) {
  int flags = fcntl(fd, F_GETFL);
  return fd > STDERR_FILENO && flags != -1 && (flags & O_ACCMODE) == mode &&
         fstat(fd, &info) == 0 && S_ISFIFO(info.st_mode);
}

inline bool same_pipe(const struct stat& a, const struct stat& b) {
  return a.st_dev == b.st_dev && a.st_ino == b.st_ino;
}

// The caller owns these descriptors. Validate all three before changing
// process-wide stdio. A failed dup2 is terminal for this one-shot process.
inline bool connect_stdio(int input, int output, int diagnostic) {
  struct stat i, o, e;
  return is_pipe_end(input, O_RDONLY, i) && is_pipe_end(output, O_WRONLY, o) &&
         is_pipe_end(diagnostic, O_WRONLY, e) && !same_pipe(i, o) &&
         !same_pipe(i, e) && !same_pipe(o, e) &&
         dup2(input, STDIN_FILENO) >= 0 && dup2(output, STDOUT_FILENO) >= 0 &&
         dup2(diagnostic, STDERR_FILENO) >= 0;
}

// Attach a PTY slave in a dedicated worker process. The caller owns the
// descriptor; process-wide stdio is changed only after validation succeeds.
// A failed dup2 requires the one-shot worker to exit.
inline bool connect_terminal(int slave) {
  const int flags = fcntl(slave, F_GETFL);
  char path[128];
  if (slave <= STDERR_FILENO || flags == -1 || (flags & O_ACCMODE) != O_RDWR ||
      !isatty(slave) || ptsname_r(slave, path, sizeof(path)) == 0 ||
      ttyname_r(slave, path, sizeof(path)) != 0) {
    return false;
  }
#if defined(__APPLE__)
  if (strncmp(path, "/dev/ttys", 9) != 0) return false;
#else
  if (strncmp(path, "/dev/pts/", 9) != 0) return false;
#endif
  // Only the dedicated worker enters a new session. Never take a terminal
  // away from another session; TIOCSCTTY with argument zero refuses that.
  if (setsid() == -1 || ioctl(slave, TIOCSCTTY, 0) != 0 ||
      tcgetpgrp(slave) != getpgrp()) {
    return false;
  }
  return dup2(slave, STDIN_FILENO) >= 0 &&
         dup2(slave, STDOUT_FILENO) >= 0 &&
         dup2(slave, STDERR_FILENO) >= 0;
}

inline bool interrupt_terminal() {
  if (getsid(0) != getpid()) return false;
  const pid_t foreground = tcgetpgrp(STDIN_FILENO);
  return foreground > 1 && kill(-foreground, SIGINT) == 0;
}

}  // namespace aggregate_node
