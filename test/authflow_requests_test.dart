import 'dart:convert';

import 'package:flutter_authgear/src/authflow_enums.dart';
import 'package:flutter_authgear/src/authflow_input.dart';
import 'package:flutter_authgear/src/authflow_requests.dart';
import 'package:flutter_test/flutter_test.dart';

import 'authflow_test_support.dart';

/// The form body as the http package writes it for a map: the key and the value of each entry, query encoded.
String formBody(Map<String, String> body) => Uri(queryParameters: body).query;

void main() {
  group("authflowAuthorizationBody", () {
    test("login with every option null", () {
      expect(
        authflowAuthorizationBody(
          clientID: "clientID",
          scope: authflowAuthorizationScopes(AuthflowType.login, false, null),
          codeChallenge: "challenge",
          platform: "android",
        ),
        {
          "client_id": "clientID",
          "response_type": "code",
          "scope":
              "openid offline_access https://authgear.com/scopes/full-access",
          "code_challenge": "challenge",
          "code_challenge_method": "S256",
          "x_platform": "android",
        },
      );
    });

    test("no platform means no x_platform", () {
      final body = authflowAuthorizationBody(
        clientID: "c",
        scope: ["openid"],
        codeChallenge: "ch",
      );
      expect(body.containsKey("x_platform"), false);
    });

    test("with ui locales, resource and dpop_jkt", () {
      expect(
        authflowAuthorizationBody(
          clientID: "clientID",
          scope: ["openid"],
          codeChallenge: "challenge",
          uiLocales: ["zh-HK", "en"],
          resource: "https://api.example.com/",
          dpopJKT: "jkt",
          platform: "ios",
        ),
        {
          "client_id": "clientID",
          "response_type": "code",
          "scope": "openid",
          "code_challenge": "challenge",
          "code_challenge_method": "S256",
          "x_platform": "ios",
          "ui_locales": "zh-HK en",
          "resource": "https://api.example.com/",
          "dpop_jkt": "jkt",
        },
      );
    });

    test("empty ui locales are not sent", () {
      final body = authflowAuthorizationBody(
        clientID: "c",
        scope: ["openid"],
        codeChallenge: "ch",
        uiLocales: [],
      );
      expect(body.containsKey("ui_locales"), false);
    });

    test("reauth sends id_token_hint and no offline_access", () {
      final body = authflowAuthorizationBody(
        clientID: "clientID",
        scope: authflowAuthorizationScopes(AuthflowType.reauth, true, null),
        codeChallenge: "challenge",
        idTokenHint: "hint",
      );
      expect(body["scope"], "openid https://authgear.com/scopes/full-access");
      expect(body["id_token_hint"], "hint");
      expect(
        authflowAuthorizationScopes(AuthflowType.reauth, false, [
          "https://api.example.com/read",
          "openid",
        ]).join(" "),
        "openid https://authgear.com/scopes/full-access https://api.example.com/read",
      );
    });

    test("promote sends login_hint, which survives the form encoding", () {
      const hint =
          "https://authgear.com/login_hint?type=anonymous&jwt=a.b+c%2Fd=&x=#y é";
      final body = authflowAuthorizationBody(
        clientID: "clientID",
        scope: ["openid"],
        codeChallenge: "challenge",
        loginHint: hint,
      );
      expect(serverParseQuery(formBody(body))["login_hint"], hint);
    });

    test("values with special characters survive the form encoding", () {
      const resource = "https://api.example.com/a+b&c=d%e#f g/é";
      const locale = "zh-HK+&=%#é";
      final body = authflowAuthorizationBody(
        clientID: "client id",
        scope: ["openid"],
        codeChallenge: "challenge",
        uiLocales: [locale],
        resource: resource,
      );
      final decoded = serverParseQuery(formBody(body));
      expect(decoded["resource"], resource);
      expect(decoded["ui_locales"], locale);
      expect(decoded["client_id"], "client id");
    });
  });

  group("authflowAuthorizationScopes", () {
    test("login has the SSO scopes only when enabled", () {
      expect(
        authflowAuthorizationScopes(AuthflowType.login, true, null),
        [
          "openid",
          "offline_access",
          "https://authgear.com/scopes/full-access",
          "device_sso",
          "https://authgear.com/scopes/pre-authenticated-url",
        ],
      );
      expect(
        authflowAuthorizationScopes(AuthflowType.signupLogin, false, ["a"]),
        [
          "openid",
          "offline_access",
          "https://authgear.com/scopes/full-access",
          "a",
        ],
      );
    });

    test("promote never has the SSO scopes", () {
      final scopes =
          authflowAuthorizationScopes(AuthflowType.promote, true, null);
      expect(scopes, isNot(contains("device_sso")));
      expect(scopes,
          isNot(contains("https://authgear.com/scopes/pre-authenticated-url")));
    });

    test("account recovery has none", () {
      expect(
        () => authflowAuthorizationScopes(
            AuthflowType.accountRecovery, false, null),
        throwsStateError,
      );
    });
  });

  group("authflowCreateBody", () {
    test("with an authorization request", () {
      expect(
        authflowCreateBody(
          AuthflowType.login,
          "default",
          oauth: (
            requestUri: "urn:ietf:params:oauth:request_uri:abc",
            clientID: "client id",
          ),
        ),
        '{"type":"login","name":"default","oauth":{"request_uri":"urn:ietf:params:oauth:request_uri:abc","client_id":"client id"}}',
      );
    });

    test("account recovery with a url_query", () {
      final query =
          authflowAccountRecoveryUrlQuery("client id", ["zh-HK", "en"]);
      expect(
        authflowCreateBody(AuthflowType.accountRecovery, "default",
            urlQuery: query),
        jsonEncode({
          "type": "account_recovery",
          "name": "default",
          "url_query": query,
        }),
      );
      expect(serverParseQuery(query), {
        "client_id": "client id",
        "ui_locales": "zh-HK en",
      });
      expect(
        authflowAccountRecoveryUrlQuery("c", null),
        "client_id=c",
      );
    });

    test("every flow type has its name", () {
      expect(
        [
          AuthflowType.signup,
          AuthflowType.promote,
          AuthflowType.login,
          AuthflowType.signupLogin,
          AuthflowType.reauth,
          AuthflowType.accountRecovery,
        ].map((t) => t.value),
        [
          "signup",
          "promote",
          "login",
          "signup_login",
          "reauth",
          "account_recovery"
        ],
      );
    });
  });

  group("input bodies", () {
    test("input", () {
      expect(
        authflowInputBody(
            "token",
            AuthflowInput({"identification": "email", "login_id": "a@b.c"}),
            null),
        '{"state_token":"token","input":{"identification":"email","login_id":"a@b.c"}}',
      );
    });

    test("batch input", () {
      expect(
        authflowInputBody("token", null, [
          AuthflowInput({"a": 1}),
          AuthflowInput({"b": true}),
        ]),
        '{"state_token":"token","batch_input":[{"a":1},{"b":true}]}',
      );
    });

    test("no state token, for a link", () {
      expect(
        authflowInputBody(
            null, AuthflowInput({"account_recovery_code": "code"}), null),
        '{"input":{"account_recovery_code":"code"}}',
      );
    });

    test("the state token and the login link code", () {
      expect(authflowStateTokenBody("token"), '{"state_token":"token"}');
      expect(
        authflowLoginLinkCodeBody("M6CGA4WV6M9XTXNWFYFHRQDWF6VFR7K4"),
        '{"code":"M6CGA4WV6M9XTXNWFYFHRQDWF6VFR7K4"}',
      );
    });
  });

  test("the paths", () {
    expect(authflowCreatePath, "/api/v1/authentication_flows");
    expect(authflowInputPath, "/api/v1/authentication_flows/states/input");
    expect(authflowRetrievePath, "/api/v1/authentication_flows/states");
    expect(authflowLoginLinkInspectPath, "/api/v1/login_link/inspect");
    expect(authflowLoginLinkApprovePath, "/api/v1/login_link/approve");
  });
}
