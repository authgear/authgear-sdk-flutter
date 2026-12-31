import 'dart:async';

import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_flow_page.dart' show describeNativeAuthError;
import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Email link: the user opens the link that was sent to their email, and the app
// goes on. Add this item under `login_flows:` in authgear.yaml, with the project
// config in native_auth_page.dart (which sets `email_otp_mode: login_link`):
//
// login_flows:
// - name: demo_email_link
//   steps:
//   - name: identify
//     type: identify
//     one_of:
//     - identification: email
//   - type: authenticate
//     one_of:
//     - authentication: primary_oob_otp_email
//       target_step: identify
//   - type: check_account_status
//
// Any user with an email login ID can use it, such as one from the email + password
// signup: the server creates the email OTP authenticator when it is first used.
//
// The link opens Auth UI's approval page in the browser by default, where the user
// taps to approve. To open the app instead, set `ui.custom_ui_endpoints.login_link`
// to a universal link or an App Link of the app (this needs the `custom_ui_enabled`
// feature), receive it with the app's own deep link plugin, and pass the Uri to
// `authgear.authflow.approveLoginLink(uri)`.

class NativeAuthEmailLinkFlow implements NativeAuthFlow {
  static const flowName = "demo_email_link";
  static const config = "native_auth_email_link_flow.dart";

  static const _stop = "Stop waiting";
  static const _again = "Wait again";
  static const _resend = "Resend";

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authflow = screen.authgear.authflow;
    final started = await screen.run(() => authflow.login(name: flowName));
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.identify, config);

    final authenticate = await askInput(
      screen,
      started,
      message: "Enter your email.",
      field: NativeAuthField.email,
      buttonTitle: "Continue",
      toInput: (email) => {"identification": "email", "login_id": email},
      validate: (next) =>
          expectStep(next, AuthflowActionType.authenticate, config),
    );

    // Choosing the email option sends the link.
    var current = await screen.run<AuthflowLoginLinkState>(() async {
      final index = authenticationOptionIndex(
        authenticate,
        AuthflowAuthentication.primaryOobOtpEmail,
        config,
      );
      final next = await authenticate.input(AuthflowInput({
        "authentication": "primary_oob_otp_email",
        "index": index,
      }));
      if (next is! AuthflowLoginLinkState) {
        throw NativeAuthUnexpectedStepException(
          "Expected a login link. Check that authgear.yaml has email_otp_mode: login_link, as in native_auth_page.dart.",
        );
      }
      return next;
    });
    if (current == null) {
      return null;
    }

    AuthflowCancellable? wait = current.waitForLoginLinkApproval();
    AuthflowState? approved;
    try {
      while (approved == null) {
        final active = wait;
        final submission = await screen.showFormUntil(
          until: active?.future ?? Completer<void>().future,
          message:
              "A link was sent to ${current!.data.maskedClaimValue}. Open it to log in. "
              "To approve it in this app instead, paste it here.",
          fields: const [NativeAuthField.link],
          buttonTitle: "Approve pasted link",
          extraButtons: [active == null ? _again : _stop, _resend],
        );
        if (submission == null) {
          // The wait ended: with the next state, or with an error.
          try {
            approved = await active!.future;
          } on CancelException {
            wait = null;
          } catch (e) {
            wait = null;
            await screen.showMessage("$e");
          }
          continue;
        }
        switch (submission.extraButton) {
          case _stop:
            active!.cancel();
            approved = await _settle(screen, active);
            wait = null;
          case _again:
            wait = current.waitForLoginLinkApproval();
          case _resend:
            active?.cancel();
            // A cancelled wait can still return a state, when its link was approved just before: the flow has moved on.
            approved = active == null ? null : await _settle(screen, active);
            if (approved == null) {
              final sent = await screen
                  .run(() => current!.input(AuthflowInput({"resend": true})));
              if (sent is AuthflowLoginLinkState) {
                current = sent;
              }
              wait = current.waitForLoginLinkApproval();
            }
          default:
            // UC13: approve the pasted link in this app, and the pending wait goes on by itself.
            await screen.run(() async {
              final link = Uri.parse(submission.value);
              await authflow.inspectLoginLink(link);
              await authflow.approveLoginLink(link);
            });
        }
      }
    } finally {
      // Leaving the page ends the flow, and the wait must not outlive it.
      wait?.cancel();
    }

    final finished = approved;
    if (finished is! AuthflowFinishedState) {
      throw expectedFinish(config);
    }
    return await screen.run(() => authflow.finishLogin(finished));
  }

  /// The state a stopped wait returned, or null when it was stopped before the check.
  Future<AuthflowState?> _settle(
    NativeAuthScreen screen,
    AuthflowCancellable wait,
  ) async {
    try {
      return await wait.future;
    } on CancelException {
      return null;
    } catch (e) {
      // The wait failed before it was stopped: tell the user, then carry on as if it was stopped.
      await screen.showMessage(describeNativeAuthError(e));
      return null;
    }
  }
}
