import 'dart:async';
import 'dart:convert';

import 'package:breadstream_mobile/utils/kinde.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef Call = ({String method, String path, Object? body, String? auth});

/// Control plane stand-in: canned JSON per "METHOD /path", and a log of calls.
class FakeBackend {
  FakeBackend(this.routes);

  final Map<String, Object? Function(Object? body)> routes;
  final calls = <Call>[];

  late final http.Client client = MockClient.streaming((req, stream) async {
    final raw = await stream.bytesToString();
    final path = req.url.path.replaceFirst('/api', '') + (req.url.hasQuery ? '?${req.url.query}' : '');
    final body = raw.isEmpty ? null : jsonDecode(raw);
    calls.add((method: req.method, path: path, body: body, auth: req.headers['Authorization']));
    if (path.endsWith('/events')) {
      return http.StreamedResponse(
        StreamController<List<int>>().stream,
        200,
        headers: {'content-type': 'text/event-stream'},
      );
    }
    final handler = routes['${req.method} $path'] ?? routes['${req.method} ${path.split('?').first}'];
    final result = handler == null ? const Failure(404, 'not found') : handler(body);
    final (status, payload) = result is Failure
        ? (result.status, jsonEncode({'error': result.message}))
        : (200, result == null ? '' : jsonEncode(result));
    return http.StreamedResponse(Stream.value(utf8.encode(payload)), status);
  });

  Iterable<Call> where(String method, String path) => calls.where((c) => c.method == method && c.path == path);
}

class Failure {
  const Failure(this.status, this.message);

  final int status;
  final String message;
}

class FakeKinde extends KindeClient {
  FakeKinde({this.signedIn = true}) : super(domain: 'https://auth.test', clientId: 'test');

  bool signedIn;
  int signIns = 0;

  @override
  Future<void> restore() async {}

  @override
  bool get isAuthenticated => signedIn;

  @override
  Future<String?> getAccessToken() async => signedIn ? 'token' : null;

  @override
  Future<void> signIn() async {
    signIns++;
    signedIn = true;
  }

  @override
  Future<void> signOut() async => signedIn = false;
}
