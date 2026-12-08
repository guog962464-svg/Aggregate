#include <jni.h>
#include <node.h>
#include <string>

extern "C" JNIEXPORT jint JNICALL
Java_io_github_guog962464_aggregate_uidprobe_Worker_runNode(JNIEnv*, jclass, jint fd) {
  std::string program = "const b = require('node:fs').readFileSync(" + std::to_string(fd) +
      "); new (require('node:vm').Script)(b.toString('utf8'), {filename:'aggregate-fixed-fixture.js'}).runInThisContext();";
  char command[] = "aggregate-node";
  char eval[] = "-e";
  char* argv[] = {command, eval, program.data(), nullptr};
  return node::Start(3, argv);
}
