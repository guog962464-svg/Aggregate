#pragma once
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace aggregate_node {

inline bool is_pipe_end(int fd, int mode) {
  struct stat info;
  int flags = fcntl(fd, F_GETFL);
  return fd > STDERR_FILENO && flags != -1 && (flags & O_ACCMODE) == mode &&
         fstat(fd, &info) == 0 && S_ISFIFO(info.st_mode);
}

// The caller owns these descriptors. Validate all three before changing
// process-wide stdio. A failed dup2 is terminal for this one-shot process.
inline bool connect_stdio(int input, int output, int diagnostic) {
  return output != diagnostic && is_pipe_end(input, O_RDONLY) &&
         is_pipe_end(output, O_WRONLY) && is_pipe_end(diagnostic, O_WRONLY) &&
         dup2(input, STDIN_FILENO) >= 0 && dup2(output, STDOUT_FILENO) >= 0 &&
         dup2(diagnostic, STDERR_FILENO) >= 0;
}

}  // namespace aggregate_node
