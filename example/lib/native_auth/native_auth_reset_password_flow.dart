import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Forgot password: reset it with a link or a code sent by email.
// Paste these items under `authentication_flow:` in authgear.yaml, with the
// project config in native_auth_page.dart:
//
// account_recovery_flows:
// - name: demo_reset_password_link
//   steps:
//   - type: identify
//     one_of:
//     - identification: email
//       on_failure: ignore
//       steps:
//       - type: select_destination
//         allowed_channels:
//         - channel: email
//           otp_form: link
//   - type: verify_account_recovery_code
//   - type: reset_password
// - name: demo_reset_password_code
//   steps:
//   - type: identify
//     one_of:
//     - identification: email
//       on_failure: ignore
//       steps:
//       - type: select_destination
//         allowed_channels:
//         - channel: email
//           otp_form: code
//   - type: verify_account_recovery_code
//   - type: reset_password
//
// The link opens Auth UI's reset page by default, so this example asks the user to
// paste it. To open the app instead, set `ui.custom_ui_endpoints.account_recovery`
// to a universal link or an App Link of the app (this needs the `custom_ui_enabled`
// feature), receive it with the app's own deep link plugin, and pass the Uri to
// `authgear.authflow.accountRecoveryWithLink(uri)`.

class NativeAuthResetPasswordFlow implements NativeAuthFlow {
  static const config = "native_auth_reset_password_flow.dart";

  final bool byLink;

  NativeAuthResetPasswordFlow({required this.byLink});

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authflow = screen.authgear.authflow;
    final started = await screen.run(() => authflow.accountRecovery(
        name:
            byLink ? "demo_reset_password_link" : "demo_reset_password_code"));
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.identify, config);

    // The config allows one destination, so choosing it sends the link or the code.
    final email = await screen.showForm(
      message: "Enter the email of your account.",
      fields: const [NativeAuthField.email],
      buttonTitle: "Continue",
    );
    var state = await screen.run(() async {
      final destinations = await started.input(
          AuthflowInput({"identification": "email", "login_id": email.value}));
      expectStep(destinations, AuthflowActionType.selectDestination, config);
      final sent = await destinations.input(AuthflowInput({"index": 0}));
      expectStep(sent, AuthflowActionType.verifyAccountRecoveryCode, config);
      return sent;
    });
    if (state == null) {
      return null;
    }

    AuthflowState resetStep;
    if (byLink) {
      // The link finds the flow, so this works even after the app was relaunched.
      while (true) {
        final submission = await screen.showForm(
          message:
              "If the account exists, an email with a link was sent. Copy the link from the email, and paste it here.",
          fields: const [NativeAuthField.link],
          buttonTitle: "Continue",
          extraButtons: const ["Resend"],
        );
        final current = state!;
        if (submission.extraButton == "Resend") {
          state = await screen
                  .run(() => current.input(AuthflowInput({"resend": true}))) ??
              current;
          continue;
        }
        final next = await screen.run(() async {
          final next = await authflow
              .accountRecoveryWithLink(Uri.parse(submission.value));
          expectStep(next, AuthflowActionType.resetPassword, config);
          return next;
        });
        if (next != null) {
          resetStep = next;
          break;
        }
      }
    } else {
      resetStep = await askInput(
        screen,
        state,
        message: "If the account exists, an email with a code was sent.",
        field: NativeAuthField.code,
        buttonTitle: "Continue",
        canResend: true,
        toInput: (code) => {"account_recovery_code": code},
        validate: (next) =>
            expectStep(next, AuthflowActionType.resetPassword, config),
      );
    }

    final done = await askInput(
      screen,
      resetStep,
      message: "Set a new password.",
      field: NativeAuthField.newPassword,
      buttonTitle: "Reset password",
      toInput: (password) => {"new_password": password},
    );
    // Account recovery issues no token, so there is no finish method.
    if (!done.isFinished) {
      throw expectedFinish(config);
    }
    await screen
        .showMessage("Your password is reset. Log in with the new password.");
    return null;
  }
}
