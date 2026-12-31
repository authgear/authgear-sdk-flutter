import 'package:flutter_authgear/src/authflow_data.dart';
import 'package:flutter_authgear/src/authflow_decoder.dart';
import 'package:flutter_authgear/src/authflow_enums.dart';
import 'package:flutter_authgear/src/authflow_state.dart';
import 'package:flutter_authgear/src/exception.dart';
import 'package:flutter_test/flutter_test.dart';

import 'authflow_test_support.dart';

AuthflowState state(String type, String actionJson,
        {AuthflowType flowType = AuthflowType.login}) =>
    decodeTestState(
      responseJson(type, actionJson),
      testContext(flowType: flowType),
    );

String verifyData({
  String otpForm = "link",
  String extra = "",
  String deliveryStatus = "",
  String canResendAt = "2026-12-08T03:04:05Z",
}) =>
    '{"type":"verify_oob_otp_data","channel":"email","otp_form":"$otpForm",'
    '"masked_claim_value":"u***@example.com","code_length":6,'
    '"can_resend_at":"$canResendAt","can_check":false,'
    '"failed_attempt_rate_limit_exceeded":false,"delivery_status":"$deliveryStatus"$extra}';

void main() {
  group("choice of class", () {
    test("a finished flow is an AuthflowFinishedState", () {
      final s = state("login", '{"type":"finished","data":{"code":"c1"}}');
      expect(s, isA<AuthflowFinishedState>());
      expect(s.isFinished, true);
      expect((s as AuthflowFinishedState).internalCode, "c1");
      expect(s.action.data, isA<AuthflowFinishedData>());
    });

    test("a finished account recovery flow is a finished state with no code",
        () {
      final s = state(
        "account_recovery",
        '{"type":"finished","data":{}}',
        flowType: AuthflowType.accountRecovery,
      );
      expect(s, isA<AuthflowFinishedState>());
      expect(s.isFinished, true);
      expect((s as AuthflowFinishedState).internalCode, isNull);
    });

    test("a finished flow without a code fails", () {
      expect(
        () => state("login", '{"type":"finished","data":{}}'),
        throwsA(isA<AuthgearException>()),
      );
    });

    test("a login link is an AuthflowLoginLinkState", () {
      final s = state(
        "login",
        '{"type":"authenticate","authentication":"primary_oob_otp_email","data":${verifyData(extra: ',"websocket_url":"ws://localhost:3000/ws?channel=abc"')}}',
      );
      expect(s, isA<AuthflowLoginLinkState>());
      final data = (s as AuthflowLoginLinkState).data;
      expect(data.websocketUrl, "ws://localhost:3000/ws?channel=abc");
      expect(data.otpForm, AuthflowOtpForm.link);
      expect(data.channel, AuthflowOobChannel.email);
      expect(data.maskedClaimValue, "u***@example.com");
      expect(data.codeLength, 6);
      expect(data.canCheck, false);
    });

    test("an otp_form of code is a plain state", () {
      final s = state(
        "login",
        '{"type":"authenticate","data":${verifyData(otpForm: "code")}}',
      );
      expect(s, isNot(isA<AuthflowLoginLinkState>()));
      expect(s.action.data, isA<AuthflowVerifyOobOtpData>());
    });

    test("an invalid websocket_url fails", () {
      expect(
        () => state(
          "login",
          '{"type":"authenticate","data":${verifyData(extra: ',"websocket_url":"ws://[bad"')}}',
        ),
        throwsA(isA<AuthgearException>()),
      );
    });

    test("an empty data and an unknown data type", () {
      final empty = state(
          "login", '{"type":"identify","identification":"email","data":{}}');
      expect(empty.action.data, isA<AuthflowEmptyData>());
      final unknown = state(
        "login",
        '{"type":"identify","data":{"type":"new_thing_data","x":1}}',
      );
      final data = unknown.action.data as AuthflowUnknownData;
      expect(data.type, "new_thing_data");
      expect(unknown.action.rawData, {"type": "new_thing_data", "x": 1});
    });

    test("a response without action", () {
      final s = decodeTestState(responseJson("login", null));
      expect(s.action.type, AuthflowActionType.unknown);
      expect(s.action.data, isA<AuthflowEmptyData>());
      expect(s.action.rawData, isEmpty);
    });
  });

  group("open values", () {
    test("unknown values decode to unknown and keep the raw string", () {
      final s = state(
        "future_type",
        '{"type":"future_action","identification":"future_id","authentication":"future_auth","data":{}}',
      );
      expect(s.type, AuthflowType.unknown);
      expect(s.rawType, "future_type");
      expect(s.action.type, AuthflowActionType.unknown);
      expect(s.action.rawType, "future_action");
      expect(s.action.identification, AuthflowIdentification.unknown);
      expect(s.action.rawIdentification, "future_id");
      expect(s.action.authentication, AuthflowAuthentication.unknown);
      expect(s.action.rawAuthentication, "future_auth");
    });

    test("known values decode", () {
      final s = state(
        "signup_login",
        '{"type":"authenticate","identification":"email","authentication":"primary_oob_otp_sms","data":{}}',
      );
      expect(s.type, AuthflowType.signupLogin);
      expect(s.action.type, AuthflowActionType.authenticate);
      expect(s.action.identification, AuthflowIdentification.email);
      expect(s.action.authentication, AuthflowAuthentication.primaryOobOtpSms);
      expect(s.action.rawIdentification, "email");
    });

    test("delivery_status", () {
      AuthflowVerifyOobOtpData data(String status) => state(
            "login",
            '{"type":"verify","data":${verifyData(deliveryStatus: status)}}',
          ).action.data as AuthflowVerifyOobOtpData;
      expect(data("").deliveryStatus, isNull);
      expect(data("sent").deliveryStatus, AuthflowDeliveryStatus.sent);
      expect(data("queued").deliveryStatus, AuthflowDeliveryStatus.unknown);
    });

    test("unknown channel and otp_form", () {
      final d = state(
        "login",
        '{"type":"verify","data":{"type":"verify_oob_otp_data","channel":"fax","otp_form":"voice","can_resend_at":"2026-12-08T03:04:05Z"}}',
      ).action.data as AuthflowVerifyOobOtpData;
      expect(d.channel, AuthflowOobChannel.unknown);
      expect(d.otpForm, AuthflowOtpForm.unknown);
    });
  });

  group("dates", () {
    DateTime resendAt(String text) => (state(
          "login",
          '{"type":"verify","data":${verifyData(canResendAt: text)}}',
        ).action.data as AuthflowVerifyOobOtpData)
            .canResendAt;

    test("the zero time Go sends for an unset time", () {
      final d = resendAt("0001-01-01T00:00:00Z");
      expect(d, DateTime.utc(1));
      expect(DateTime.now().isAfter(d), true);
    });

    test("an offset and fractional seconds", () {
      expect(resendAt("2026-12-08T03:04:05+08:00"),
          DateTime.utc(2026, 12, 7, 19, 4, 5));
      expect(
        resendAt("2026-12-08T03:04:05.123456789Z"),
        DateTime.utc(2026, 12, 8, 3, 4, 5, 123, 456),
      );
    });

    test("an invalid time fails", () {
      expect(() => resendAt("tomorrow"), throwsA(isA<AuthgearException>()));
    });
  });

  group("data types", () {
    test("identification_data with legacy keys and a form", () {
      final d = state("login",
              '''{"type":"identify","data":{"type":"identification_data","options":[
        {"identification":"email","bot_protection":{"enabled":true,"provider":{"type":"cloudflare"}}},
        {"identification":"oauth","provider_type":"google","alias":"g","provider_status":"active"},
        {"identification":"passkey","request_options":{"challenge":"abc","allowCredentials":[]}},
        {"identification":"ldap","server_name":"s","display_name":"S","user_id":"u1"},
        {"identification":"email","form":{"name":"f","fields":[]}},
        {"identification":"wechat_future"}
      ]}}''')
          .action
          .data as AuthflowIdentificationData;
      expect(d.options, hasLength(6));
      expect(d.options[0].botProtection!.enabled, true);
      expect(d.options[0].botProtection!.providerType,
          AuthflowBotProtectionProviderType.cloudflare);
      expect(d.options[1].oauthProviderType, "google");
      expect(d.options[1].oauthProviderAlias, "g");
      expect(d.options[1].providerStatus, AuthflowOAuthProviderStatus.active);
      expect(d.options[2].requestOptions,
          {"challenge": "abc", "allowCredentials": []});
      expect(d.options[3].serverName, "s");
      expect(d.options[3].displayName, "S");
      expect(d.options[3].userId, "u1");
      expect(d.options[4].form!.name, "f");
      expect(d.options[5].identification, AuthflowIdentification.unknown);
    });

    test("authentication_data", () {
      final d = state("login",
              '''{"type":"authenticate","data":{"type":"authentication_data","device_token_enabled":true,"options":[
        {"authentication":"primary_oob_otp_email","otp_form":"link","masked_display_name":"u***","channels":["email"]},
        {"authentication":"secondary_oob_otp_sms","channels":null}
      ]}}''')
          .action
          .data as AuthflowAuthenticationData;
      expect(d.deviceTokenEnabled, true);
      expect(d.options[0].otpForm, AuthflowOtpForm.link);
      expect(d.options[0].channels, [AuthflowOobChannel.email]);
      expect(d.options[1].channels, isEmpty);
      expect(d.options[1].otpForm, isNull);
    });

    test("oauth_data keeps the legacy alias", () {
      final d = state("login",
              '{"type":"identify","data":{"type":"oauth_data","alias":"google","oauth_authorization_url":"https://x/y"}}')
          .action
          .data as AuthflowOAuthData;
      expect(d.oauthProviderAlias, "google");
      expect(d.oauthAuthorizationUrl, "https://x/y");
    });

    test("create_authenticator_data", () {
      final d = state("login",
              '''{"type":"create_authenticator","data":{"type":"create_authenticator_data","options":[
        {"authentication":"primary_password","password_policy":{"minimum_length":8,"digit_required":true,"history":{"enabled":true,"size":3,"days":30},"excluded_keywords":["a"]}},
        {"authentication":"secondary_oob_otp_sms","target":{"masked_display_name":"+8**","verification_required":true}}
      ]}}''')
          .action
          .data as AuthflowCreateAuthenticatorData;
      final p = d.options[0].passwordPolicy!;
      expect(p.minimumLength, 8);
      expect(p.digitRequired, true);
      expect(p.uppercaseRequired, false);
      expect(p.history!.size, 3);
      expect(p.excludedKeywords, ["a"]);
      expect(d.options[1].target!.verificationRequired, true);
    });

    test("fill_form_data, with number values", () {
      final d = state("login",
              '''{"type":"fill_form","data":{"type":"fill_form_data","form":{"name":"f","fields":[
        {"key":"age","type":"number","value":1},
        {"key":"score","type":"number","value":1.5},
        {"key":"n","type":"integer","value":2},
        {"key":"b","type":"boolean","value":true},
        {"key":"e","type":"enum","options":[{"value":"a"},{"value":"b"}],"suggestions":["a"]},
        {"key":"s","type":"string","constraints":{"min_length":1,"max_length":5,"allowed_characters":["a-z"],"pattern":"x","minimum":1,"maximum":2.5}},
        {"key":"f","type":"future_type"}
      ]}}}''')
          .action
          .data as AuthflowFillFormData;
      final f = d.form.fields;
      expect(f[0].value, 1.0);
      expect(f[0].value, isA<double>());
      expect(f[1].value, 1.5);
      expect(f[2].value, 2);
      expect(f[2].value, isA<int>());
      expect(f[3].value, true);
      expect(f[4].options, ["a", "b"]);
      expect(f[4].suggestions, ["a"]);
      expect(f[5].constraints!.allowedCharacters, ["a-z"]);
      expect(f[5].constraints!.minimum, 1.0);
      expect(f[5].constraints!.maximum, 2.5);
      expect(f[6].type, AuthflowFormFieldType.unknown);
    });

    test("small data types", () {
      expect(
        (state("login",
                    '{"type":"view_recovery_code","data":{"type":"view_recovery_code_data","recovery_codes":["a","b"]}}')
                .action
                .data as AuthflowViewRecoveryCodeData)
            .recoveryCodes,
        ["a", "b"],
      );
      final channels = state("login",
              '{"type":"verify","data":{"type":"select_oob_otp_channels_data","channels":["sms","whatsapp"],"masked_claim_value":"+8**"}}')
          .action
          .data as AuthflowSelectOobOtpChannelsData;
      expect(channels.channels,
          [AuthflowOobChannel.sms, AuthflowOobChannel.whatsapp]);
      final passkey = state("login",
              '{"type":"prompt_create_passkey","data":{"type":"create_passkey_data","creation_options":{"rp":{"name":"x"}},"allow_do_not_ask_again":true}}')
          .action
          .data as AuthflowCreatePasskeyData;
      expect(passkey.creationOptions, {
        "rp": {"name": "x"}
      });
      expect(passkey.allowDoNotAskAgain, true);
      final totp = state("login",
              '{"type":"create_authenticator","data":{"type":"create_totp_data","secret":"S","otpauth_uri":"otpauth://x"}}')
          .action
          .data as AuthflowCreateTotpData;
      expect(totp.secret, "S");
      expect(totp.otpauthUri, "otpauth://x");
      final pw = state("login",
              '{"type":"change_password","data":{"type":"new_password_data","masked_target":"u***","force_change_reason":"expiry"}}')
          .action
          .data as AuthflowNewPasswordData;
      expect(pw.maskedTarget, "u***");
      expect(pw.forceChangeReason, AuthflowForceChangePasswordReason.expiry);
      expect(pw.passwordPolicy, isNull);
      final linking = state("login",
              '{"type":"identify","data":{"type":"account_linking_identification_data","options":[{"identification":"oauth","action":"login_and_link","masked_display_name":"u***","provider_type":"google"}]}}')
          .action
          .data as AuthflowAccountLinkingIdentificationData;
      expect(
          linking.options[0].action, AuthflowAccountLinkingAction.loginAndLink);
      expect(linking.options[0].oauthProviderType, "google");
    });

    test("account recovery data types", () {
      final id = state("account_recovery",
              '{"type":"identify","data":{"type":"account_recovery_identification_data","options":[{"identification":"email"}]}}',
              flowType: AuthflowType.accountRecovery)
          .action
          .data as AuthflowAccountRecoveryIdentificationData;
      expect(id.options[0].identification, AuthflowIdentification.email);
      final dest = state("account_recovery",
              '{"type":"select_destination","data":{"type":"account_recovery_select_destination_data","options":[{"masked_display_name":"u***","channel":"email","otp_form":"link"}]}}',
              flowType: AuthflowType.accountRecovery)
          .action
          .data as AuthflowAccountRecoverySelectDestinationData;
      expect(dest.options[0].otpForm, AuthflowOtpForm.link);
      final verify = state("account_recovery",
              '{"type":"verify_account_recovery_code","data":{"type":"account_recovery_verify_code_data","masked_display_name":"u***","channel":"email","otp_form":"code","code_length":6,"can_resend_at":"2026-12-08T03:04:05Z","failed_attempt_rate_limit_exceeded":true}}',
              flowType: AuthflowType.accountRecovery)
          .action
          .data as AuthflowAccountRecoveryVerifyCodeData;
      expect(verify.codeLength, 6);
      expect(verify.failedAttemptRateLimitExceeded, true);
    });

    test("delivery_error", () {
      final d = state("login",
              '{"type":"verify","data":${verifyData(extra: ',"delivery_error":{"name":"Invalid","reason":"SMSGatewayError","message":"failed","info":{"a":1}}')}}')
          .action
          .data as AuthflowVerifyOobOtpData;
      expect(d.deliveryError!.reason, "SMSGatewayError");
      expect(d.deliveryError!.info, {"a": 1});
    });
  });

  test("rawData and raw JSON cannot be modified", () {
    final s = state("login",
        '{"type":"identify","data":{"type":"identification_data","options":[{"identification":"passkey","request_options":{"a":[1]}}]}}');
    expect(() => s.action.rawData["x"] = 1, throwsUnsupportedError);
    expect(() => (s.action.rawData["options"] as List).add(1),
        throwsUnsupportedError);
    final o = (s.action.data as AuthflowIdentificationData).options[0];
    expect(() => o.requestOptions!["x"] = 1, throwsUnsupportedError);
    expect(
        () => (o.requestOptions!["a"] as List).add(1), throwsUnsupportedError);
    expect(() => s.internalRawResult["x"] = 1, throwsUnsupportedError);
  });

  test("an app edit of the source map does not reach the state", () {
    final source = <String, dynamic>{
      "state_token": "t",
      "type": "login",
      "name": "n",
      "action": <String, dynamic>{
        "type": "identify",
        "data": <String, dynamic>{}
      },
    };
    final s = decodeAuthflowState(source, testContext());
    (source["action"] as Map)["type"] = "authenticate";
    expect(s.action.type, AuthflowActionType.identify);
    expect(s.internalRawResult["action"]["type"], "identify");
  });

  group("errors", () {
    test("not JSON, no result, no state_token", () {
      expect(() => decodeAuthflowResult("nope"),
          throwsA(isA<AuthgearException>()));
      expect(
          () => decodeAuthflowResult("{}"), throwsA(isA<AuthgearException>()));
      expect(() => decodeAuthflowResult('{"result":1}'),
          throwsA(isA<AuthgearException>()));
      expect(
        () => decodeTestState('{"result":{"type":"login"}}'),
        throwsA(isA<AuthgearException>()),
      );
    });

    test("a known type with a missing required key", () {
      expect(
        () => state("login",
            '{"type":"create_authenticator","data":{"type":"create_totp_data","secret":"S"}}'),
        throwsA(isA<AuthgearException>()),
      );
      expect(
        () => state(
            "login", '{"type":"fill_form","data":{"type":"fill_form_data"}}'),
        throwsA(isA<AuthgearException>()),
      );
    });

    test("the message holds the key and no value", () {
      try {
        state("login",
            '{"type":"create_authenticator","data":{"type":"create_totp_data","secret":"SECRETVALUE"}}');
        fail("must throw");
      } on AuthgearException catch (e) {
        expect("${e.underlyingException}", contains("otpauth_uri"));
        expect("${e.underlyingException}", isNot(contains("SECRETVALUE")));
      }
    });
  });

  test("name and type default", () {
    final s = decodeTestState('{"result":{"state_token":"t"}}');
    expect(s.name, "");
    expect(s.type, AuthflowType.unknown);
    expect(s.rawType, "");
  });

  test("every enum value round trips and unknown never matches", () {
    for (final v in AuthflowActionType.values) {
      if (v == AuthflowActionType.unknown) {
        expect(
            authflowActionTypeFromValue(v.value), AuthflowActionType.unknown);
      } else {
        expect(authflowActionTypeFromValue(v.value), v);
      }
    }
    expect(authflowTypeFromValue(null), AuthflowType.unknown);
    expect(authflowFormFieldTypeFromValue("enum"),
        AuthflowFormFieldType.enumeration);
  });
}
