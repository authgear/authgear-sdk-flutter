import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_authgear/flutter_authgear.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Request, Response;
import 'package:http/testing.dart';

// A real Authgear for tests of its public methods. Only the HTTP transport and the native side of the method channel,
// which flutter test does not have, are fake.

const testEndpoint = "https://auth.example.com";

/// A handler for one native method: it gets the call and returns what the native side would.
typedef TestNativeHandler = Object? Function(MethodCall call);

class TestAuthgear {
  final Authgear authgear;

  /// Every HTTP request sent, in order.
  final List<Request> requests = [];

  /// Every call to the native side, in order.
  final List<MethodCall> nativeCalls = [];

  /// What the native side keeps in secure storage.
  final Map<String, String> nativeStorage = {};

  /// The response to each request, keyed by `"<METHOD> <path>"`, such as `"POST /oauth2/token"`. A request with no
  /// entry fails the test. Change it between calls to script a sequence.
  final Map<String, Response Function(Request)> responses;

  TestAuthgear._(this.authgear, this.responses);
}

/// Builds a real [Authgear] whose HTTP requests are answered from [responses] (see [TestAuthgear.responses]) and
/// recorded. The fake native side replaces the defaults below with [native], and is removed when the test ends.
/// Call it in a test or in `setUp`.
TestAuthgear createTestAuthgear({
  required String clientID,
  String endpoint = testEndpoint,
  Map<String, Response Function(Request)> responses = const {},
  Map<String, TestNativeHandler> native = const {},
}) {
  late final TestAuthgear t;
  final httpClient = MockClient((request) async {
    t.requests.add(request);
    final key = "${request.method} ${request.url.path}";
    final respond = t.responses[key];
    if (respond == null) {
      throw StateError("unexpected request ${request.method} ${request.url}");
    }
    return respond(request);
  });
  t = TestAuthgear._(
    Authgear(clientID: clientID, endpoint: endpoint, httpClient: httpClient),
    {
      "GET /.well-known/openid-configuration": (_) =>
          jsonResponse(200, testDiscovery(endpoint)),
      ...responses,
    },
  );

  var uuid = 0;
  final handlers = <String, TestNativeHandler>{
    "storageGetItem": (call) => t.nativeStorage[call.arguments["key"]],
    "storageSetItem": (call) {
      t.nativeStorage[call.arguments["key"]] = call.arguments["value"];
      return null;
    },
    "storageDeleteItem": (call) {
      t.nativeStorage.remove(call.arguments["key"]);
      return null;
    },
    "generateUUID": (_) => "uuid${++uuid}",
    "checkDPoPSupported": (_) => true,
    "createDPoPPrivateKey": (_) => null,
    "checkDPoPPrivateKey": (_) => true,
    "computeDPoPJKT": (call) => "jkt-of-${call.arguments["kid"]}",
    "signWithDPoPPrivateKey": (call) {
      final payload = call.arguments["payload"];
      return testDPoPProof(payload["htm"], payload["htu"]);
    },
    ...native,
  };
  const channel = MethodChannel("flutter_authgear");
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    t.nativeCalls.add(call);
    final handler = handlers[call.method];
    if (handler == null) {
      throw MissingPluginException("unexpected native call ${call.method}");
    }
    return handler(call);
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return t;
}

/// The DPoP proof the fake native side signs for a request. It names the request, so a proof sent with the wrong
/// request fails the test.
String testDPoPProof(String method, String url) => "proof $method $url";

Map<String, Object> testDiscovery(String endpoint) => {
      "authorization_endpoint": "$endpoint/oauth2/authorize",
      "token_endpoint": "$endpoint/oauth2/token",
      "userinfo_endpoint": "$endpoint/oauth2/userinfo",
      "revocation_endpoint": "$endpoint/oauth2/revoke",
      "end_session_endpoint": "$endpoint/oauth2/end_session",
    };

Response jsonResponse(int status, Object body) => Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {"content-type": "application/json"},
    );

/// Reads a query or a form body as Go's url.ParseQuery does: a + is a space, then %XX is decoded.
Map<String, String> serverParseQuery(String query) {
  String unescape(String s) => Uri.decodeComponent(s.replaceAll("+", " "));
  final result = <String, String>{};
  for (final pair in query.split("&")) {
    final i = pair.indexOf("=");
    result.putIfAbsent(
      unescape(pair.substring(0, i)),
      () => unescape(pair.substring(i + 1)),
    );
  }
  return result;
}
