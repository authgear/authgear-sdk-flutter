import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter_authgear/src/authflow_login_link.dart';
import 'package:flutter_authgear/src/authflow_state.dart';
import 'package:flutter_authgear/src/exception.dart';
import 'package:flutter_test/flutter_test.dart';

import 'authflow_test_support.dart';

String linkJson({bool canCheck = false, String token = "t1"}) =>
    '{"result":{"state_token":"$token","type":"login","name":"n","action":{"type":"authenticate","data":{"type":"verify_oob_otp_data","channel":"email","otp_form":"link","websocket_url":"ws://localhost:3000/ws?channel=abc","can_resend_at":"2026-12-08T03:04:05Z","can_check":$canCheck,"delivery_status":"sent"}}}}';

AuthflowState linkState({bool canCheck = false, String token = "t1"}) =>
    decodeTestState(linkJson(canCheck: canCheck, token: token));

String finishedJson =
    '{"result":{"state_token":"t9","type":"login","name":"n","action":{"type":"finished","data":{"code":"c"}}}}';

class FakeConnection implements AuthflowLoginLinkConnection {
  final Uri uri;
  final Future<void> Function()? onOpen;
  final List<FutureOr<String?>> messages;
  final Future<String?> Function()? afterMessages;
  Object? openError;
  bool closed = false;
  int received = 0;

  FakeConnection(this.uri,
      {this.messages = const [], this.onOpen, this.afterMessages});

  @override
  Future<void> open() async {
    if (openError != null) throw openError!;
    await onOpen?.call();
  }

  @override
  Future<String?> receive() async {
    if (received < messages.length) {
      return messages[received++];
    }
    final after = afterMessages;
    if (after != null) return after();
    return Completer<String?>().future; // pending forever
  }

  @override
  void close() => closed = true;
}

void main() {
  late List<FakeConnection> connections;
  late List<Duration> sleeps;
  late List<AuthflowState> refreshes;
  late int checks;
  late List<AuthflowState> checked;
  late FakeConnection Function(Uri) makeConnection;
  late Future<AuthflowState> Function(AuthflowState) refreshImpl;
  late Future<AuthflowState> Function(AuthflowState) checkImpl;
  late Future<void> Function(Duration) sleepImpl;

  setUp(() {
    connections = [];
    sleeps = [];
    refreshes = [];
    checks = 0;
    checked = [];
    makeConnection = (uri) => FakeConnection(uri);
    refreshImpl = (s) async => linkState(canCheck: true);
    checkImpl = (s) async => decodeTestState(finishedJson);
    sleepImpl = (d) async {};
  });

  AuthflowLoginLinkEnvironment environment() => AuthflowLoginLinkEnvironment(
        connect: (uri) {
          final c = makeConnection(uri);
          connections.add(c);
          return c;
        },
        refresh: (s) {
          refreshes.add(s);
          return refreshImpl(s);
        },
        check: (s) {
          checks++;
          checked.add(s);
          return checkImpl(s);
        },
        sleep: (d) {
          sleeps.add(d);
          return sleepImpl(d);
        },
      );

  Future<AuthflowState> wait(AuthflowCancellation c, [AuthflowState? s]) =>
      waitForLoginLinkApproval(
          (s ?? linkState()) as AuthflowLoginLinkState, environment(), c);

  test("the decoder gives a state the wait connects with", () async {
    await wait(AuthflowCancellation());
    expect(connections.single.uri,
        Uri.parse("ws://localhost:3000/ws?channel=abc"));
  });

  test("already approved: one check and no message is received", () async {
    final result = await wait(AuthflowCancellation());
    expect(result.isFinished, true);
    expect(checks, 1);
    expect(connections.single.received, 0);
    expect(connections.single.closed, true);
  });

  test("approved later, after a refresh message", () async {
    var n = 0;
    refreshImpl = (s) async => linkState(canCheck: n++ > 0);
    makeConnection =
        (uri) => FakeConnection(uri, messages: ['{"kind":"refresh"}']);
    await wait(AuthflowCancellation());
    expect(refreshes, hasLength(2));
    expect(checks, 1);
    expect(connections.single.closed, true);
  });

  test("the check is passed to the latest refreshed state", () async {
    refreshImpl = (s) async => linkState(canCheck: true, token: "latest");
    await wait(AuthflowCancellation());
    expect(checked.single.stateToken, "latest");
  });

  test("an unknown kind and text that is not JSON are ignored", () async {
    makeConnection = (uri) =>
        FakeConnection(uri, messages: ['{"kind":"other"}', "nope", "[]"]);
    refreshImpl = (s) async => linkState(canCheck: false);
    final done = Completer<void>();
    final c = AuthflowCancellation();
    final f = wait(c);
    unawaited(f.then((_) => done.complete(), onError: (_) => done.complete()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(refreshes, hasLength(1),
        reason: "only the first refresh, none for the ignored messages");
    c.cancel();
    await expectLater(f, throwsA(isA<CancelException>()));
  });

  test("a refresh message while can_check stays false keeps waiting", () async {
    var n = 0;
    refreshImpl = (s) async => linkState(canCheck: ++n >= 3);
    makeConnection = (uri) => FakeConnection(uri,
        messages: ['{"kind":"refresh"}', '{"kind":"refresh"}']);
    await wait(AuthflowCancellation());
    expect(refreshes, hasLength(3));
    expect(checks, 1);
  });

  test("a lost connection reconnects after 1 s, every time", () async {
    var n = 0;
    refreshImpl = (s) async => linkState(canCheck: n++ >= 2);
    var c = 0;
    makeConnection = (uri) =>
        FakeConnection(uri, afterMessages: c++ < 2 ? (() async => null) : null);
    await wait(AuthflowCancellation());
    expect(connections, hasLength(3));
    expect(connections.every((c) => c.closed), true);
    expect(connections.every((c) => c.uri == connections.first.uri), true);
    expect(sleeps, [const Duration(seconds: 1), const Duration(seconds: 1)]);
    expect(refreshes, hasLength(3));
    expect(checks, 1);
  });

  test("a connection that cannot be opened fails the wait without a retry",
      () async {
    makeConnection = (uri) =>
        FakeConnection(uri)..openError = const SocketException("offline");
    await expectLater(
        wait(AuthflowCancellation()), throwsA(isA<SocketException>()));
    expect(connections, hasLength(1));
    expect(connections.single.closed, true);
    expect(sleeps, isEmpty);
    expect(checks, 0);
  });

  test("a failed refresh fails the wait, whatever the error", () async {
    for (final error in <Object>[
      ServerException(
          name: "Invalid",
          reason: "InvalidFlow",
          message: "expired",
          info: null),
      const SocketException("offline"),
    ]) {
      refreshImpl = (s) async => throw error;
      await expectLater(wait(AuthflowCancellation()), throwsA(same(error)));
    }
    expect(checks, 0);
    expect(sleeps, isEmpty);
  });

  test("a failed check fails the wait and is not retried", () async {
    checkImpl = (s) async => throw const SocketException("offline");
    await expectLater(
        wait(AuthflowCancellation()), throwsA(isA<SocketException>()));
    expect(checks, 1);
  });

  test("cancel while waiting for a message", () async {
    refreshImpl = (s) async => linkState(canCheck: false);
    final c = AuthflowCancellation();
    final f = wait(c);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    c.cancel();
    await expectLater(f, throwsA(isA<CancelException>()));
    expect(checks, 0);
    expect(connections.single.closed, true);
  });

  test("cancel during the sleep: no second connect", () async {
    makeConnection =
        (uri) => FakeConnection(uri, afterMessages: () async => null);
    refreshImpl = (s) async => linkState(canCheck: false);
    final sleeping = Completer<void>();
    sleepImpl = (d) {
      sleeping.complete();
      return Completer<void>().future;
    };
    final c = AuthflowCancellation();
    final f = wait(c);
    await sleeping.future;
    c.cancel();
    await expectLater(f, throwsA(isA<CancelException>()));
    expect(connections, hasLength(1));
  });

  test("cancel before the first connect: no connect at all", () async {
    final c = AuthflowCancellation()..cancel();
    await expectLater(wait(c), throwsA(isA<CancelException>()));
    expect(connections, isEmpty);
  });

  test("cancel while the check is in flight returns the next state", () async {
    final c = AuthflowCancellation();
    final inFlight = Completer<AuthflowState>();
    checkImpl = (s) => inFlight.future;
    final f = wait(c);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(checks, 1);
    c.cancel();
    inFlight.complete(decodeTestState(finishedJson));
    expect((await f).isFinished, true);
  });

  test(
      "cancel after the approval but before the check: the check is never sent",
      () async {
    final c = AuthflowCancellation();
    refreshImpl = (s) async {
      c.cancel();
      return linkState(canCheck: true);
    };
    await expectLater(wait(c), throwsA(isA<CancelException>()));
    expect(checks, 0);
  });

  test("cancel twice, and after the wait completed, is harmless", () async {
    final c = AuthflowCancellation();
    await wait(c);
    c.cancel();
    c.cancel();
    expect(c.isCancelled, true);
  });

  test("what an abandoned step fails with after a cancel is not reported",
      () async {
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final late = Completer<void>();
      makeConnection = (uri) => FakeConnection(uri, onOpen: () => late.future);
      final c = AuthflowCancellation();
      final f = wait(c);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      c.cancel();
      await expectLater(f, throwsA(isA<CancelException>()));
      late.completeError(const SocketException("late"));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }, (e, s) => errors.add(e));
    expect(errors, isEmpty);
  });

  test("the handle: cancel fails the future with CancelException", () async {
    final c = AuthflowCancellation();
    refreshImpl = (s) async => linkState(canCheck: false);
    final handle = AuthflowLoginLinkWait(wait(c), c);
    handle.cancel();
    await expectLater(handle.future, throwsA(isA<CancelException>()));
  });

  test("authflowCanCheck and isAuthflowRefreshEvent", () {
    expect(authflowCanCheck(linkState(canCheck: true)), true);
    expect(authflowCanCheck(linkState()), false);
    expect(authflowCanCheck(decodeTestState(finishedJson)), false);
    expect(isAuthflowRefreshEvent('{"kind":"refresh"}'), true);
    for (final no in [
      '{"kind":"other"}',
      '{"kind":1}',
      "[]",
      '"refresh"',
      "nope",
      "{}"
    ]) {
      expect(isAuthflowRefreshEvent(no), false, reason: no);
    }
  });
}
