import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';

/// The server returned a step the example does not expect, usually because authgear.yaml lacks the config of the flow.
class NativeAuthUnexpectedStepException implements Exception {
  final String message;

  NativeAuthUnexpectedStepException(this.message);

  @override
  String toString() => message;
}

void expectStep(AuthflowState state, AuthflowActionType type, String config) {
  if (state.action.type != type) {
    throw NativeAuthUnexpectedStepException(
      "Expected the step ${type.name}, but the server returned ${state.action.rawType}. "
      "Check that authgear.yaml has the config in $config.",
    );
  }
}

NativeAuthUnexpectedStepException expectedFinish(String config) {
  return NativeAuthUnexpectedStepException(
    "Expected the flow to finish. Check that authgear.yaml has the config in $config.",
  );
}

/// The index of the option of [authentication] in the data of an `authenticate` step.
int authenticationOptionIndex(
  AuthflowState state,
  AuthflowAuthentication authentication,
  String config,
) {
  final data = state.action.data;
  if (data is AuthflowAuthenticationData) {
    final index =
        data.options.indexWhere((o) => o.authentication == authentication);
    if (index >= 0) {
      return index;
    }
  }
  throw NativeAuthUnexpectedStepException(
    "Expected the option ${authentication.name}. Check that authgear.yaml has the config in $config.",
  );
}

AuthflowInput input(Map<String, Object?> fields) => AuthflowInput(fields);

/// Shows a form until [toInput] of what the user typed is accepted, and returns the next state. [validate] checks the
/// state the server returned, and its exception is shown like a server error. Resend sends `{"resend": true}` on [state]
/// and shows the form again.
Future<AuthflowState> askInput(
  NativeAuthScreen screen,
  AuthflowState state, {
  required String message,
  required NativeAuthField field,
  required String buttonTitle,
  required Map<String, Object?> Function(String value) toInput,
  void Function(AuthflowState next)? validate,
  bool canResend = false,
}) async {
  var current = state;
  while (true) {
    final submission = await screen.showForm(
      message: message,
      fields: [field],
      buttonTitle: buttonTitle,
      extraButtons: canResend ? const ["Resend"] : const [],
    );
    if (submission.extraButton == "Resend") {
      current = await screen
              .run(() => current.input(AuthflowInput({"resend": true}))) ??
          current;
      continue;
    }
    final next = await screen.run(() async {
      final next =
          await current.input(AuthflowInput(toInput(submission.value)));
      if (!next.isFinished && validate != null) {
        validate(next);
      }
      return next;
    });
    if (next != null) {
      return next;
    }
  }
}
