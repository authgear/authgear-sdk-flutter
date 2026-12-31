import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'authflow_login_link.dart';

/// The server closes an idle connection after 30 seconds and a ping does not extend that, but a ping that goes
/// unanswered closes a dead connection within twice this interval, so the wait reconnects instead of hanging.
const authflowWebSocketPingInterval = Duration(seconds: 10);

/// Covers the TCP connection, the TLS handshake and the upgrade.
const authflowWebSocketHandshakeTimeout = Duration(seconds: 10);

/// A [AuthflowLoginLinkConnection] on the `WebSocket` of `dart:io`. It sends no cookie and no DPoP proof, and
/// uses none of the `Client` the app gave `Authgear`: `websocket_url` carries what the server needs.
class DartIoLoginLinkConnection implements AuthflowLoginLinkConnection {
  final Uri _uri;
  final Duration _pingInterval;
  final Duration _handshakeTimeout;

  HttpClient? _client;
  WebSocket? _socket;
  StreamIterator<String>? _messages;
  bool _closed = false;

  DartIoLoginLinkConnection(
    this._uri, {
    Duration pingInterval = authflowWebSocketPingInterval,
    Duration handshakeTimeout = authflowWebSocketHandshakeTimeout,
  })  : _pingInterval = pingInterval,
        _handshakeTimeout = handshakeTimeout;

  @override
  Future<void> open() async {
    final client = HttpClient()..connectionTimeout = _handshakeTimeout;
    _client = client;
    final attempt = WebSocket.connect(_uri.toString(), customClient: client);
    final WebSocket socket;
    try {
      socket = await attempt.timeout(_handshakeTimeout);
    } on TimeoutException {
      // The attempt is abandoned: forcing the client closed ends it, and whatever it fails with is not needed.
      client.close(force: true);
      unawaited(attempt.then<void>((s) => s.close(), onError: (_) {}));
      rethrow;
    }
    if (_closed) {
      socket.close();
      client.close(force: true);
      throw const SocketException("The connection was closed.");
    }
    socket.pingInterval = _pingInterval;
    // Only stops the client from taking new requests; the upgraded socket stays open.
    client.close();
    _socket = socket;
    _messages = StreamIterator(
      socket.map<String>(
        (m) => m is String ? m : utf8.decode(m as List<int>),
      ),
    );
  }

  @override
  Future<String?> receive() async {
    final messages = _messages;
    if (messages == null) {
      return null;
    }
    try {
      if (await messages.moveNext()) {
        return messages.current;
      }
    } on WebSocketException {
      // The connection failed after it was open: it is lost.
    } on SocketException {
      // The same.
    }
    return null;
  }

  @override
  void close() {
    _closed = true;
    final socket = _socket;
    if (socket != null) {
      // Not awaited: a close handshake with an unresponsive peer must not block the wait.
      unawaited(socket.close().then<void>((_) {}, onError: (_) {}));
    }
    _client?.close(force: true);
  }
}
