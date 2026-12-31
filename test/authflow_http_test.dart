import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_authgear/flutter_authgear.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Response;

import 'test_authgear.dart';

const _clientID = "client id+&=%#é";
const _requestURI = "urn:ietf:params:oauth:request_uri:abc";
const _discoveryURL = "$testEndpoint/.well-known/openid-configuration";
const _parURL = "$testEndpoint/oauth2/par";
const _createURL = "$testEndpoint/api/v1/authentication_flows";

const _identifyState = {
  "result": {
    "state_token": "authflowstate_1",
    "type": "login",
    "name": "default",
    "action": {
      "type": "identify",
      "data": {
        "type": "identification_data",
        "options": [
          {"identification": "email"},
        ],
      },
    },
  },
};

/// RFC 7636, S256: base64url(sha256(verifier)) without padding.
String _s256(String verifier) => base64Url
    .encode(sha256.convert(ascii.encode(verifier)).bytes)
    .replaceAll("=", "");

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestAuthgear server({required Response par}) => createTestAuthgear(
        clientID: _clientID,
        responses: {
          "POST /oauth2/par": (_) => par,
          "POST /api/v1/authentication_flows": (_) =>
              jsonResponse(200, _identifyState),
        },
      );

  test("login sends PAR, then creates the flow with its request_uri", () async {
    final t = server(
      par: jsonResponse(201, {"request_uri": _requestURI, "expires_in": 60}),
    );
    final authgear = t.authgear;
    final requests = t.requests;
    await authgear.configure(
      resource: "https://api.example.com/a?b=1&c=2",
      scopes: ["https://api.example.com/scopes/read"],
    );

    final state = await authgear.authflow.login(uiLocales: ["zh-HK", "en"]);

    expect(requests.map((r) => "${r.method} ${r.url}").toList(), [
      "GET $_discoveryURL",
      "POST $_parURL",
      "POST $_createURL",
    ]);
    for (final r in requests) {
      expect(r.headers["DPoP"], testDPoPProof(r.method, r.url.toString()),
          reason: "${r.method} ${r.url}");
      expect(r.headers.containsKey("authorization"), false);
    }

    final par = requests[1];
    expect(par.headers["content-type"], "application/x-www-form-urlencoded");
    // The verifier is kept in the state, for finishLogin to send.
    final verifier = state.internalContext.codeVerifier!;
    // flutter test runs on the host, where the SDK sends no x_platform.
    expect(serverParseQuery(ascii.decode(par.bodyBytes)), {
      "client_id": _clientID,
      "response_type": "code",
      "scope":
          "openid offline_access https://authgear.com/scopes/full-access https://api.example.com/scopes/read",
      "code_challenge": _s256(verifier),
      "code_challenge_method": "S256",
      "ui_locales": "zh-HK en",
      "resource": "https://api.example.com/a?b=1&c=2",
      "dpop_jkt": "jkt-of-uuid1",
    });

    final create = requests[2];
    expect(create.headers["content-type"], "application/json; charset=UTF-8");
    expect(jsonDecode(utf8.decode(create.bodyBytes)), {
      "type": "login",
      "name": "default",
      "oauth": {"request_uri": _requestURI, "client_id": _clientID},
    });

    expect(state.stateToken, "authflowstate_1");
    expect(state.type, AuthflowType.login);
    expect(state.name, "default");
    expect(state.isFinished, false);
    expect(state.action.type, AuthflowActionType.identify);
    final data = state.action.data as AuthflowIdentificationData;
    expect(data.options.map((o) => o.identification).toList(),
        [AuthflowIdentification.email]);
  });

  test("a rate limited PAR fails with its OAuth error and creates no flow",
      () async {
    final t = server(par: jsonResponse(429, {"error": "x_rate_limited"}));
    final authgear = t.authgear;
    final requests = t.requests;
    await authgear.configure();

    await expectLater(
      authgear.authflow.login(),
      throwsA(isA<OAuthException>()
          .having((e) => e.error, "error", "x_rate_limited")),
    );
    expect(requests.map((r) => "${r.method} ${r.url}").toList(), [
      "GET $_discoveryURL",
      "POST $_parURL",
    ]);
  });
}
