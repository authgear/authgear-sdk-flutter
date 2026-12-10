// Each enum below is open: it has an `unknown` entry for a value the SDK does not know, and a later SDK may add
// entries in a minor release. The raw string of an unknown value is in AuthflowState.rawType, AuthflowAction.rawType,
// rawIdentification and rawAuthentication, and for a value inside the data of a step, in AuthflowAction.rawData.

/// The type of an Authentication Flow.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowType {
  signup,
  promote,
  login,
  signupLogin,
  reauth,
  accountRecovery,
  unknown
}

extension AuthflowTypeExtension on AuthflowType {
  String get value {
    switch (this) {
      case AuthflowType.signup:
        return "signup";
      case AuthflowType.promote:
        return "promote";
      case AuthflowType.login:
        return "login";
      case AuthflowType.signupLogin:
        return "signup_login";
      case AuthflowType.reauth:
        return "reauth";
      case AuthflowType.accountRecovery:
        return "account_recovery";
      case AuthflowType.unknown:
        return "";
    }
  }
}

AuthflowType authflowTypeFromValue(String? raw) => authflowEnumFromValue(
    AuthflowType.values, (e) => e.value, raw, AuthflowType.unknown);

/// Internal. The method that finishes a flow of [type], or null when it has none.
String? authflowFinishFunctionName(AuthflowType type) {
  switch (type) {
    case AuthflowType.login:
      return "finishLogin()";
    case AuthflowType.signup:
      return "finishSignup()";
    case AuthflowType.signupLogin:
      return "finishSignupLogin()";
    case AuthflowType.reauth:
      return "finishReauth()";
    case AuthflowType.promote:
      return "finishPromote()";
    case AuthflowType.accountRecovery:
    case AuthflowType.unknown:
      return null;
  }
}

/// The type of the current step.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowActionType {
  finished,
  identify,
  authenticate,
  createAuthenticator,
  verify,
  fillInUserProfile,
  fillForm,
  viewRecoveryCode,
  promptCreatePasskey,
  terminateOtherSessions,
  checkAccountStatus,
  changePassword,
  selectDestination,
  verifyAccountRecoveryCode,
  resetPassword,
  unknown
}

extension AuthflowActionTypeExtension on AuthflowActionType {
  String get value {
    switch (this) {
      case AuthflowActionType.finished:
        return "finished";
      case AuthflowActionType.identify:
        return "identify";
      case AuthflowActionType.authenticate:
        return "authenticate";
      case AuthflowActionType.createAuthenticator:
        return "create_authenticator";
      case AuthflowActionType.verify:
        return "verify";
      case AuthflowActionType.fillInUserProfile:
        return "fill_in_user_profile";
      case AuthflowActionType.fillForm:
        return "fill_form";
      case AuthflowActionType.viewRecoveryCode:
        return "view_recovery_code";
      case AuthflowActionType.promptCreatePasskey:
        return "prompt_create_passkey";
      case AuthflowActionType.terminateOtherSessions:
        return "terminate_other_sessions";
      case AuthflowActionType.checkAccountStatus:
        return "check_account_status";
      case AuthflowActionType.changePassword:
        return "change_password";
      case AuthflowActionType.selectDestination:
        return "select_destination";
      case AuthflowActionType.verifyAccountRecoveryCode:
        return "verify_account_recovery_code";
      case AuthflowActionType.resetPassword:
        return "reset_password";
      case AuthflowActionType.unknown:
        return "";
    }
  }
}

AuthflowActionType authflowActionTypeFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowActionType.values, (e) => e.value, raw,
        AuthflowActionType.unknown);

/// How the user identifies themselves.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowIdentification {
  email,
  phone,
  username,
  oauth,
  passkey,
  idToken,
  ldap,
  selectAccount,
  unknown
}

extension AuthflowIdentificationExtension on AuthflowIdentification {
  String get value {
    switch (this) {
      case AuthflowIdentification.email:
        return "email";
      case AuthflowIdentification.phone:
        return "phone";
      case AuthflowIdentification.username:
        return "username";
      case AuthflowIdentification.oauth:
        return "oauth";
      case AuthflowIdentification.passkey:
        return "passkey";
      case AuthflowIdentification.idToken:
        return "id_token";
      case AuthflowIdentification.ldap:
        return "ldap";
      case AuthflowIdentification.selectAccount:
        return "select_account";
      case AuthflowIdentification.unknown:
        return "";
    }
  }
}

AuthflowIdentification authflowIdentificationFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowIdentification.values, (e) => e.value, raw,
        AuthflowIdentification.unknown);

/// How the user authenticates.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowAuthentication {
  primaryPassword,
  primaryPasskey,
  primaryOobOtpEmail,
  primaryOobOtpSms,
  secondaryPassword,
  secondaryTotp,
  secondaryOobOtpEmail,
  secondaryOobOtpSms,
  recoveryCode,
  deviceToken,
  unknown
}

extension AuthflowAuthenticationExtension on AuthflowAuthentication {
  String get value {
    switch (this) {
      case AuthflowAuthentication.primaryPassword:
        return "primary_password";
      case AuthflowAuthentication.primaryPasskey:
        return "primary_passkey";
      case AuthflowAuthentication.primaryOobOtpEmail:
        return "primary_oob_otp_email";
      case AuthflowAuthentication.primaryOobOtpSms:
        return "primary_oob_otp_sms";
      case AuthflowAuthentication.secondaryPassword:
        return "secondary_password";
      case AuthflowAuthentication.secondaryTotp:
        return "secondary_totp";
      case AuthflowAuthentication.secondaryOobOtpEmail:
        return "secondary_oob_otp_email";
      case AuthflowAuthentication.secondaryOobOtpSms:
        return "secondary_oob_otp_sms";
      case AuthflowAuthentication.recoveryCode:
        return "recovery_code";
      case AuthflowAuthentication.deviceToken:
        return "device_token";
      case AuthflowAuthentication.unknown:
        return "";
    }
  }
}

AuthflowAuthentication authflowAuthenticationFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowAuthentication.values, (e) => e.value, raw,
        AuthflowAuthentication.unknown);

/// Whether the user types a code or opens a link.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowOtpForm { code, link, unknown }

extension AuthflowOtpFormExtension on AuthflowOtpForm {
  String get value {
    switch (this) {
      case AuthflowOtpForm.code:
        return "code";
      case AuthflowOtpForm.link:
        return "link";
      case AuthflowOtpForm.unknown:
        return "";
    }
  }
}

AuthflowOtpForm authflowOtpFormFromValue(String? raw) => authflowEnumFromValue(
    AuthflowOtpForm.values, (e) => e.value, raw, AuthflowOtpForm.unknown);

/// The channel a code or link is sent through.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowOobChannel { sms, email, whatsapp, unknown }

extension AuthflowOobChannelExtension on AuthflowOobChannel {
  String get value {
    switch (this) {
      case AuthflowOobChannel.sms:
        return "sms";
      case AuthflowOobChannel.email:
        return "email";
      case AuthflowOobChannel.whatsapp:
        return "whatsapp";
      case AuthflowOobChannel.unknown:
        return "";
    }
  }
}

AuthflowOobChannel authflowOobChannelFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowOobChannel.values, (e) => e.value, raw,
        AuthflowOobChannel.unknown);

/// The delivery status of a code or link.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowDeliveryStatus { sending, failed, sent, unknown }

extension AuthflowDeliveryStatusExtension on AuthflowDeliveryStatus {
  String get value {
    switch (this) {
      case AuthflowDeliveryStatus.sending:
        return "sending";
      case AuthflowDeliveryStatus.failed:
        return "failed";
      case AuthflowDeliveryStatus.sent:
        return "sent";
      case AuthflowDeliveryStatus.unknown:
        return "";
    }
  }
}

AuthflowDeliveryStatus authflowDeliveryStatusFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowDeliveryStatus.values, (e) => e.value, raw,
        AuthflowDeliveryStatus.unknown);

/// The status of an OAuth provider.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowOAuthProviderStatus {
  active,
  missingCredentials,
  usingDemoCredentials,
  unknown
}

extension AuthflowOAuthProviderStatusExtension on AuthflowOAuthProviderStatus {
  String get value {
    switch (this) {
      case AuthflowOAuthProviderStatus.active:
        return "active";
      case AuthflowOAuthProviderStatus.missingCredentials:
        return "missing_credentials";
      case AuthflowOAuthProviderStatus.usingDemoCredentials:
        return "using_demo_credentials";
      case AuthflowOAuthProviderStatus.unknown:
        return "";
    }
  }
}

AuthflowOAuthProviderStatus authflowOAuthProviderStatusFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowOAuthProviderStatus.values, (e) => e.value,
        raw, AuthflowOAuthProviderStatus.unknown);

/// The bot protection provider.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowBotProtectionProviderType { cloudflare, recaptchav2, unknown }

extension AuthflowBotProtectionProviderTypeExtension
    on AuthflowBotProtectionProviderType {
  String get value {
    switch (this) {
      case AuthflowBotProtectionProviderType.cloudflare:
        return "cloudflare";
      case AuthflowBotProtectionProviderType.recaptchav2:
        return "recaptchav2";
      case AuthflowBotProtectionProviderType.unknown:
        return "";
    }
  }
}

AuthflowBotProtectionProviderType authflowBotProtectionProviderTypeFromValue(
        String? raw) =>
    authflowEnumFromValue(AuthflowBotProtectionProviderType.values,
        (e) => e.value, raw, AuthflowBotProtectionProviderType.unknown);

/// What to do with an account that can be linked.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowAccountLinkingAction { loginAndLink, unknown }

extension AuthflowAccountLinkingActionExtension
    on AuthflowAccountLinkingAction {
  String get value {
    switch (this) {
      case AuthflowAccountLinkingAction.loginAndLink:
        return "login_and_link";
      case AuthflowAccountLinkingAction.unknown:
        return "";
    }
  }
}

AuthflowAccountLinkingAction authflowAccountLinkingActionFromValue(
        String? raw) =>
    authflowEnumFromValue(AuthflowAccountLinkingAction.values, (e) => e.value,
        raw, AuthflowAccountLinkingAction.unknown);

/// Why the user must change their password.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowForceChangePasswordReason { policy, expiry, unknown }

extension AuthflowForceChangePasswordReasonExtension
    on AuthflowForceChangePasswordReason {
  String get value {
    switch (this) {
      case AuthflowForceChangePasswordReason.policy:
        return "policy";
      case AuthflowForceChangePasswordReason.expiry:
        return "expiry";
      case AuthflowForceChangePasswordReason.unknown:
        return "";
    }
  }
}

AuthflowForceChangePasswordReason authflowForceChangePasswordReasonFromValue(
        String? raw) =>
    authflowEnumFromValue(AuthflowForceChangePasswordReason.values,
        (e) => e.value, raw, AuthflowForceChangePasswordReason.unknown);

/// The type of a form field.
///
/// Open: a later SDK may add entries in a minor release. Keep a `default` branch.
enum AuthflowFormFieldType {
  string,
  integer,
  number,
  boolean,
  enumeration,
  date,
  email,
  phoneNumber,
  url,
  countryCode,
  timezone,
  address,
  unknown
}

extension AuthflowFormFieldTypeExtension on AuthflowFormFieldType {
  String get value {
    switch (this) {
      case AuthflowFormFieldType.string:
        return "string";
      case AuthflowFormFieldType.integer:
        return "integer";
      case AuthflowFormFieldType.number:
        return "number";
      case AuthflowFormFieldType.boolean:
        return "boolean";
      case AuthflowFormFieldType.enumeration:
        return "enum";
      case AuthflowFormFieldType.date:
        return "date";
      case AuthflowFormFieldType.email:
        return "email";
      case AuthflowFormFieldType.phoneNumber:
        return "phone_number";
      case AuthflowFormFieldType.url:
        return "url";
      case AuthflowFormFieldType.countryCode:
        return "country_code";
      case AuthflowFormFieldType.timezone:
        return "timezone";
      case AuthflowFormFieldType.address:
        return "address";
      case AuthflowFormFieldType.unknown:
        return "";
    }
  }
}

AuthflowFormFieldType authflowFormFieldTypeFromValue(String? raw) =>
    authflowEnumFromValue(AuthflowFormFieldType.values, (e) => e.value, raw,
        AuthflowFormFieldType.unknown);

T authflowEnumFromValue<T extends Enum>(
  List<T> values,
  String Function(T) valueOf,
  String? raw,
  T unknown,
) {
  for (final v in values) {
    if (v != unknown && valueOf(v) == raw) {
      return v;
    }
  }
  return unknown;
}
