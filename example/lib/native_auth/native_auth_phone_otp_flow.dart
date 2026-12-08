import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Phone number with a one-time password by SMS, and no password.
// Paste these items under `authentication_flow:` in authgear.yaml, with the
// project config in native_auth_page.dart:
//
// signup_flows:
// - name: demo_phone_otp
//   steps:
//   - name: identify
//     type: identify
//     one_of:
//     - identification: phone
//       steps:
//       - type: verify
//         target_step: identify
//       # The phone was just verified, so this sends no second code.
//       - type: create_authenticator
//         one_of:
//         - authentication: primary_oob_otp_sms
//           target_step: identify
// login_flows:
// - name: demo_phone_otp
//   steps:
//   - name: identify
//     type: identify
//     one_of:
//     - identification: phone
//   - type: authenticate
//     one_of:
//     - authentication: primary_oob_otp_sms
//       target_step: identify
//   - type: check_account_status

class NativeAuthPhoneOtpFlow implements NativeAuthFlow {
  static const flowName = "demo_phone_otp";
  static const config = "native_auth_phone_otp_flow.dart";

  final bool signup;

  NativeAuthPhoneOtpFlow({required this.signup});

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authflow = screen.authgear.authflow;
    final started = await screen.run(() => signup
        ? authflow.signup(name: flowName)
        : authflow.login(name: flowName));
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.identify, config);

    // Verifying the phone (signup) or choosing the SMS option (login) sends the code.
    var state = await askInput(
      screen,
      started,
      message: "Enter your phone number.",
      field: NativeAuthField.phone,
      buttonTitle: "Send code",
      toInput: (phone) => {"identification": "phone", "login_id": phone},
      validate: (next) => expectStep(
        next,
        signup ? AuthflowActionType.verify : AuthflowActionType.authenticate,
        config,
      ),
    );
    if (!signup) {
      final authenticate = state;
      final codeSent = await screen.run(() async {
        final index = authenticationOptionIndex(
          authenticate,
          AuthflowAuthentication.primaryOobOtpSms,
          config,
        );
        final next = await authenticate.input(AuthflowInput({
          "authentication": "primary_oob_otp_sms",
          "index": index,
        }));
        expectStep(next, AuthflowActionType.authenticate, config);
        return next;
      });
      if (codeSent == null) {
        return null;
      }
      state = codeSent;
    }

    state = await askInput(
      screen,
      state,
      message: "Enter the code sent to your phone.",
      field: NativeAuthField.code,
      buttonTitle: "Verify",
      canResend: true,
      toInput: (code) => {"code": code},
      validate: signup
          ? (next) =>
              expectStep(next, AuthflowActionType.createAuthenticator, config)
          : null,
    );
    if (signup && state is! AuthflowFinishedState) {
      // The phone is verified; create the SMS authenticator for it.
      final created = state;
      state = await screen.run(() => created.input(
              AuthflowInput({"authentication": "primary_oob_otp_sms"}))) ??
          created;
    }
    final finished = state;
    if (finished is! AuthflowFinishedState) {
      throw expectedFinish(config);
    }
    return await screen.run(() => signup
        ? authflow.finishSignup(finished)
        : authflow.finishLogin(finished));
  }
}
