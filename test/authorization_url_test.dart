import 'dart:convert' show base64Url, utf8;
import 'dart:math' show Random;
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_authgear/src/code_verifier.dart';
import 'package:flutter_authgear/src/container.dart';
import 'package:flutter_authgear/src/type.dart';

// The authorization URL the SDK opens for each set of options, as the server reads it.

const _authorizationEndpoint = "https://auth.example.com/oauth2/authorize";
const _fullAccessScopes =
    "openid offline_access https://authgear.com/scopes/full-access";

/// [query] decoded the way the server decodes it (Go's url.ParseQuery):
/// + is a space, then percent-decoding.
Map<String, String> _serverDecode(String query) {
  String unescape(String s) => Uri.decodeComponent(s.replaceAll("+", " "));
  final result = <String, String>{};
  for (final pair in query.split("&")) {
    if (pair.isEmpty) {
      continue;
    }
    final i = pair.indexOf("=");
    final key = unescape(i < 0 ? pair : pair.substring(0, i));
    final value = i < 0 ? "" : unescape(pair.substring(i + 1));
    expect(result.containsKey(key), false, reason: "$key is sent twice");
    result[key] = value;
  }
  return result;
}

Map<String, String> _serverQuery(Uri url) => _serverDecode(url.query);

String _codeChallenge(String verifier) => base64Url
    .encode(sha256.convert(utf8.encode(verifier)).bytes)
    .replaceAll("=", "");

AuthenticateOptions _authenticateOptions({
  String redirectURI = "com.example.app://host/path",
  bool isSsoEnabled = false,
  bool? preAuthenticatedURLEnabled,
  String? state,
  List<PromptOption>? prompt,
  String? loginHint,
  List<String>? uiLocales,
  ColorScheme? colorScheme,
  String? oauthProviderAlias,
  String? wechatRedirectURI,
  AuthenticationPage? page,
  String? authenticationFlowGroup,
  String? resource,
  List<String>? scopes,
}) {
  return AuthenticateOptions(
    redirectURI: redirectURI,
    isSsoEnabled: isSsoEnabled,
    preAuthenticatedURLEnabled: preAuthenticatedURLEnabled,
    state: state,
    prompt: prompt,
    loginHint: loginHint,
    uiLocales: uiLocales,
    colorScheme: colorScheme,
    oauthProviderAlias: oauthProviderAlias,
    wechatRedirectURI: wechatRedirectURI,
    page: page,
    authenticationFlowGroup: authenticationFlowGroup,
    resource: resource,
    scopes: scopes,
  );
}

Uri _authenticateURL(
  AuthenticateOptions options,
  CodeVerifier verifier, {
  String? dpopJKT,
  String? defaultResource,
  List<String>? defaultScopes,
  String platform = "ios",
}) {
  return options
      .toRequest(
        "client-id",
        verifier,
        dpopJKT,
        defaultResource: defaultResource,
        defaultScopes: defaultScopes,
      )
      .toURL(_authorizationEndpoint, platform: platform);
}

void main() {
  final rng = Random(0);

  group("authenticate", () {
    test("defaults", () {
      final verifier = CodeVerifier(rng);
      final url = _authenticateURL(_authenticateOptions(), verifier);

      expect(url.scheme, "https");
      expect(url.host, "auth.example.com");
      expect(url.path, "/oauth2/authorize");
      expect(_serverQuery(url), {
        "response_type": "code",
        "client_id": "client-id",
        "redirect_uri": "com.example.app://host/path",
        "scope": _fullAccessScopes,
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "x_suppress_idp_session_cookie": "true",
        "x_sso_enabled": "false",
      });
    });

    test("x_platform on Android", () {
      final url = _authenticateURL(
        _authenticateOptions(),
        CodeVerifier(rng),
        platform: "android",
      );

      expect(_serverQuery(url)["x_platform"], "android");
    });

    test("every option", () {
      final verifier = CodeVerifier(rng);
      final url = _authenticateURL(
        _authenticateOptions(
          isSsoEnabled: true,
          state: "state",
          prompt: [PromptOption.login, PromptOption.selectAccount],
          loginHint: "login-hint",
          uiLocales: ["en", "zh-HK"],
          colorScheme: ColorScheme.dark,
          oauthProviderAlias: "google",
          wechatRedirectURI: "com.example.app://wechat",
          page: AuthenticationPage.signup,
          authenticationFlowGroup: "flow-group",
          resource: "https://api.example.com",
          scopes: ["api:read", "api:write"],
        ),
        verifier,
        dpopJKT: "jkt",
      );

      expect(_serverQuery(url), {
        "response_type": "code",
        "client_id": "client-id",
        "redirect_uri": "com.example.app://host/path",
        "scope": "$_fullAccessScopes api:read api:write",
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "state": "state",
        "prompt": "login select_account",
        "login_hint": "login-hint",
        "ui_locales": "en zh-HK",
        "x_color_scheme": "dark",
        "x_page": "signup",
        // SSO enabled: x_suppress_idp_session_cookie is not sent.
        "x_sso_enabled": "true",
        "x_oauth_provider_alias": "google",
        "x_wechat_redirect_uri": "com.example.app://wechat",
        "x_authentication_flow_group": "flow-group",
        "dpop_jkt": "jkt",
        "resource": "https://api.example.com",
      });
    });

    test("preAuthenticatedURLEnabled", () {
      final verifier = CodeVerifier(rng);
      final url = _authenticateURL(
        _authenticateOptions(preAuthenticatedURLEnabled: true),
        verifier,
      );

      expect(_serverQuery(url), {
        "response_type": "code",
        "client_id": "client-id",
        "redirect_uri": "com.example.app://host/path",
        "scope":
            "$_fullAccessScopes device_sso https://authgear.com/scopes/pre-authenticated-url",
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "x_suppress_idp_session_cookie": "true",
        "x_sso_enabled": "false",
      });
    });

    test("configured defaults and per-call values", () {
      // configure(resource:scopes:) gives the defaults; the call's own values replace them.
      final withDefaults = _serverQuery(
        _authenticateURL(
          _authenticateOptions(),
          CodeVerifier(rng),
          defaultResource: "https://default.example.com",
          defaultScopes: ["default:read"],
        ),
      );
      expect(withDefaults["resource"], "https://default.example.com");
      expect(withDefaults["scope"], "$_fullAccessScopes default:read");

      final overridden = _serverQuery(
        _authenticateURL(
          _authenticateOptions(
            resource: "https://call.example.com",
            scopes: ["call:read", "openid"],
          ),
          CodeVerifier(rng),
          defaultResource: "https://default.example.com",
          defaultScopes: ["default:read"],
        ),
      );
      expect(overridden["resource"], "https://call.example.com");
      // A scope the SDK already requests is not sent twice.
      expect(overridden["scope"], "$_fullAccessScopes call:read");
    });

    test("sends the code challenge but not the verifier", () {
      final verifier = CodeVerifier(rng);
      final url = _authenticateURL(_authenticateOptions(), verifier);

      final query = _serverQuery(url);
      expect(query["code_challenge_method"], "S256");
      expect(query["code_challenge"], _codeChallenge(verifier.value));
      expect(url.toString().contains(verifier.value), false);
    });

    test("values reach the server unchanged", () {
      final verifier = CodeVerifier(rng);
      final url = _authenticateURL(
        _authenticateOptions(
          redirectURI: "https://example.com/callback?from=app&lang=en#top",
          state: "a b&c=d%e#f+g",
          loginHint: "user+tag@example.com",
          wechatRedirectURI: "com.example.app://wechat?q=中文 é",
          authenticationFlowGroup: "グループ+1",
        ),
        verifier,
      );

      expect(_serverQuery(url), {
        "response_type": "code",
        "client_id": "client-id",
        "redirect_uri": "https://example.com/callback?from=app&lang=en#top",
        "scope": _fullAccessScopes,
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "state": "a b&c=d%e#f+g",
        "login_hint": "user+tag@example.com",
        "x_suppress_idp_session_cookie": "true",
        "x_sso_enabled": "false",
        "x_wechat_redirect_uri": "com.example.app://wechat?q=中文 é",
        "x_authentication_flow_group": "グループ+1",
      });
    });
  });

  group("reauthenticate", () {
    test("as Authgear.reauthenticate sends it", () {
      final verifier = CodeVerifier(rng);
      final url = ReauthenticateOptions(
        redirectURI: "com.example.app://host/path",
        isSsoEnabled: false,
        uiLocales: ["ja"],
        colorScheme: ColorScheme.light,
        oauthProviderAlias: "apple",
        wechatRedirectURI: "com.example.app://wechat",
        // The default of Authgear.reauthenticate: the user must authenticate again.
        maxAge: 0,
        authenticationFlowGroup: "flow-group",
      )
          .toRequest("client-id", "id-token", verifier)
          .toURL(_authorizationEndpoint, platform: "ios");

      expect(_serverQuery(url), {
        "response_type": "code",
        "client_id": "client-id",
        "redirect_uri": "com.example.app://host/path",
        // No offline_access: reauthentication must not create a new refresh token.
        "scope": "openid https://authgear.com/scopes/full-access",
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "id_token_hint": "id-token",
        "ui_locales": "ja",
        "x_color_scheme": "light",
        "max_age": "0",
        "x_suppress_idp_session_cookie": "true",
        "x_sso_enabled": "false",
        "x_oauth_provider_alias": "apple",
        "x_wechat_redirect_uri": "com.example.app://wechat",
        "x_authentication_flow_group": "flow-group",
      });
    });

    test("maxAge and SSO", () {
      final query = _serverQuery(
        ReauthenticateOptions(
          redirectURI: "com.example.app://host/path",
          isSsoEnabled: true,
          maxAge: 300,
        )
            .toRequest("client-id", "id-token", CodeVerifier(rng))
            .toURL(_authorizationEndpoint, platform: "ios"),
      );

      expect(query["max_age"], "300");
      expect(query["x_sso_enabled"], "true");
      expect(query.containsKey("x_suppress_idp_session_cookie"), false);
    });

    test("without maxAge, as createReauthenticateRequest sends it", () {
      final query = _serverQuery(
        ReauthenticateOptions(
          redirectURI: "com.example.app://host/path",
          isSsoEnabled: false,
        )
            .toRequest("client-id", "id-token", CodeVerifier(rng))
            .toURL(_authorizationEndpoint, platform: "ios"),
      );

      // 0 forces the user to authenticate again, as in the iOS and Android SDKs.
      expect(query["max_age"], "0");
    });

    test("state", () {
      // AuthgearExperimental.createReauthenticateRequest takes a state.
      final query = _serverQuery(
        ReauthenticateOptions(
          redirectURI: "com.example.app://host/path",
          isSsoEnabled: false,
          state: "a b&c=d%e#f+g",
        )
            .toRequest("client-id", "id-token", CodeVerifier(rng))
            .toURL(_authorizationEndpoint, platform: "ios"),
      );

      expect(query["state"], "a b&c=d%e#f+g");
    });
  });

  group("settings action", () {
    test("change email", () {
      final verifier = CodeVerifier(rng);
      final url = SettingsActionOptions(
        settingAction: SettingsAction.changeEmail,
        redirectURI: "com.example.app://host/path",
        uiLocales: ["en"],
        colorScheme: ColorScheme.dark,
        qLoginID: "a b&c=d%e#f+g@例え.jp",
      )
          .toRequest(
            "client-id",
            "id-token",
            "https://authgear.com/login_hint?type=app_session_token&app_session_token=t+k",
            verifier,
          )
          .toURL(_authorizationEndpoint, platform: "ios");

      final query = _serverQuery(url);
      expect(query, {
        "response_type":
            "urn:authgear:params:oauth:response-type:settings-action",
        "client_id": "client-id",
        "redirect_uri": "com.example.app://host/path",
        "scope": _fullAccessScopes,
        "x_platform": "ios",
        "code_challenge_method": "S256",
        "code_challenge": _codeChallenge(verifier.value),
        "prompt": "none",
        "login_hint":
            "https://authgear.com/login_hint?type=app_session_token&app_session_token=t+k",
        "id_token_hint": "id-token",
        "ui_locales": "en",
        "x_color_scheme": "dark",
        "x_suppress_idp_session_cookie": "true",
        "x_sso_enabled": "false",
        "x_settings_action": "change_email",
        "x_settings_action_query": query["x_settings_action_query"]!,
      });
      // The server parses x_settings_action_query with url.ParseQuery too.
      expect(_serverDecode(query["x_settings_action_query"]!), {
        "q_login_id": "a b&c=d%e#f+g@例え.jp",
      });
    });
  });
}
