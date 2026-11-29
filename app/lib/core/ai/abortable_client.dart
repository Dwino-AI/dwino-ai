// An HTTP client that stops its requests when a trigger completes, so a model call that is no longer wanted does not
// keep running (and is not billed for output nobody reads). The Firebase AI SDK takes a client for this.
import 'dart:async';

import 'package:http/http.dart' as http;

/// Sends every request as an abortable one: when [trigger] completes, the request in flight ends with a
/// [http.RequestAbortedException]. Platform clients that cannot abort ignore the trigger.
class AbortableClient extends http.BaseClient {
  final Future<void> _trigger;
  final http.Client _inner;

  AbortableClient(this._trigger, [http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    final abortable = http.AbortableRequest(request.method, request.url, abortTrigger: _trigger)
      ..headers.addAll(request.headers)
      ..bodyBytes = bytes
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection;
    return _inner.send(abortable);
  }

  @override
  void close() => _inner.close();
}
