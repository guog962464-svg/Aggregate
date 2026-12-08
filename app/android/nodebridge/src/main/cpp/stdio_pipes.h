#pragma once
#include <fcntl.h>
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

}  // namespace aggregate_node
