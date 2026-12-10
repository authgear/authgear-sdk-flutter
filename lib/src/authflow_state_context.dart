import 'authflow_delegate.dart';
import 'authflow_enums.dart';

/// What a state carries so that it can send its own requests. Internal.
class AuthflowStateContext {
  final AuthflowDelegate delegate;

  /// The flow type the SDK created the flow with. A signup_login flow's `type` changes as it runs; this does not.
  final AuthflowType createdFlowType;

  /// Null for an account recovery flow.
  final String? codeVerifier;

  AuthflowStateContext(this.delegate, this.createdFlowType, this.codeVerifier);

  String get containerName => delegate.name;
}
