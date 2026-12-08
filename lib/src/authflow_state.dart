import 'authflow_action.dart';
import 'authflow_data.dart';
import 'authflow_decoder.dart';
import 'authflow_enums.dart';
import 'authflow_input.dart';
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
      throw const AuthgearRuntimeException(
        "The flow has finished. Pass the state to finishLogin() or another finish method.",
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
}

/// A flow that finished with a code. Pass it to the finish method of the flow.
final class AuthflowFinishedState extends AuthflowState {
  /// Internal. Not for use by apps. It is a secret: never log it.
  final String internalCode;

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
