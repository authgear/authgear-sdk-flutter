import 'dart:async';
import 'dart:convert';

import 'authflow_data.dart';
import 'authflow_input.dart';
import 'authflow_state.dart';
import 'authflow_websocket.dart';
import 'exception.dart';

/// A connection to the `websocket_url` of a login link step.
abstract class AuthflowLoginLinkConnection {
  /// Completes once the server accepted the connection. Throws when it cannot be opened.
  Future<void> open();

  /// The next text message, or null when an open connection is lost or closed.
  Future<String?> receive();

  void close();
}

/// What the wait does outside itself, so that tests drive it without the network.
class AuthflowLoginLinkEnvironment {
  final AuthflowLoginLinkConnection Function(Uri) connect;
  final Future<AuthflowState> Function(AuthflowState) refresh;

  /// Passes `{"check": true}`.
  final Future<AuthflowState> Function(AuthflowState) check;
  final Future<void> Function(Duration) sleep;

  AuthflowLoginLinkEnvironment({
    required this.connect,
    required this.refresh,
    required this.check,
    required this.sleep,
  });
}

/// The delay before connecting again, so a server that closes connections at once is not called in a loop.
const authflowLoginLinkReconnectDelay = Duration(seconds: 1);

AuthflowLoginLinkEnvironment authflowLoginLinkEnvironment() {
  return AuthflowLoginLinkEnvironment(
    connect: (uri) => DartIoLoginLinkConnection(uri),
    refresh: (s) => s.refresh(),
    check: (s) => s.input(AuthflowInput({"check": true})),
    sleep: (d) => Future.delayed(d),
  );
}

/// Stops a wait. A pending step of the wait is abandoned, and the wait fails with [CancelException].
class AuthflowCancellation {
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  void cancel() {
    if (!_cancelled.isCompleted) {
      _cancelled.complete();
    }
  }

  void throwIfCancelled() {
    if (isCancelled) {
      throw const CancelException();
    }
  }

  /// Completes with [future], or throws [CancelException] when [cancel] comes first.
  ///
  /// [cancel] completes without an error, and `Future.any` listens to every future it is given, so what an abandoned
  /// step later fails with is not reported as unhandled.
  Future<T> race<T>(Future<T> future) async {
    throwIfCancelled();
    final result = await Future.any<Object?>([
      future.then<Object?>((v) => _Result<T>(v)),
      _cancelled.future,
    ]);
    if (result is _Result<T>) {
      return result.value;
    }
    throw const CancelException();
  }
}

class _Result<T> {
  final T value;

  _Result(this.value);
}

/// A wait that can be stopped, such as the wait for a login link to be approved. See `AuthflowLoginLinkState.waitForLoginLinkApproval`.
final class AuthflowCancellable {
  /// The state after the link was approved. It fails with `CancelException` when `cancel` stopped the wait, and with the
  /// error of the request or the connection otherwise. Listen to it at once: Dart reports an error that nobody listens to.
  final Future<AuthflowState> future;
  final AuthflowCancellation _cancellation;

  /// Internal. Not for use by apps.
  AuthflowCancellable(this.future, this._cancellation);

  /// Stops the wait: [future] fails with `CancelException`, the connection is closed, and no input is passed. It does
  /// nothing once the check was sent, because the flow has moved on and [future] returns the next state.
  void cancel() {
    _cancellation.cancel();
  }
}

/// Waits for the link of [state] to be approved, and passes `{"check": true}` to the latest state.
///
/// [cancellation] ends a pending open, receive, refresh or sleep with [CancelException], and the connection is closed. A
/// cancel that comes before the check is sent ends it too. Once the check is sent the flow has moved on, so the next state
/// is returned even if the wait is cancelled meanwhile.
Future<AuthflowState> awaitLoginLinkApproval(
  AuthflowLoginLinkState state,
  AuthflowLoginLinkEnvironment environment,
  AuthflowCancellation cancellation,
) async {
  final approved = await _waitUntilCheckable(state, environment, cancellation);
  cancellation.throwIfCancelled();
  // Not raced and not retried: the check may have reached the server before a failure.
  return await environment.check(approved);
}

Future<AuthflowState> _waitUntilCheckable(
  AuthflowLoginLinkState state,
  AuthflowLoginLinkEnvironment environment,
  AuthflowCancellation cancellation,
) async {
  final uri = Uri.parse(state.data.websocketUrl!);
  // The latest state, which a lost connection does not reset: the wait refreshes it again after it reconnects.
  AuthflowState current = state;

  /// Returns the state once it can be checked, or null when the open connection is lost. The server closes an idle
  /// connection after 30 seconds, and the system closes it while the app is in the background. Any other failure, such as
  /// a connection that cannot be opened or a request that fails, fails the wait.
  Future<AuthflowState?> listen(AuthflowLoginLinkConnection connection) async {
    await cancellation.race(connection.open());
    // Retrieved once the connection is open, so an approval made before is not missed.
    current = await cancellation.race(environment.refresh(current));
    while (!authflowCanCheck(current)) {
      final message = await cancellation.race(connection.receive());
      if (message == null) {
        return null;
      }
      if (isAuthflowRefreshEvent(message)) {
        current = await cancellation.race(environment.refresh(current));
      }
    }
    return current;
  }

  while (true) {
    cancellation.throwIfCancelled();
    final connection = environment.connect(uri);
    final AuthflowState? checkable;
    try {
      checkable = await listen(connection);
    } finally {
      connection.close();
    }
    if (checkable != null) {
      return checkable;
    }
    cancellation.throwIfCancelled();
    await cancellation.race(environment.sleep(authflowLoginLinkReconnectDelay));
  }
}

/// Whether the link of the state has been approved, so `{"check": true}` can be passed.
bool authflowCanCheck(AuthflowState state) {
  final data = state.action.data;
  return data is AuthflowVerifyOobOtpData && data.canCheck;
}

/// Whether a message of the websocket says to retrieve the state again: `{"kind": "refresh"}`.
bool isAuthflowRefreshEvent(String message) {
  final Object? json;
  try {
    json = jsonDecode(message);
  } on FormatException {
    return false;
  }
  return json is Map && json["kind"] == "refresh";
}
