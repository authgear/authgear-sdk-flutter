import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_authgear/src/authflow_websocket.dart';
import 'package:flutter_test/flutter_test.dart';

// These tests use real local sockets: it is the only way to test what dart:io does with a real connection.

void main() {
  late HttpServer server;
  late void Function(WebSocket) onSocket;
  final cleanup = <FutureOr<void> Function()>[];

  Uri url() => Uri.parse("ws://127.0.0.1:${server.port}/");

  setUp(() async {
    server = await HttpServer.bind("127.0.0.1", 0);
    onSocket = (_) {};
    server.listen((req) async {
      if (req.uri.path == "/404") {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      onSocket(await WebSocketTransformer.upgrade(req));
    });
  });

  tearDown(() async {
    for (final c in cleanup) {
      await c();
    }
    cleanup.clear();
    await server.close(force: true);
  });

  DartIoLoginLinkConnection connect(
    Uri uri, {
    Duration pingInterval = authflowWebSocketPingInterval,
    Duration handshakeTimeout = authflowWebSocketHandshakeTimeout,
  }) {
    final c = DartIoLoginLinkConnection(
      uri,
      pingInterval: pingInterval,
      handshakeTimeout: handshakeTimeout,
    );
    cleanup.add(c.close);
    return c;
  }

  test("the two constants are 10 seconds", () {
    expect(authflowWebSocketPingInterval, const Duration(seconds: 10));
    expect(authflowWebSocketHandshakeTimeout, const Duration(seconds: 10));
  });

  test("opens, and receives texts in order", () async {
    onSocket = (w) {
      w.add("one");
      w.add("two");
    };
    final c = connect(url());
    await c.open();
    expect(await c.receive(), "one");
    expect(await c.receive(), "two");
  });

  test("a binary frame is decoded as UTF-8", () async {
    onSocket = (w) => w.add(utf8.encode('{"kind":"refresh"}é'));
    final c = connect(url());
    await c.open();
    expect(await c.receive(), '{"kind":"refresh"}é');
  });

  test("the server closes: buffered messages first, then null", () async {
    onSocket = (w) {
      w.add("one");
      w.close();
    };
    final c = connect(url());
    await c.open();
    expect(await c.receive(), "one");
    expect(await c.receive(), isNull);
    expect(await c.receive(), isNull);
  });

  test("a handshake answered with 404 fails open()", () async {
    final c = connect(url().replace(path: "/404"));
    await expectLater(c.open(), throwsA(isA<WebSocketException>()));
    expect(await c.receive(), isNull);
  });

  test("a server that never answers the handshake times out", () async {
    final silent = await ServerSocket.bind("127.0.0.1", 0);
    silent.listen((_) {});
    cleanup.add(() => silent.close());
    final c = connect(
      Uri.parse("ws://127.0.0.1:${silent.port}/"),
      handshakeTimeout: const Duration(milliseconds: 300),
    );
    final sw = Stopwatch()..start();
    await expectLater(c.open(), throwsA(isA<TimeoutException>()));
    expect(sw.elapsedMilliseconds, lessThan(1500));
  });

  test(
      "a peer that answers the handshake and never answers a ping is seen as lost",
      () async {
    // The handshake is answered by hand, and then the socket is never read, so no pong is sent.
    final raw = await ServerSocket.bind("127.0.0.1", 0);
    final sockets = <Socket>[];
    raw.listen((socket) {
      sockets.add(socket);
      final request = StringBuffer();
      late StreamSubscription<List<int>> sub;
      sub = socket.listen((data) {
        request.write(latin1.decode(data));
        final text = request.toString();
        final key = RegExp(r"sec-websocket-key: (.+)\r\n", caseSensitive: false)
            .firstMatch(text)
            ?.group(1)
            ?.trim();
        if (key != null && text.contains("\r\n\r\n")) {
          final accept = base64.encode(sha1
              .convert(
                  utf8.encode("${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11"))
              .bytes);
          socket.write(
              "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: $accept\r\n\r\n");
          sub.pause();
        }
      });
    });
    cleanup.add(() async {
      for (final s in sockets) {
        s.destroy();
      }
      await raw.close();
    });
    final c = connect(
      Uri.parse("ws://127.0.0.1:${raw.port}/"),
      pingInterval: const Duration(milliseconds: 200),
    );
    await c.open();
    final sw = Stopwatch()..start();
    expect(await c.receive(), isNull);
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });

  test(
      "close() while a receive is pending ends it, and a second close is harmless",
      () async {
    final c = connect(url());
    await c.open();
    final pending = c.receive();
    c.close();
    c.close();
    expect(await pending.timeout(const Duration(seconds: 5)), isNull);
  });
}
