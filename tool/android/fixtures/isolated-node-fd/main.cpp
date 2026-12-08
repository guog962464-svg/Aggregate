#include <jni.h>
#include <node.h>
#include <string>
#include "stdio_pipes.h"

extern "C" JNIEXPORT jint JNICALL
Java_io_github_guog962464_aggregate_uidprobe_Worker_runNode(JNIEnv*, jclass, jint fd,
                                                        jint input, jint output, jint diagnostic) {
  if (!aggregate_node::connect_stdio(input, output, diagnostic)) return 25;
  std::string program = "const b = require('node:fs').readFileSync(" + std::to_string(fd) +
      "); new (require('node:vm').Script)(b.toString('utf8'), {filename:'aggregate-fixed-fixture.js'}).runInThisContext();";
  char command[] = "aggregate-node";
  char eval[] = "-e";
  char* argv[] = {command, eval, program.data(), nullptr};
  const int exit_code = node::Start(3, argv);
  close(STDIN_FILENO);
  close(STDOUT_FILENO);
  close(STDERR_FILENO);
  return exit_code;
}
