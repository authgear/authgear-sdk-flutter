import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart';
import 'package:flutter_authgear/flutter_authgear.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Request, Response;
import 'package:http/testing.dart';

import 'authflow_test_support.dart';

// Drives the public Authflow API on a real Authgear. Only the HTTP client and the native side of the method channel,
// which flutter test does not have, are fake.

const _endpoint = "https://auth.example.com";
const _clientID = "client id+&=%#é";
const _requestURI = "urn:ietf:params:oauth:request_uri:abc";
const _discoveryURL = "$_endpoint/.well-known/openid-configuration";
const _parURL = "$_endpoint/oauth2/par";
const _createURL = "$_endpoint/api/v1/authentication_flows";

const _discovery = {
  "authorization_endpoint": "$_endpoint/oauth2/authorize",
  "token_endpoint": "$_endpoint/oauth2/token",
  "userinfo_endpoint": "$_endpoint/oauth2/userinfo",
  "revocation_endpoint": "$_endpoint/oauth2/revoke",
  "end_session_endpoint": "$_endpoint/oauth2/end_session",
};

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

/// The DPoP proof the fake native side signs for a request. It names the request, so a proof sent with the wrong
/// request fails the test.
String _proof(String method, String url) => "proof $method $url";

/// RFC 7636, S256: base64url(sha256(verifier)) without padding.
String _s256(String verifier) => base64Url
    .encode(sha256.convert(ascii.encode(verifier)).bytes)
    .replaceAll("=", "");

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("flutter_authgear");
  late Map<String, String> nativeStorage;
  late List<Request> requests;
  late Response Function(Request) respond;
  late Authgear authgear;

  setUp(() {
    nativeStorage = {};
    requests = [];
    var uuid = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments;
      switch (call.method) {
        case "storageGetItem":
          return nativeStorage[args["key"]];
        case "storageSetItem":
          nativeStorage[args["key"]] = args["value"];
          return null;
        case "storageDeleteItem":
          nativeStorage.remove(args["key"]);
          return null;
        case "generateUUID":
          uuid += 1;
          return "uuid$uuid";
        case "checkDPoPSupported":
          return true;
        case "createDPoPPrivateKey":
          return null;
        case "checkDPoPPrivateKey":
          return true;
        case "computeDPoPJKT":
          return "jkt-of-${args["kid"]}";
        case "signWithDPoPPrivateKey":
          final payload = args["payload"];
          return _proof(payload["htm"], payload["htu"]);
      }
      throw MissingPluginException("unexpected native call ${call.method}");
    });
    final httpClient = MockClient((request) async {
      requests.add(request);
      return respond(request);
    });
    authgear = Authgear(
      clientID: _clientID,
      endpoint: _endpoint,
      httpClient: httpClient,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Response json(int status, Object body) => Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {"content-type": "application/json"},
      );

  Response Function(Request) server({required Response par}) {
    return (request) {
      switch ("${request.method} ${request.url}") {
        case "GET $_discoveryURL":
          return json(200, _discovery);
        case "POST $_parURL":
          return par;
        case "POST $_createURL":
          return json(200, _identifyState);
      }
      throw StateError("unexpected request ${request.method} ${request.url}");
    };
  }

  test("login sends PAR, then creates the flow with its request_uri", () async {
    respond = server(
      par: json(201, {"request_uri": _requestURI, "expires_in": 60}),
    );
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
      expect(r.headers["DPoP"], _proof(r.method, r.url.toString()),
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
    respond = server(par: json(429, {"error": "x_rate_limited"}));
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
