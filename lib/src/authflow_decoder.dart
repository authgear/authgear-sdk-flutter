import 'dart:convert';

import 'authflow_action.dart';
import 'authflow_data.dart';
import 'authflow_enums.dart';
import 'authflow_json.dart';
import 'authflow_options.dart';
import 'authflow_state.dart';
import 'authflow_state_context.dart';
import 'exception.dart';

// Decodes the `result` of a response of the Authentication Flow API.
//
// It is written over decoded JSON rather than with generated classes, because the class of `action.data` is chosen by
// `action.type` and `data.type` together, and some keys have a legacy twin. It never converts keys from snake case: the
// raw WebAuthn JSON must keep its keys.

/// The `result` object of a response body.
Map<String, dynamic> decodeAuthflowResult(String body) {
  final Object? element;
  try {
    element = jsonDecode(body);
  } on FormatException {
    throw const AuthgearException(
      FormatException("invalid authentication flow response"),
    );
  }
  final result = element is Map ? element["result"] : null;
  if (result is! Map) {
    throw const AuthgearException(
      FormatException("invalid authentication flow response"),
    );
  }
  return authflowFreeze(result) as Map<String, dynamic>;
}

AuthflowState decodeAuthflowState(
  Map<String, dynamic> result,
  AuthflowStateContext context,
) {
  final frozen = authflowFreeze(result) as Map<String, dynamic>;
  final stateToken = frozen.authflowRequiredString("state_token");
  final rawType = frozen.authflowString("type") ?? "";
  final type = authflowTypeFromValue(rawType);
  final name = frozen.authflowString("name") ?? "";
  final action = _decodeAction(frozen.authflowObject("action"));

  final data = action.data;
  // Account recovery issues no code, so a finished account recovery flow stays a plain state.
  if (data is AuthflowFinishedData &&
      context.createdFlowType != AuthflowType.accountRecovery) {
    final code = data.internalCode ??
        authflowInvalidResponse("a finished flow has no code");
    return AuthflowFinishedState(
      stateToken: stateToken,
      type: type,
      rawType: rawType,
      name: name,
      action: action,
      internalRawResult: frozen,
      internalContext: context,
      internalCode: code,
    );
  }
  if (data is AuthflowVerifyOobOtpData &&
      data.otpForm == AuthflowOtpForm.link &&
      data.websocketUrl != null) {
    try {
      Uri.parse(data.websocketUrl!);
    } on FormatException {
      authflowInvalidResponse("invalid websocket_url");
    }
    return AuthflowLoginLinkState(
      stateToken: stateToken,
      type: type,
      rawType: rawType,
      name: name,
      action: action,
      internalRawResult: frozen,
      internalContext: context,
      data: data,
    );
  }
  return AuthflowState(
    stateToken: stateToken,
    type: type,
    rawType: rawType,
    name: name,
    action: action,
    internalRawResult: frozen,
    internalContext: context,
  );
}

/// `action` is absent when the server's input pointer is the flow root.
AuthflowAction _decodeAction(Map<String, dynamic>? action) {
  if (action == null) {
    return AuthflowAction(
      type: AuthflowActionType.unknown,
      identification: null,
      authentication: null,
      data: const AuthflowEmptyData(),
      rawType: "",
      rawIdentification: null,
      rawAuthentication: null,
      rawData: const {},
    );
  }
  final rawType = action.authflowString("type") ?? "";
  final type = authflowActionTypeFromValue(rawType);
  final rawIdentification = action.authflowString("identification");
  final rawAuthentication = action.authflowString("authentication");
  final rawData = action.authflowObject("data") ?? const <String, dynamic>{};
  return AuthflowAction(
    type: type,
    identification: rawIdentification == null
        ? null
        : authflowIdentificationFromValue(rawIdentification),
    authentication: rawAuthentication == null
        ? null
        : authflowAuthenticationFromValue(rawAuthentication),
    data: _decodeData(type, rawData),
    rawType: rawType,
    rawIdentification: rawIdentification,
    rawAuthentication: rawAuthentication,
    rawData: rawData,
  );
}

/// The class is chosen in this order, because `data.type` alone cannot choose it:
/// a finished action first (its data has no `type`), then an absent `data.type`, then the known types.
AuthflowData _decodeData(
  AuthflowActionType actionType,
  Map<String, dynamic> data,
) {
  if (actionType == AuthflowActionType.finished) {
    return AuthflowFinishedData(
      internalCode: data.authflowString("code"),
      finishRedirectUri: data.authflowString("finish_redirect_uri"),
    );
  }
  final dataType = data.authflowString("type");
  if (dataType == null) {
    return const AuthflowEmptyData();
  }
  switch (dataType) {
    case "identification_data":
      return AuthflowIdentificationData(
        options:
            data.authflowObjectList("options", _decodeIdentificationOption),
      );
    case "authentication_data":
      return AuthflowAuthenticationData(
        options: data.authflowObjectList(
          "options",
          _decodeAuthenticationOption,
        ),
        deviceTokenEnabled: data.authflowBoolean("device_token_enabled", false),
      );
    case "oauth_data":
      final status = data.authflowString("provider_status");
      return AuthflowOAuthData(
        oauthProviderAlias: data.authflowString("oauth_provider_alias") ??
            data.authflowString("alias"),
        oauthProviderType: data.authflowString("oauth_provider_type"),
        oauthAuthorizationUrl: data.authflowString("oauth_authorization_url"),
        wechatAppType: data.authflowString("wechat_app_type"),
        providerStatus: status == null
            ? null
            : authflowOAuthProviderStatusFromValue(status),
      );
    case "account_linking_identification_data":
      return AuthflowAccountLinkingIdentificationData(
        options:
            data.authflowObjectList("options", _decodeAccountLinkingOption),
      );
    case "create_authenticator_data":
      return AuthflowCreateAuthenticatorData(
        options: data.authflowObjectList(
          "options",
          _decodeCreateAuthenticatorOption,
        ),
      );
    case "view_recovery_code_data":
      return AuthflowViewRecoveryCodeData(
        recoveryCodes: data.authflowStringList("recovery_codes"),
      );
    case "fill_form_data":
      return AuthflowFillFormData(
        form: _decodeForm(
          data.authflowObject("form") ??
              authflowInvalidResponse("missing form"),
        ),
      );
    case "select_oob_otp_channels_data":
      return AuthflowSelectOobOtpChannelsData(
        channels: List.unmodifiable(
          data.authflowStringList("channels").map(authflowOobChannelFromValue),
        ),
        maskedClaimValue: data.authflowString("masked_claim_value"),
      );
    case "verify_oob_otp_data":
      return _decodeVerifyOobOtpData(data);
    case "create_passkey_data":
      return AuthflowCreatePasskeyData(
        creationOptions: data.authflowObject("creation_options"),
        allowDoNotAskAgain:
            data.authflowBoolean("allow_do_not_ask_again", false),
      );
    case "create_totp_data":
      return AuthflowCreateTotpData(
        secret: data.authflowRequiredString("secret"),
        otpauthUri: data.authflowRequiredString("otpauth_uri"),
      );
    case "new_password_data":
      final policy = data.authflowObject("password_policy");
      final reason = data.authflowString("force_change_reason");
      return AuthflowNewPasswordData(
        passwordPolicy: policy == null ? null : _decodePasswordPolicy(policy),
        maskedTarget: data.authflowString("masked_target"),
        forceChangeReason: reason == null
            ? null
            : authflowForceChangePasswordReasonFromValue(reason),
      );
    case "account_recovery_identification_data":
      return AuthflowAccountRecoveryIdentificationData(
        options: data.authflowObjectList(
          "options",
          (o) => AuthflowAccountRecoveryIdentificationOption(
            identification: authflowIdentificationFromValue(
              o.authflowRequiredString("identification"),
            ),
            botProtection: _decodeOptionalBotProtection(o),
          ),
        ),
      );
    case "account_recovery_select_destination_data":
      return AuthflowAccountRecoverySelectDestinationData(
        options: data.authflowObjectList(
          "options",
          (o) => AuthflowAccountRecoveryDestinationOption(
            maskedDisplayName: o.authflowRequiredString("masked_display_name"),
            channel: authflowOobChannelFromValue(
              o.authflowRequiredString("channel"),
            ),
            otpForm: authflowOtpFormFromValue(
              o.authflowRequiredString("otp_form"),
            ),
          ),
        ),
      );
    case "account_recovery_verify_code_data":
      return AuthflowAccountRecoveryVerifyCodeData(
        maskedDisplayName: data.authflowRequiredString("masked_display_name"),
        channel: authflowOobChannelFromValue(
          data.authflowRequiredString("channel"),
        ),
        otpForm: authflowOtpFormFromValue(
          data.authflowRequiredString("otp_form"),
        ),
        codeLength: data.authflowInt("code_length"),
        canResendAt: authflowDecodeDate(
          data.authflowRequiredString("can_resend_at"),
        ),
        failedAttemptRateLimitExceeded: data.authflowBoolean(
          "failed_attempt_rate_limit_exceeded",
          false,
        ),
      );
    default:
      return AuthflowUnknownData(dataType);
  }
}

AuthflowVerifyOobOtpData _decodeVerifyOobOtpData(Map<String, dynamic> data) {
  // The server always sends delivery_status, as "" when there is none.
  final status = data.authflowString("delivery_status") ?? "";
  final channel = data.authflowString("channel");
  final otpForm = data.authflowString("otp_form");
  final deliveryError = data.authflowObject("delivery_error");
  return AuthflowVerifyOobOtpData(
    channel: channel == null ? null : authflowOobChannelFromValue(channel),
    otpForm: otpForm == null ? null : authflowOtpFormFromValue(otpForm),
    websocketUrl: data.authflowString("websocket_url"),
    maskedClaimValue: data.authflowString("masked_claim_value"),
    codeLength: data.authflowInt("code_length"),
    canResendAt: authflowDecodeDate(
      data.authflowRequiredString("can_resend_at"),
    ),
    canCheck: data.authflowBoolean("can_check", false),
    failedAttemptRateLimitExceeded: data.authflowBoolean(
      "failed_attempt_rate_limit_exceeded",
      false,
    ),
    deliveryStatus:
        status.isEmpty ? null : authflowDeliveryStatusFromValue(status),
    deliveryError: deliveryError == null
        ? null
        : ServerException(
            name: deliveryError.authflowRequiredString("name"),
            reason: deliveryError.authflowRequiredString("reason"),
            message: deliveryError.authflowRequiredString("message"),
            info: deliveryError["info"],
          ),
  );
}

AuthflowBotProtection? _decodeOptionalBotProtection(Map<String, dynamic> o) {
  final b = o.authflowObject("bot_protection");
  if (b == null) {
    return null;
  }
  final type = b.authflowObject("provider")?.authflowString("type");
  return AuthflowBotProtection(
    enabled: b.authflowBoolean("enabled", false),
    providerType:
        type == null ? null : authflowBotProtectionProviderTypeFromValue(type),
  );
}

AuthflowPasswordPolicy _decodePasswordPolicy(Map<String, dynamic> o) {
  final history = o.authflowObject("history");
  return AuthflowPasswordPolicy(
    minimumLength: o.authflowInt("minimum_length"),
    uppercaseRequired: o.authflowBoolean("uppercase_required", false),
    lowercaseRequired: o.authflowBoolean("lowercase_required", false),
    alphabetRequired: o.authflowBoolean("alphabet_required", false),
    digitRequired: o.authflowBoolean("digit_required", false),
    symbolRequired: o.authflowBoolean("symbol_required", false),
    minimumZxcvbnScore: o.authflowInt("minimum_zxcvbn_score"),
    history: history == null
        ? null
        : AuthflowPasswordHistory(
            enabled: history.authflowBoolean("enabled", false),
            size: history.authflowInt("size"),
            days: history.authflowInt("days"),
          ),
    excludedKeywords: o.authflowStringList("excluded_keywords"),
  );
}

AuthflowForm _decodeForm(Map<String, dynamic> o) {
  return AuthflowForm(
    name: o.authflowString("name"),
    fields: o.authflowObjectList("fields", _decodeFormField),
  );
}

AuthflowFormField _decodeFormField(Map<String, dynamic> o) {
  final type = authflowFormFieldTypeFromValue(o.authflowRequiredString("type"));
  var value = o["value"];
  // Go sends a whole number without a fraction, but the value of a number field is a double.
  if (type == AuthflowFormFieldType.number && value is int) {
    value = value.toDouble();
  }
  final constraints = o.authflowObject("constraints");
  return AuthflowFormField(
    key: o.authflowRequiredString("key"),
    type: type,
    required: o.authflowBoolean("required", false),
    value: value,
    // Each option is an object, `{ "value": ... }`.
    options: List.unmodifiable(
      o.authflowObjectList("options", (v) => v.authflowRequiredString("value")),
    ),
    suggestions: o.authflowStringList("suggestions"),
    constraints: constraints == null
        ? null
        : AuthflowFormFieldConstraints(
            minLength: constraints.authflowInt("min_length"),
            maxLength: constraints.authflowInt("max_length"),
            allowedCharacters: constraints["allowed_characters"] == null
                ? null
                : constraints.authflowStringList("allowed_characters"),
            pattern: constraints.authflowString("pattern"),
            minimum: constraints.authflowDouble("minimum"),
            maximum: constraints.authflowDouble("maximum"),
          ),
  );
}

AuthflowIdentificationOption _decodeIdentificationOption(
  Map<String, dynamic> o,
) {
  final status = o.authflowString("provider_status");
  final form = o.authflowObject("form");
  return AuthflowIdentificationOption(
    identification: authflowIdentificationFromValue(
      o.authflowRequiredString("identification"),
    ),
    botProtection: _decodeOptionalBotProtection(o),
    // provider_type and alias are legacy twins of oauth_provider_type and oauth_provider_alias.
    oauthProviderType: o.authflowString("oauth_provider_type") ??
        o.authflowString("provider_type"),
    oauthProviderAlias:
        o.authflowString("oauth_provider_alias") ?? o.authflowString("alias"),
    wechatAppType: o.authflowString("wechat_app_type"),
    providerStatus:
        status == null ? null : authflowOAuthProviderStatusFromValue(status),
    requestOptions: o.authflowObject("request_options"),
    serverName: o.authflowString("server_name"),
    displayName: o.authflowString("display_name"),
    userId: o.authflowString("user_id"),
    form: form == null ? null : _decodeForm(form),
  );
}

AuthflowAuthenticationOption _decodeAuthenticationOption(
  Map<String, dynamic> o,
) {
  final otpForm = o.authflowString("otp_form");
  return AuthflowAuthenticationOption(
    authentication: authflowAuthenticationFromValue(
      o.authflowRequiredString("authentication"),
    ),
    botProtection: _decodeOptionalBotProtection(o),
    otpForm: otpForm == null ? null : authflowOtpFormFromValue(otpForm),
    maskedDisplayName: o.authflowString("masked_display_name"),
    channels: List.unmodifiable(
      o.authflowStringList("channels").map(authflowOobChannelFromValue),
    ),
    requestOptions: o.authflowObject("request_options"),
  );
}

AuthflowCreateAuthenticatorOption _decodeCreateAuthenticatorOption(
  Map<String, dynamic> o,
) {
  final otpForm = o.authflowString("otp_form");
  final policy = o.authflowObject("password_policy");
  final target = o.authflowObject("target");
  return AuthflowCreateAuthenticatorOption(
    authentication: authflowAuthenticationFromValue(
      o.authflowRequiredString("authentication"),
    ),
    botProtection: _decodeOptionalBotProtection(o),
    otpForm: otpForm == null ? null : authflowOtpFormFromValue(otpForm),
    channels: List.unmodifiable(
      o.authflowStringList("channels").map(authflowOobChannelFromValue),
    ),
    passwordPolicy: policy == null ? null : _decodePasswordPolicy(policy),
    target: target == null
        ? null
        : AuthflowCreateAuthenticatorTarget(
            maskedDisplayName: target.authflowRequiredString(
              "masked_display_name",
            ),
            verificationRequired: target.authflowBoolean(
              "verification_required",
              false,
            ),
          ),
  );
}

AuthflowAccountLinkingOption _decodeAccountLinkingOption(
  Map<String, dynamic> o,
) {
  final status = o.authflowString("provider_status");
  return AuthflowAccountLinkingOption(
    identification: authflowIdentificationFromValue(
      o.authflowRequiredString("identification"),
    ),
    maskedDisplayName: o.authflowString("masked_display_name"),
    action: authflowAccountLinkingActionFromValue(
      o.authflowRequiredString("action"),
    ),
    botProtection: _decodeOptionalBotProtection(o),
    oauthProviderType: o.authflowString("oauth_provider_type") ??
        o.authflowString("provider_type"),
    oauthProviderAlias:
        o.authflowString("oauth_provider_alias") ?? o.authflowString("alias"),
    providerStatus:
        status == null ? null : authflowOAuthProviderStatusFromValue(status),
  );
}
