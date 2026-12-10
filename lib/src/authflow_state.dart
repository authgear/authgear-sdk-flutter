import 'authflow_action.dart';
import 'authflow_data.dart';
import 'authflow_decoder.dart';
import 'authflow_enums.dart';
import 'authflow_input.dart';
import 'authflow_login_link.dart';
import 'authflow_requests.dart';
import 'authflow_serialization.dart';
import 'authflow_state_context.dart';
import 'exception.dart';

/// A step of an Authentication Flow. It never changes; each call that passes input returns a new state.
class AuthflowState {
  final String stateToken;
  final AuthflowType type;

  /// `type` as the server sent it. It is the only place the string of an unknown type is kept.
  final String rawType;
  final String name;
  final AuthflowAction action;

  /// Whether `action.type` is `finished`.
  bool get isFinished => action.type == AuthflowActionType.finished;

  /// Internal. Not for use by apps. The server's `result`, for `serialize`.
  final Map<String, dynamic> internalRawResult;

  /// Internal. Not for use by apps.
  final AuthflowStateContext internalContext;

  AuthflowState({
    required this.stateToken,
    required this.type,
    required this.rawType,
    required this.name,
    required this.action,
    required this.internalRawResult,
    required this.internalContext,
  });

  /// Passes [input] to the step, and returns the next state. This state does not change, so passing input to an
  /// earlier state takes another branch.
  ///
  /// It fails with a `ServerException` when the server rejects the input; this state stays usable.
  Future<AuthflowState> input(AuthflowInput input) {
    return _run(authflowInputPath, authflowInputBody(stateToken, input, null));
  }

  /// Passes several inputs at once, and returns the state after the last.
  Future<AuthflowState> batchInput(List<AuthflowInput> inputs) {
    return _run(authflowInputPath, authflowInputBody(stateToken, null, inputs));
  }

  /// Retrieves this state again.
  Future<AuthflowState> refresh() {
    return _run(authflowRetrievePath, authflowStateTokenBody(stateToken));
  }

  /// The state as a string to keep, so that `Authflow.restore` can rebuild it, for example after the operating system
  /// ended the app. It holds the PKCE code verifier: keep it with the app's own saved state, and never log it or send it.
  String serialize() {
    final context = internalContext;
    return serializeAuthflowState(
      internalRawResult,
      context.containerName,
      context.createdFlowType,
      context.codeVerifier,
    );
  }

  Future<AuthflowState> _run(String path, String body) async {
    if (this is AuthflowFinishedState) {
      final finish =
          authflowFinishFunctionName(internalContext.createdFlowType);
      throw AuthgearRuntimeException(
        finish == null
            ? "The flow has finished."
            : "The flow has finished. Pass the state to $finish.",
      );
    }
    final text = await internalContext.delegate.internalAuthflowRequest(
      path,
      body,
    );
    return decodeAuthflowState(decodeAuthflowResult(text), internalContext);
  }
}

/// A login link step. Only this state can wait for the link to be approved.
final class AuthflowLoginLinkState extends AuthflowState {
  final AuthflowVerifyOobOtpData data;

  AuthflowLoginLinkState({
    required super.stateToken,
    required super.type,
    required super.rawType,
    required super.name,
    required super.action,
    required super.internalRawResult,
    required super.internalContext,
    required this.data,
  });

  /// Waits until the user opens the login link, then passes `{"check": true}` and returns the next state. It is the
  /// spec's `waitForLoginLinkApproval()`.
  ///
  /// 1. It connects to the websocket of the link, then retrieves the state again, so an approval made before the
  ///    connection opened is not missed.
  /// 2. Until the link is approved, it waits for the server to say the state changed and retrieves it again.
  /// 3. If the connection is lost, for example while the app is in the background, it starts again from 1.
  /// 4. It passes `{"check": true}` and returns the result.
  ///
  /// The wait starts at once. Listen to `future` at once, and call `cancel` when the user leaves the screen. Call this
  /// again to keep waiting after a failure, and `input` with `{"resend": true}` on this state to send the link again.
  ///
  /// The websocket sends no cookie and no DPoP proof, and uses none of the settings of the `Client` the app gave
  /// `Authgear`: an app whose `Client` adds headers, a proxy or certificate pinning has them on every other request but
  /// not on this connection. It carries no token.
  AuthflowCancellable waitForLoginLinkApproval() {
    final cancellation = AuthflowCancellation();
    final future = awaitLoginLinkApproval(
      this,
      authflowLoginLinkEnvironment(),
      cancellation,
    );
    return AuthflowCancellable(future, cancellation);
  }
}

/// A flow that finished. It accepts no further input. Pass it to the finish method of the flow, if the flow has one:
/// an account recovery flow issues no code, so it has none.
final class AuthflowFinishedState extends AuthflowState {
  /// Internal. Not for use by apps. It is a secret: never log it. Null for an account recovery flow.
  final String? internalCode;

  AuthflowFinishedState({
    required super.stateToken,
    required super.type,
    required super.rawType,
    required super.name,
    required super.action,
    required super.internalRawResult,
    required super.internalContext,
    required this.internalCode,
  });
}
