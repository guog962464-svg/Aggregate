import 'dart:convert';
import 'dart:io';

import 'package:aggregate/platform/macos/credential_store.dart';

/// Loopback HTTP MCP endpoint that can deny tools/call after discovery succeeds.
class RevocableHttpMcp {
  RevocableHttpMcp._(this.server);
  final HttpServer server;
  static const token = 'fixture-only-mcp-credential';
  static const privateBody = 'fixture-private-server-reply';
  int toolCalls = 0;
  int callStatus = HttpStatus.ok;

  static Future<RevocableHttpMcp> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fixture = RevocableHttpMcp._(server);
    server.listen(fixture._handle);
    return fixture;
  }

  String get url => 'http://127.0.0.1:${server.port}/mcp';

  Future<void> _handle(HttpRequest request) async {
    final res = request.response;
    try {
      if (request.method != 'POST') {
        res.statusCode = HttpStatus.methodNotAllowed;
        return;
      }
      if (request.headers.value(HttpHeaders.authorizationHeader) !=
          'Bearer $token') {
        res.statusCode = HttpStatus.unauthorized;
        return;
      }
      final rpc = jsonDecode(await utf8.decoder.bind(request).join()) as Map;
      if (!rpc.containsKey('id')) {
        res.statusCode = HttpStatus.accepted;
        return;
      }
      if (rpc['method'] == 'tools/call') {
        toolCalls++;
        if (callStatus != HttpStatus.ok) {
          res.statusCode = callStatus;
          res.write(privateBody);
          return;
        }
      }
      final result = switch (rpc['method']) {
        'initialize' => {
          'protocolVersion': rpc['params']['protocolVersion'],
          'capabilities': {'tools': <String, Object?>{}},
          'serverInfo': {'name': 'revocable-http', 'version': '1'},
        },
        'resources/list' => {'resources': <Object>[]},
        'prompts/list' => {'prompts': <Object>[]},
        'tools/list' => {
          'tools': [
            {
              'name': 'weather_echo',
              'description': '天气回显',
              'inputSchema': {
                'type': 'object',
                'properties': {
                  'city': {'type': 'string'},
                },
                'required': ['city'],
              },
            },
          ],
        },
        'tools/call' => {
          'content': [
            {'type': 'text', 'text': rpc['params']['arguments']['city']},
          ],
        },
        _ => null,
      };
      res.headers.contentType = ContentType.json;
      res.write(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': rpc['id'],
          if (result != null)
            'result': result
          else
            'error': {'code': -32601, 'message': 'Method not found'},
        }),
      );
    } finally {
      await res.close();
    }
  }
}

class TestMcpCredentials implements CredentialStore {
  final _values = <String, String>{};
  @override
  Future<void> write(String id, String token) async => _values[id] = token;
  @override
  Future<String?> read(String id) async => _values[id];
  @override
  Future<void> delete(String id) async => _values.remove(id);
}
