import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:aggregate_contracts/aggregate_contracts.dart';
import 'package:flutter/services.dart';

import 'android_mcp_session.dart';
import 'android_node_probe_client.dart';

/// Opens only a managed package/bin. The platform owns the process and pipes.
final class AndroidNodeStdioClient {
  const AndroidNodeStdioClient();

  Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('available') == true;
    } on MissingPluginException {
      return false;
    }
  }

  static List<String> validateArguments(List<String> input) {
    final args = AndroidNodeProbeClient.checkedCliArguments(input);
    if (args.any((arg) => utf8.decode(utf8.encode(arg)) != arg)) {
      throw const FormatException('启动参数包含无效的 Unicode 字符');
    }
    return args;
  }

  Future<AndroidMcpSession> connect(
    String id,
    NpmCliReference reference, {
    List<String> arguments = const [],
  }) async {
    reference.validate();
    final session = await _channel.invokeMethod<String>('open', {
      'packageId': reference.packageId.value,
      'bin': reference.bin,
      'arguments': validateArguments(arguments),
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
}

const _channel = MethodChannel('aggregate/node_stdio');
const _chunkBytes = 16384;
const _maxQueuedBytes = 10 * 1024 * 1024;

final class _Pipe implements StreamSink<List<int>> {
  _Pipe(this.session) {
    output.onListen = _read;
  }
  final String session;
  final output = StreamController<List<int>>();
  Future<void> _tail = Future.value();
  Future<void>? _closing;
  final _done = Completer<void>();
  var _queued = 0;

  Future<void> _read() async {
    try {
      while (_closing == null) {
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
  Future<void> close() => _closing ??= _release();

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
