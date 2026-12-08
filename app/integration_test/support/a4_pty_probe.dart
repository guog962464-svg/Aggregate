import 'dart:async';
import 'dart:ffi';

/// Exercises libc PTY APIs in the isolated Android app UID. No process is spawned.
Future<void> verifyAndroidPty() async {
  final libc = DynamicLibrary.open('libc.so');
  final openPty = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'posix_openpt',
  );
  final grant = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'grantpt',
  );
  final unlock = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'unlockpt',
  );
  final name = libc
      .lookupFunction<
        Pointer<Uint8> Function(Int32),
        Pointer<Uint8> Function(int)
      >('ptsname');
  final open = libc
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Int32),
        int Function(Pointer<Uint8>, int)
      >('open');
  final close = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'close',
  );
  final isatty = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'isatty',
  );
  final allocate = libc
      .lookupFunction<
        Pointer<Void> Function(IntPtr),
        Pointer<Void> Function(int)
      >('malloc');
  final free = libc
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');
  final tcget = libc
      .lookupFunction<
        Int32 Function(Int32, Pointer<Void>),
        int Function(int, Pointer<Void>)
      >('tcgetattr');
  final makeRaw = libc
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('cfmakeraw');
  final tcset = libc
      .lookupFunction<
        Int32 Function(Int32, Int32, Pointer<Void>),
        int Function(int, int, Pointer<Void>)
      >('tcsetattr');
  final ioctl = libc
      .lookupFunction<
        Int32 Function(Int32, Uint32, Pointer<Void>),
        int Function(int, int, Pointer<Void>)
      >('ioctl');
  final read = libc
      .lookupFunction<
        IntPtr Function(Int32, Pointer<Void>, IntPtr),
        int Function(int, Pointer<Void>, int)
      >('read');
  final write = libc
      .lookupFunction<
        IntPtr Function(Int32, Pointer<Void>, IntPtr),
        int Function(int, Pointer<Void>, int)
      >('write');
  void require(bool condition, String stage) {
    if (!condition) throw StateError('PTY probe failed: $stage');
  }

  const flags = 2 | 0x100 | 0x800; // O_RDWR | O_NOCTTY | O_NONBLOCK
  final master = openPty(flags);
  require(master >= 0, 'posix_openpt');
  var slave = -1;
  final termios = allocate(256);
  final window = allocate(8);
  final bytes = allocate(1);
  try {
    require(
      termios != nullptr && window != nullptr && bytes != nullptr,
      'malloc',
    );
    require(grant(master) == 0, 'grantpt');
    require(unlock(master) == 0, 'unlockpt');
    final path = name(master);
    require(path != nullptr, 'ptsname');
    slave = open(path, flags);
    require(slave >= 0 && isatty(slave) == 1, 'slave open/isatty');
    require(tcget(slave, termios) == 0, 'tcgetattr');
    makeRaw(termios);
    require(tcset(slave, 0, termios) == 0, 'tcsetattr');
    final dimensions = window.cast<Uint16>();
    dimensions[0] = 24;
    dimensions[1] = 80;
    dimensions[2] = 0;
    dimensions[3] = 0;
    require(ioctl(slave, 0x5414, window) == 0, 'TIOCSWINSZ');
    dimensions[0] = 0;
    dimensions[1] = 0;
    require(
      ioctl(master, 0x5413, window) == 0 &&
          dimensions[0] == 24 &&
          dimensions[1] == 80,
      'TIOCGWINSZ',
    );
    Future<void> transfer(int from, int to, int value) async {
      bytes.cast<Uint8>().value = value;
      require(write(from, bytes, 1) == 1, 'PTY write');
      for (var i = 0; i < 50; i++) {
        if (read(to, bytes, 1) == 1) {
          require(bytes.cast<Uint8>().value == value, 'PTY content');
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      throw StateError('PTY read timed out');
    }

    await transfer(master, slave, 65);
    await transfer(slave, master, 66);
  } finally {
    if (slave >= 0) close(slave);
    close(master);
    if (termios != nullptr) free(termios);
    if (window != nullptr) free(window);
    if (bytes != nullptr) free(bytes);
  }
}
