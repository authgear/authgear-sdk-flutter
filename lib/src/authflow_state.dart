import 'authflow_action.dart';
import 'authflow_data.dart';
import 'authflow_enums.dart';
import 'authflow_state_context.dart';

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
