import 'authflow_enums.dart';

// The option and helper classes of the data of a step. Only the SDK builds them.

/// The bot protection a step requires.
class AuthflowBotProtection {
  final bool enabled;
  final AuthflowBotProtectionProviderType? providerType;

  AuthflowBotProtection({required this.enabled, required this.providerType});
}

/// The password history rule of a password policy.
class AuthflowPasswordHistory {
  final bool enabled;
  final int? size;
  final int? days;

  AuthflowPasswordHistory({
    required this.enabled,
    required this.size,
    required this.days,
  });
}

/// The rules a new password must follow.
class AuthflowPasswordPolicy {
  final int? minimumLength;
  final bool uppercaseRequired;
  final bool lowercaseRequired;
  final bool alphabetRequired;
  final bool digitRequired;
  final bool symbolRequired;
  final int? minimumZxcvbnScore;
  final AuthflowPasswordHistory? history;
  final List<String> excludedKeywords;

  AuthflowPasswordPolicy({
    required this.minimumLength,
    required this.uppercaseRequired,
    required this.lowercaseRequired,
    required this.alphabetRequired,
    required this.digitRequired,
    required this.symbolRequired,
    required this.minimumZxcvbnScore,
    required this.history,
    required this.excludedKeywords,
  });
}

/// The constraints of a form field.
class AuthflowFormFieldConstraints {
  final int? minLength;
  final int? maxLength;
  final List<String>? allowedCharacters;
  final String? pattern;
  final double? minimum;
  final double? maximum;

  AuthflowFormFieldConstraints({
    required this.minLength,
    required this.maxLength,
    required this.allowedCharacters,
    required this.pattern,
    required this.minimum,
    required this.maximum,
  });
}

/// A field of a form.
class AuthflowFormField {
  final String key;
  final AuthflowFormFieldType type;
  final bool required;

  /// `String`, `bool`, `int`, `double`, `Map<String, dynamic>`, `List<dynamic>` or null. A field of type `number`
  /// is always a `double`. A map or a list cannot be modified.
  final Object? value;
  final List<String> options;
  final List<String> suggestions;
  final AuthflowFormFieldConstraints? constraints;

  AuthflowFormField({
    required this.key,
    required this.type,
    required this.required,
    required this.value,
    required this.options,
    required this.suggestions,
    required this.constraints,
  });
}

/// A form with the fields of a step.
class AuthflowForm {
  final String? name;
  final List<AuthflowFormField> fields;

  AuthflowForm({required this.name, required this.fields});
}

/// A way to identify in an `identify` step.
class AuthflowIdentificationOption {
  final AuthflowIdentification identification;
  final AuthflowBotProtection? botProtection;
  final String? oauthProviderType;
  final String? oauthProviderAlias;
  final String? wechatAppType;
  final AuthflowOAuthProviderStatus? providerStatus;

  /// The raw WebAuthn request options. It cannot be modified.
  final Map<String, dynamic>? requestOptions;
  final String? serverName;
  final String? displayName;
  final String? userId;
  final AuthflowForm? form;

  AuthflowIdentificationOption({
    required this.identification,
    required this.botProtection,
    required this.oauthProviderType,
    required this.oauthProviderAlias,
    required this.wechatAppType,
    required this.providerStatus,
    required this.requestOptions,
    required this.serverName,
    required this.displayName,
    required this.userId,
    required this.form,
  });
}

/// A way to authenticate in an `authenticate` step.
class AuthflowAuthenticationOption {
  final AuthflowAuthentication authentication;
  final AuthflowBotProtection? botProtection;
  final AuthflowOtpForm? otpForm;
  final String? maskedDisplayName;
  final List<AuthflowOobChannel> channels;

  /// The raw WebAuthn request options. It cannot be modified.
  final Map<String, dynamic>? requestOptions;

  AuthflowAuthenticationOption({
    required this.authentication,
    required this.botProtection,
    required this.otpForm,
    required this.maskedDisplayName,
    required this.channels,
    required this.requestOptions,
  });
}

/// The claim a new authenticator is created for.
class AuthflowCreateAuthenticatorTarget {
  final String maskedDisplayName;
  final bool verificationRequired;

  AuthflowCreateAuthenticatorTarget({
    required this.maskedDisplayName,
    required this.verificationRequired,
  });
}

/// An authenticator that can be created in a `create_authenticator` step.
class AuthflowCreateAuthenticatorOption {
  final AuthflowAuthentication authentication;
  final AuthflowBotProtection? botProtection;
  final AuthflowOtpForm? otpForm;
  final List<AuthflowOobChannel> channels;
  final AuthflowPasswordPolicy? passwordPolicy;
  final AuthflowCreateAuthenticatorTarget? target;

  AuthflowCreateAuthenticatorOption({
    required this.authentication,
    required this.botProtection,
    required this.otpForm,
    required this.channels,
    required this.passwordPolicy,
    required this.target,
  });
}

/// An existing account a new identity can be linked to.
class AuthflowAccountLinkingOption {
  final AuthflowIdentification identification;
  final String? maskedDisplayName;
  final AuthflowAccountLinkingAction action;
  final AuthflowBotProtection? botProtection;
  final String? oauthProviderType;
  final String? oauthProviderAlias;
  final AuthflowOAuthProviderStatus? providerStatus;

  AuthflowAccountLinkingOption({
    required this.identification,
    required this.maskedDisplayName,
    required this.action,
    required this.botProtection,
    required this.oauthProviderType,
    required this.oauthProviderAlias,
    required this.providerStatus,
  });
}

/// A way to identify in an account recovery flow.
class AuthflowAccountRecoveryIdentificationOption {
  final AuthflowIdentification identification;
  final AuthflowBotProtection? botProtection;

  AuthflowAccountRecoveryIdentificationOption({
    required this.identification,
    required this.botProtection,
  });
}

/// A destination an account recovery code can be sent to.
class AuthflowAccountRecoveryDestinationOption {
  final String maskedDisplayName;
  final AuthflowOobChannel channel;
  final AuthflowOtpForm otpForm;

  AuthflowAccountRecoveryDestinationOption({
    required this.maskedDisplayName,
    required this.channel,
    required this.otpForm,
  });
}
