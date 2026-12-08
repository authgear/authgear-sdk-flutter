import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_screen.dart';
import 'native_auth_support.dart';

// Email + password, with SMS as the second factor.
// Paste these items under `authentication_flow:` in authgear.yaml, with the
// project config in native_auth_page.dart:
//
// signup_flows:
// - name: demo_email_password_sms_2fa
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
//       - type: create_authenticator
//         one_of:
//         - authentication: secondary_oob_otp_sms
// login_flows:
// - name: demo_email_password_sms_2fa
//   steps:
//   - type: identify
//     one_of:
//     - identification: email
//   - type: authenticate
//     one_of:
//     - authentication: primary_password
//   # Optional, so a user without SMS 2FA, such as a promoted user, can log in.
//   - type: authenticate
//     optional: true
//     one_of:
//     - authentication: secondary_oob_otp_sms
//   - type: check_account_status
// signup_login_flows:
// - name: demo_email_password_sms_2fa
//   steps:
//   - type: identify
//     one_of:
//     - identification: email
//       signup_flow: demo_email_password_sms_2fa
//       login_flow: demo_email_password_sms_2fa

enum NativeAuthEmailPasswordMode { login, signup, signupLogin }

class NativeAuthEmailPasswordFlow implements NativeAuthFlow {
  static const flowName = "demo_email_password_sms_2fa";
  static const config = "native_auth_email_password_flow.dart";

  final NativeAuthEmailPasswordMode mode;

  NativeAuthEmailPasswordFlow(this.mode);

  @override
  Future<UserInfo?> run(NativeAuthScreen screen) async {
    final authflow = screen.authgear.authflow;
    final started = await screen.run(() {
      switch (mode) {
        case NativeAuthEmailPasswordMode.login:
          return authflow.login(name: flowName);
        case NativeAuthEmailPasswordMode.signup:
          return authflow.signup(name: flowName);
        case NativeAuthEmailPasswordMode.signupLogin:
          return authflow.signupLogin(name: flowName);
      }
    });
    if (started == null) {
      return null;
    }
    expectStep(started, AuthflowActionType.identify, config);

    // The email. A signupLogin flow becomes a login or a signup flow once the email is entered.
    var state = await askInput(
      screen,
      started,
      message: "Enter your email.",
      field: NativeAuthField.email,
      buttonTitle: "Continue",
      toInput: (email) => {"identification": "email", "login_id": email},
      validate: (next) => expectStep(
        next,
        next.type == AuthflowType.login
            ? AuthflowActionType.authenticate
            : AuthflowActionType.verify,
        config,
      ),
    );

    if (state is! AuthflowFinishedState && state.type == AuthflowType.login) {
      state = await _login(screen, state);
    } else if (state is! AuthflowFinishedState) {
      state = await _signup(screen, state);
    }
    final finished = state;
    if (finished is! AuthflowFinishedState) {
      throw expectedFinish(config);
    }
    return await screen.run(() {
      switch (mode) {
        case NativeAuthEmailPasswordMode.login:
          return authflow.finishLogin(finished);
        case NativeAuthEmailPasswordMode.signup:
          return authflow.finishSignup(finished);
        case NativeAuthEmailPasswordMode.signupLogin:
          return authflow.finishSignupLogin(finished);
      }
    });
  }

  Future<AuthflowState> _signup(
      NativeAuthScreen screen, AuthflowState verifyEmail) async {
    var state = await askInput(
      screen,
      verifyEmail,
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
      buttonTitle: "Continue",
      toInput: (password) => {
        "authentication": "primary_password",
        "new_password": password,
      },
      validate: (next) =>
          expectStep(next, AuthflowActionType.createAuthenticator, config),
    );
    state = await askInput(
      screen,
      state,
      message: "Enter the phone number that receives your two-factor codes.",
      field: NativeAuthField.phone,
      buttonTitle: "Send code",
      toInput: (phone) => {
        "authentication": "secondary_oob_otp_sms",
        "target": phone,
      },
      validate: (next) =>
          expectStep(next, AuthflowActionType.createAuthenticator, config),
    );
    return await askInput(
      screen,
      state,
      message: "Enter the code sent to your phone.",
      field: NativeAuthField.code,
      buttonTitle: "Verify",
      canResend: true,
      toInput: (code) => {"code": code},
    );
  }

  Future<AuthflowState> _login(
      NativeAuthScreen screen, AuthflowState authenticate) async {
    final state = await askInput(
      screen,
      authenticate,
      message: "Enter your password.",
      field: NativeAuthField.password,
      buttonTitle: "Log in",
      toInput: (password) => {
        "authentication": "primary_password",
        "password": password,
      },
      validate: (next) =>
          expectStep(next, AuthflowActionType.authenticate, config),
    );
    if (state is AuthflowFinishedState) {
      // The second factor is optional, so a user without one is done.
      return state;
    }
    // The second factor: pick the SMS option, which sends the code.
    final codeSent = await screen.run(() async {
      final index = authenticationOptionIndex(
        state,
        AuthflowAuthentication.secondaryOobOtpSms,
        config,
      );
      final next = await state.input(AuthflowInput({
        "authentication": "secondary_oob_otp_sms",
        "index": index,
      }));
      expectStep(next, AuthflowActionType.authenticate, config);
      return next;
    });
    if (codeSent == null) {
      throw expectedFinish(config);
    }
    return await askInput(
      screen,
      codeSent,
      message: "Enter the code sent to your phone.",
      field: NativeAuthField.code,
      buttonTitle: "Verify",
      canResend: true,
      toInput: (code) => {"code": code},
    );
  }
}
