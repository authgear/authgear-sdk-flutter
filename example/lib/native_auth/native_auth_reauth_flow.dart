import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Authenticate the signed-in user again with their password.
// Paste this item under `authentication_flow:` in authgear.yaml, with the
// project config in native_auth_page.dart:
//
// reauth_flows:
// - name: demo_reauth_password
//   steps:
//   # The server identifies the user from the ID token, so the app never sees this step.
//   - type: identify
//     one_of:
//     - identification: id_token
//   - type: authenticate
//     one_of:
//     - authentication: primary_password

class NativeAuthReauthFlow implements NativeAuthFlow {
  static const flowName = "demo_reauth_password";
  static const config = "native_auth_reauth_flow.dart";

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authgear = screen.authgear;
    // As the browser reauthentication: refresh the ID token first.
    final started = await screen.run(() async {
      await authgear.refreshIDToken();
      return await authgear.authflow.reauth(name: flowName);
    });
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.authenticate, config);
    final state = await askInput(
      screen,
      started,
      message: "Enter your password to continue.",
      field: NativeAuthField.password,
      buttonTitle: "Continue",
      toInput: (password) => {
        "authentication": "primary_password",
        "password": password,
      },
    );
    final finished = state;
    if (finished is! AuthflowFinishedState) {
      throw expectedFinish(config);
    }
    await screen.run(() => authgear.authflow.finishReauth(finished));
    await screen
        .showMessage("Reauthenticated. auth_time: ${authgear.authTime}");
    return null;
  }
}
