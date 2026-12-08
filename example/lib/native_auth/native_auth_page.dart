import 'package:flutter/material.dart' hide ColorScheme;
import 'package:flutter_authgear/flutter_authgear.dart';

import 'native_auth_email_link_flow.dart';
import 'native_auth_email_password_flow.dart';
import 'native_auth_flow_page.dart';
import 'native_auth_phone_otp_flow.dart';
import 'native_auth_promote_flow.dart';
import 'native_auth_reauth_flow.dart';
import 'native_auth_reset_password_flow.dart';
import 'native_auth_screen.dart';

// Authenticate in the app's own UI with the Authflow API, without a browser.
//
// Each flow file starts with the authgear.yaml config it needs. Paste the items of each
// file under the matching list of one `authentication_flow:` key, and add the project
// config below, which every flow needs:
//
// identity:
//   login_id:
//     keys:
//     - type: email
//     - type: phone
// authentication:
//   identities: [login_id, anonymous]
//   primary_authenticators: [password, oob_otp_email, oob_otp_sms]
//   secondary_authenticators: [oob_otp_sms]
//   secondary_authentication_mode: if_exists
// authenticator:
//   oob_otp:
//     email:
//       # Email OTP becomes a login link. This also affects Auth UI.
//       email_otp_mode: login_link
//     sms:
//       # Without this, SMS steps first ask to choose between WhatsApp and SMS.
//       phone_otp_mode: sms
//
// The client must be a first-party client. If it has x_authentication_flow_allowlist,
// list these flow names in it.

/// The list of flows. It pops with the user when a flow signs one in.
class NativeAuthPage extends StatelessWidget {
  final Authgear authgear;
  final bool authenticated;
  final bool anonymous;

  const NativeAuthPage({
    super.key,
    required this.authgear,
    required this.authenticated,
    required this.anonymous,
  });

  Future<void> _open(
    BuildContext context,
    String title,
    NativeAuthFlow flow,
  ) async {
    final userInfo = await Navigator.of(context).push<UserInfo>(
      MaterialPageRoute(
        builder: (context) => NativeAuthFlowPage(
          title: title,
          authgear: authgear,
          flow: flow,
        ),
      ),
    );
    if (userInfo != null && context.mounted) {
      Navigator.of(context).pop(userInfo);
    }
  }

  Widget _row(
    BuildContext context,
    String title,
    NativeAuthFlow flow, {
    bool enabled = true,
  }) {
    return ListTile(
      title: Text(title),
      enabled: enabled,
      onTap: enabled ? () => _open(context, title, flow) : null,
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Authenticate Natively")),
      body: ListView(
        children: [
          _section("Email + password + SMS 2FA"),
          _row(context, "Login",
              NativeAuthEmailPasswordFlow(NativeAuthEmailPasswordMode.login),
              enabled: !authenticated),
          _row(context, "Signup",
              NativeAuthEmailPasswordFlow(NativeAuthEmailPasswordMode.signup),
              enabled: !authenticated),
          _row(
              context,
              "Signup or Login",
              NativeAuthEmailPasswordFlow(
                  NativeAuthEmailPasswordMode.signupLogin),
              enabled: !authenticated),
          _section("Phone OTP"),
          _row(context, "Login", NativeAuthPhoneOtpFlow(signup: false),
              enabled: !authenticated),
          _row(context, "Signup", NativeAuthPhoneOtpFlow(signup: true),
              enabled: !authenticated),
          _section("Email link"),
          _row(context, "Login", NativeAuthEmailLinkFlow(),
              enabled: !authenticated),
          _section("Forgot password"),
          _row(context, "Reset with an email link",
              NativeAuthResetPasswordFlow(byLink: true)),
          _row(context, "Reset with an email code",
              NativeAuthResetPasswordFlow(byLink: false)),
          _section("Signed-in user"),
          _row(context, "Promote anonymous user", NativeAuthPromoteFlow(),
              enabled: authenticated && anonymous),
          _row(context, "Reauthenticate with password", NativeAuthReauthFlow(),
              enabled: authenticated && !anonymous),
        ],
      ),
    );
  }
}
