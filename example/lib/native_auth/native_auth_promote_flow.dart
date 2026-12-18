import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Promote the anonymous user of this device to an email + password user.
// Paste this item under `authentication_flow:` in authgear.yaml, with the
// project config in native_auth_page.dart:
//
// promote_flows:
// - name: demo_promote_email_password
//   steps:
//   - name: identify
//     type: identify
//     one_of:
//     - identification: email
//       steps:
//       - type: verify
//         target_step: identify
//       - type: create_authenticator
//         one_of:
//         - authentication: primary_password

class NativeAuthPromoteFlow implements NativeAuthFlow {
  static const flowName = "demo_promote_email_password";
  static const config = "native_auth_promote_flow.dart";

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authflow = screen.authgear.authflow;
    // Fails with AuthgearRuntimeException when this device has no anonymous user.
    final started = await screen.run(() => authflow.promote(name: flowName));
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.identify, config);
    var state = await askInput(
      screen,
      started,
      message: "Enter an email to keep your account.",
      field: NativeAuthField.email,
      buttonTitle: "Continue",
      toInput: (email) => {"identification": "email", "login_id": email},
      validate: (next) => expectStep(next, AuthflowActionType.verify, config),
    );
    state = await askInput(
      screen,
      state,
      message: "Enter the code sent to your email.",
      field: NativeAuthField.code,
      buttonTitle: "Verify",
      canResend: true,
      toInput: (code) => {"code": code},
      validate: (next) =>
          expectStep(next, AuthflowActionType.createAuthenticator, config),
    );
    state = await askInput(
      screen,
      state,
      message: "Set a password.",
      field: NativeAuthField.newPassword,
      buttonTitle: "Save",
      toInput: (password) => {
        "authentication": "primary_password",
        "new_password": password,
      },
    );
    final finished = state;
    if (finished is! AuthflowFinishedState) {
      throw expectedFinish(config);
    }
    return await screen.run(() => authflow.finishPromote(finished));
  }
}
