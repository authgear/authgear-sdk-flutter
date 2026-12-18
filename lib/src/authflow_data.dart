import 'authflow_enums.dart';
import 'authflow_options.dart';
import 'exception.dart';

/// The data of a step, chosen by `data.type`. Only the SDK builds it.
///
/// Open: a later SDK may add subclasses in a minor release. Keep a `default` branch.
class AuthflowData {
  const AuthflowData();
}

/// The step has no data. `action.identification` or `action.authentication` names the branch.
final class AuthflowEmptyData extends AuthflowData {
  const AuthflowEmptyData();
}

/// A `data.type` this SDK does not know. Its fields are in `action.rawData`.
final class AuthflowUnknownData extends AuthflowData {
  final String type;

  const AuthflowUnknownData(this.type);
}

/// The options of an `identify` step, one for each way to identify.
final class AuthflowIdentificationData extends AuthflowData {
  final List<AuthflowIdentificationOption> options;

  AuthflowIdentificationData({required this.options});
}

/// The options of an `authenticate` step, one for each way to authenticate.
final class AuthflowAuthenticationData extends AuthflowData {
  final List<AuthflowAuthenticationOption> options;
  final bool deviceTokenEnabled;

  AuthflowAuthenticationData({
    required this.options,
    required this.deviceTokenEnabled,
  });
}

/// The OAuth provider the user must be sent to, to continue an `identify` step.
final class AuthflowOAuthData extends AuthflowData {
  final String? oauthProviderAlias;
  final String? oauthProviderType;
  final String? oauthAuthorizationUrl;
  final String? wechatAppType;
  final AuthflowOAuthProviderStatus? providerStatus;

  AuthflowOAuthData({
    required this.oauthProviderAlias,
    required this.oauthProviderType,
    required this.oauthAuthorizationUrl,
    required this.wechatAppType,
    required this.providerStatus,
  });
}

/// The existing accounts the new identity can be linked to.
final class AuthflowAccountLinkingIdentificationData extends AuthflowData {
  final List<AuthflowAccountLinkingOption> options;

  AuthflowAccountLinkingIdentificationData({required this.options});
}

/// The options of a `create_authenticator` step.
final class AuthflowCreateAuthenticatorData extends AuthflowData {
  final List<AuthflowCreateAuthenticatorOption> options;

  AuthflowCreateAuthenticatorData({required this.options});
}

/// The recovery codes to show to the user.
final class AuthflowViewRecoveryCodeData extends AuthflowData {
  final List<String> recoveryCodes;

  AuthflowViewRecoveryCodeData({required this.recoveryCodes});
}

/// The form of a `fill_in_user_profile` or `fill_form` step.
final class AuthflowFillFormData extends AuthflowData {
  final AuthflowForm form;

  AuthflowFillFormData({required this.form});
}

/// The channels a one-time password can be sent through.
final class AuthflowSelectOobOtpChannelsData extends AuthflowData {
  final List<AuthflowOobChannel> channels;
  final String? maskedClaimValue;

  AuthflowSelectOobOtpChannelsData({
    required this.channels,
    required this.maskedClaimValue,
  });
}

/// A step that verifies a one-time password sent to the user, by code or by link.
final class AuthflowVerifyOobOtpData extends AuthflowData {
  final AuthflowOobChannel? channel;
  final AuthflowOtpForm? otpForm;

  /// The URL of the websocket of a login link, as the server sent it.
  final String? websocketUrl;
  final String? maskedClaimValue;
  final int? codeLength;
  final DateTime canResendAt;
  final bool canCheck;
  final bool failedAttemptRateLimitExceeded;

  /// Null when the server sent no status.
  final AuthflowDeliveryStatus? deliveryStatus;
  final ServerException? deliveryError;

  AuthflowVerifyOobOtpData({
    required this.channel,
    required this.otpForm,
    required this.websocketUrl,
    required this.maskedClaimValue,
    required this.codeLength,
    required this.canResendAt,
    required this.canCheck,
    required this.failedAttemptRateLimitExceeded,
    required this.deliveryStatus,
    required this.deliveryError,
  });
}

/// The WebAuthn creation options of a `prompt_create_passkey` step.
final class AuthflowCreatePasskeyData extends AuthflowData {
  /// The raw WebAuthn creation options. It cannot be modified.
  final Map<String, dynamic>? creationOptions;
  final bool allowDoNotAskAgain;

  AuthflowCreatePasskeyData({
    required this.creationOptions,
    required this.allowDoNotAskAgain,
  });
}

/// The secret of an authenticator app (TOTP) to set up.
final class AuthflowCreateTotpData extends AuthflowData {
  final String secret;
  final String otpauthUri;

  AuthflowCreateTotpData({required this.secret, required this.otpauthUri});
}

/// The password policy of a step that asks for a new password.
final class AuthflowNewPasswordData extends AuthflowData {
  final AuthflowPasswordPolicy? passwordPolicy;
  final String? maskedTarget;
  final AuthflowForceChangePasswordReason? forceChangeReason;

  AuthflowNewPasswordData({
    required this.passwordPolicy,
    required this.maskedTarget,
    required this.forceChangeReason,
  });
}

/// The options of the `identify` step of an account recovery flow.
final class AuthflowAccountRecoveryIdentificationData extends AuthflowData {
  final List<AuthflowAccountRecoveryIdentificationOption> options;

  AuthflowAccountRecoveryIdentificationData({required this.options});
}

/// The destinations the account recovery code can be sent to.
final class AuthflowAccountRecoverySelectDestinationData extends AuthflowData {
  final List<AuthflowAccountRecoveryDestinationOption> options;

  AuthflowAccountRecoverySelectDestinationData({required this.options});
}

/// A step that verifies the account recovery code, which is sent by code or by link.
final class AuthflowAccountRecoveryVerifyCodeData extends AuthflowData {
  final String maskedDisplayName;
  final AuthflowOobChannel channel;
  final AuthflowOtpForm otpForm;
  final int? codeLength;
  final DateTime canResendAt;
  final bool failedAttemptRateLimitExceeded;

  AuthflowAccountRecoveryVerifyCodeData({
    required this.maskedDisplayName,
    required this.channel,
    required this.otpForm,
    required this.codeLength,
    required this.canResendAt,
    required this.failedAttemptRateLimitExceeded,
  });
}

/// The data of a finished flow.
final class AuthflowFinishedData extends AuthflowData {
  /// Internal. Not for use by apps. It is a secret: never log it.
  final String? internalCode;
  final String? finishRedirectUri;

  AuthflowFinishedData({
    required this.internalCode,
    required this.finishRedirectUri,
  });
}
