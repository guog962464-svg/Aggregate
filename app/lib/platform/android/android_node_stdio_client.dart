import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';

import 'android_mcp_session.dart';
import 'android_node_probe_client.dart';

/// Opens only a managed package/bin. The platform owns the process and pipes.
final class AndroidNodeStdioClient {
  const AndroidNodeStdioClient({this.requireIsolation = false});

  final bool requireIsolation;

  Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('available') == true;
    } on MissingPluginException {
      return false;
    }
  }

  static List<String> validateArguments(List<String> input) =>
      AndroidNodeProbeClient.checkedCliArguments(input);

  Future<AndroidNodeTerminal> openTerminal(
    NpmCliReference reference, {
    List<String> arguments = const [],
  }) async {
    if (requireIsolation) {
      throw UnsupportedError('当前构建要求独立运行，不能打开本机交互终端。请在运行页选择单次运行。');
    }
    reference.validate();
    final session = await _channel.invokeMethod<String>('open', {
      'packageId': reference.packageId.value,
      'bin': reference.bin,
      'arguments': validateArguments(arguments),
      'terminal': true,
    });
    if (session == null || session.isEmpty) throw StateError('本机终端未启动');
    return AndroidNodeTerminal._(_Pipe(session));
  }

  Future<AndroidMcpSession> connect(
    String id,
    NpmCliReference reference, {
    List<String> arguments = const [],
  }) async {
    reference.validate();
    final isolated =
        (requireIsolation ||
            const bool.fromEnvironment('A4_ISOLATED_NPM_MCP')) &&
        await _canIsolate(reference);
    if (requireIsolation && !isolated) {
      throw const FormatException(AndroidNodeProbeClient.isolationUnavailable);
    }
    final session = await _channel.invokeMethod<String>('open', {
      'packageId': reference.packageId.value,
      'bin': reference.bin,
      'arguments': validateArguments(arguments),
      if (isolated) 'isolated': true,
    });
    if (session == null || session.isEmpty) throw StateError('本机 MCP 未启动');
    final pipe = _Pipe(session);
    return AndroidMcpSession.connectStdio(
      id,
      stdout: pipe.output.stream,
      stdin: pipe,
      closeWorker: pipe.close,
    );
  }

  Future<bool> _canIsolate(NpmCliReference reference) async {
    try {
      return await _channel.invokeMethod<bool>('isolatedMcpAvailable', {
            'packageId': reference.packageId.value,
            'bin': reference.bin,
          }) ==
          true;
    } on MissingPluginException {
      return false;
    }
  }
}

final class AndroidNodeTerminal {
  AndroidNodeTerminal._(this._pipe);
  final _Pipe _pipe;

  Stream<String> get output async* {
    try {
      yield* utf8.decoder.bind(_pipe.output.stream);
    } finally {
      await close();
    }
  }

  Future<void> write(String text) async {
    if (_pipe._closing != null) throw StateError('本机终端已关闭');
    final bytes = Uint8List.fromList(utf8.encode(text));
    for (var i = 0; i < bytes.length; i += _chunkBytes) {
      await _channel.invokeMethod<void>('write', {
        'session': _pipe.session,
        'bytes': Uint8List.sublistView(
          bytes,
          i,
          math.min(i + _chunkBytes, bytes.length),
        ),
      });
    }
  }

  Future<void> resize(int columns, int rows) async {
    if (_pipe._closing != null) return;
    await _channel.invokeMethod<void>('resize', {
      'session': _pipe.session,
      'columns': columns,
      'rows': rows,
    });
  }

  Future<void> interrupt() =>
      _channel.invokeMethod<void>('interrupt', {'session': _pipe.session});

  Future<void> close() => _pipe.close();
}

const _channel = MethodChannel('aggregate/node_stdio');
const _chunkBytes = 16384;
const _maxQueuedBytes = 10 * 1024 * 1024;

final class _Pipe implements StreamSink<List<int>> {
  _Pipe(this.session) {
    output.onListen = _read;
    output.onPause = () {
      _readResume ??= Completer<void>();
    };
    output.onResume = _wakeReader;
  }
  final String session;
  final output = StreamController<List<int>>();
  Future<void> _tail = Future.value();
  Future<void>? _closing;
  final _done = Completer<void>();
  var _queued = 0;
  Completer<void>? _readResume;

  void _wakeReader() {
    final paused = _readResume;
    _readResume = null;
    paused?.complete();
  }

  Future<void> _read() async {
    try {
      while (_closing == null) {
        if (_readResume case final paused?) {
          await paused.future;
          continue;
        }
        final bytes = await _channel.invokeMethod<Uint8List>('read', {
          'session': session,
        });
        if (_closing != null || bytes == null) break;
        if (bytes.isEmpty || bytes.length > _chunkBytes) {
          throw StateError('本机 MCP 输出无效');
        }
        output.add(bytes);
      }
    } catch (error, stack) {
      if (_closing == null) output.addError(error, stack);
    } finally {
      unawaited(output.close());
    }
  }

  @override
  void add(List<int> data) {
    if (_closing != null) throw StateError('本机 MCP 已关闭');
    if (data.isEmpty) return;
    if (data.length > _maxQueuedBytes - _queued) {
      throw StateError('本机 MCP 写入队列已满');
    }
    final frame = Uint8List.fromList(data);
    _queued += frame.length;
    _tail = _tail.then((_) async {
      try {
        for (
          var i = 0;
          i < frame.length && _closing == null;
          i += _chunkBytes
        ) {
          await _channel.invokeMethod<void>('write', {
            'session': session,
            'bytes': Uint8List.sublistView(
              frame,
              i,
              math.min(i + _chunkBytes, frame.length),
            ),
          });
        }
      } catch (error, stack) {
        if (_closing == null && !output.isClosed) {
          output.addError(error, stack);
          unawaited(close()..ignore());
        }
      } finally {
        _queued -= frame.length;
      }
    });
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    if (!output.isClosed) output.addError(error, stackTrace);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final data in stream) {
      add(data);
      await _tail;
    }
  }

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> close() {
    final closing = _closing ??= _release();
    _wakeReader();
    return closing;
  }

  Future<void> _release() async {
    try {
      await _channel
          .invokeMethod<void>('close', {'session': session})
          .timeout(const Duration(seconds: 5));
      _done.complete();
    } catch (error, stack) {
      _done.future.ignore();
      _done.completeError(error, stack);
      rethrow;
    } finally {
      unawaited(output.close());
    }
  }
}
