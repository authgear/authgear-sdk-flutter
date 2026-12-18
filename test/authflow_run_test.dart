import 'dart:math';

import 'package:flutter_authgear/src/authflow.dart';
import 'package:flutter_authgear/src/authflow_decoder.dart';
import 'package:flutter_authgear/src/authflow_delegate.dart';
import 'package:flutter_authgear/src/authflow_enums.dart';
import 'package:flutter_authgear/src/authflow_exceptions.dart';
import 'package:flutter_authgear/src/authflow_input.dart';
import 'package:flutter_authgear/src/authflow_state.dart';
import 'package:flutter_authgear/src/authflow_state_context.dart';
import 'package:flutter_authgear/src/client.dart';
import 'package:flutter_authgear/src/code_verifier.dart';
import 'package:flutter_authgear/src/exception.dart';
import 'package:flutter_authgear/src/type.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every call, returns scripted values, and fails the test for a call a case does not expect.
class FakeAuthflowDelegate implements AuthflowDelegate {
  final calls = <String>[];
  final parBodies = <Map<String, String>>[];
  final requests = <(String, String)>[];
  final exchanges = <String>[];
  final verifier = CodeVerifier(Random(1));
  String Function(String path, String body)? reply;
  Object? exchangeError;

  @override
  String name = "default";
  @override
  String clientID = "clientID";
  @override
  bool preAuthenticatedURLEnabled = false;
  @override
  String? idTokenHint;
  @override
  String? internalDefaultResource;
  @override
  List<String>? internalDefaultScopes;
  String? loginHint;

  @override
  CodeVerifier internalNewCodeVerifier() {
    calls.add("newCodeVerifier");
    return verifier;
  }

  @override
  Future<String?> internalComputeDPoPJKT() async {
    calls.add("computeDPoPJKT");
    return "jkt";
  }

  @override
  Future<String?> internalMakeAnonymousPromotionLoginHint() async {
    calls.add("makeAnonymousPromotionLoginHint");
    return loginHint;
  }

  @override
  Future<PushedAuthorizationResponse> internalPushedAuthorizationRequest(
    Map<String, String> body,
  ) async {
    calls.add("par");
    parBodies.add(body);
    return PushedAuthorizationResponse.fromJSON({
      "request_uri": "urn:ietf:params:oauth:request_uri:abc",
      "expires_in": 60,
    });
  }

  @override
  Future<String> internalAuthflowRequest(String path, String body) async {
    calls.add("request $path");
    requests.add((path, body));
    final reply = this.reply;
    if (reply == null) {
      throw AssertionError("unexpected request to $path");
    }
    return reply(path, body);
  }

  UserInfo _userInfo() => UserInfo.fromJSON({
        "sub": "u1",
        "https://authgear.com/claims/user/is_anonymous": false,
        "https://authgear.com/claims/user/is_verified": true,
        "https://authgear.com/claims/user/can_reauthenticate": true
      });

  @override
  Future<UserInfo> internalExchangeAuthflowCode({
    required String code,
    required String codeVerifier,
  }) async {
    calls.add("exchange");
    exchanges.add("$code/$codeVerifier");
    final e = exchangeError;
    if (e != null) throw e;
    return _userInfo();
  }

  @override
  Future<UserInfo> internalExchangeAuthflowCodeForReauthentication({
    required String code,
    required String codeVerifier,
  }) async {
    calls.add("exchangeReauth");
    exchanges.add("$code/$codeVerifier");
    return _userInfo();
  }

  @override
  Future<void> internalDisableAnonymous() async {
    calls.add("disableAnonymous");
  }
}

const _identify =
    '{"result":{"state_token":"t1","type":"login","name":"default","action":{"type":"identify","data":{}}}}';
const _finished =
    '{"result":{"state_token":"t2","type":"login","name":"default","action":{"type":"finished","data":{"code":"code1"}}}}';

AuthflowFinishedState finishedState(
  FakeAuthflowDelegate d,
  AuthflowType flowType, {
  String? codeVerifier = "verifier1",
}) {
  return decodeAuthflowState(
    decodeAuthflowResult(_finished),
    AuthflowStateContext(d, flowType, codeVerifier),
  ) as AuthflowFinishedState;
}

void main() {
  late FakeAuthflowDelegate d;
  late Authflow authflow;

  setUp(() {
    d = FakeAuthflowDelegate();
    d.reply = (_, __) => _identify;
    authflow = Authflow(d);
  });

  group("validateAuthflowFinish", () {
    test("a state from another flow type names the right method", () {
      final s = finishedState(d, AuthflowType.signupLogin);
      expect(
        () => validateAuthflowFinish(
            s, AuthflowType.login, "finishLogin()", "default"),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          "finishLogin() was called with a state from signupLogin(). Use finishSignupLogin() for this state.",
        )),
      );
    });

    test("a state from account recovery has no finish method", () {
      final s = decodeAuthflowState(
        decodeAuthflowResult(_finished.replaceAll('"code":"code1"', '')),
        AuthflowStateContext(d, AuthflowType.accountRecovery, null),
      ) as AuthflowFinishedState;
      expect(
        () => validateAuthflowFinish(
            s, AuthflowType.login, "finishLogin()", "default"),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          contains("which has no finish method"),
        )),
      );
    });

    test("a state of another container names both", () {
      d.name = "a";
      final s = finishedState(d, AuthflowType.login);
      expect(
        () =>
            validateAuthflowFinish(s, AuthflowType.login, "finishLogin()", "b"),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          'This state belongs to the Authgear container named "a", but finishLogin() was called on "b". Finish it with the container that created or restored it.',
        )),
      );
    });

    test("a matching state returns its code and verifier", () {
      final s = finishedState(d, AuthflowType.login);
      final r = validateAuthflowFinish(
          s, AuthflowType.login, "finishLogin()", "default");
      expect(r.code, "code1");
      expect(r.codeVerifier, "verifier1");
    });
  });

  group("running a state", () {
    AuthflowState plain() => decodeAuthflowState(
          decodeAuthflowResult(_identify),
          AuthflowStateContext(d, AuthflowType.login, "v"),
        );

    test("input sends the exact path and body, and keeps the context",
        () async {
      final s = plain();
      final next = await s.input(
          AuthflowInput({"identification": "email", "login_id": "a@b.c"}));
      expect(d.requests, [
        (
          "/api/v1/authentication_flows/states/input",
          '{"state_token":"t1","input":{"identification":"email","login_id":"a@b.c"}}',
        ),
      ]);
      expect(next.internalContext, same(s.internalContext));
    });

    test("batchInput and refresh", () async {
      final s = plain();
      await s.batchInput([
        AuthflowInput({"a": 1}),
        AuthflowInput({"b": 2})
      ]);
      await s.refresh();
      expect(d.requests, [
        (
          "/api/v1/authentication_flows/states/input",
          '{"state_token":"t1","batch_input":[{"a":1},{"b":2}]}'
        ),
        ("/api/v1/authentication_flows/states", '{"state_token":"t1"}'),
      ]);
    });

    test(
        "input, batchInput and refresh on a finished state fail without a request",
        () async {
      final s = finishedState(d, AuthflowType.login);
      d.reply = null;
      for (final call in [
        () => s.input(AuthflowInput({"a": 1})),
        () => s.batchInput([]),
        () => s.refresh(),
      ]) {
        await expectLater(
          call(),
          throwsA(isA<AuthgearRuntimeException>().having(
            (e) => e.message,
            "message",
            "The flow has finished. Pass the state to finishLogin().",
          )),
        );
      }
      await expectLater(
        finishedState(d, AuthflowType.signup).refresh(),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          "The flow has finished. Pass the state to finishSignup().",
        )),
      );
      expect(d.requests, isEmpty);
    });

    test("a finished account recovery state accepts no input either", () async {
      final s = decodeAuthflowState(
        decodeAuthflowResult(_finished.replaceAll('"code":"code1"', '')),
        AuthflowStateContext(d, AuthflowType.accountRecovery, null),
      );
      expect(s, isA<AuthflowFinishedState>());
      d.reply = null;
      await expectLater(
        s.input(AuthflowInput({"a": 1})),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          "The flow has finished.",
        )),
      );
      expect(d.requests, isEmpty);
    });

    test("a server error leaves the state usable", () async {
      final s = plain();
      d.reply = (_, __) => throw ServerException(
          name: "Invalid",
          reason: "ValidationFailed",
          message: "m",
          info: null);
      await expectLater(
          s.input(AuthflowInput({})), throwsA(isA<ServerException>()));
      d.reply = (_, __) => _identify;
      await s.input(AuthflowInput({}));
    });

    test("an input response that finishes the flow is a finished state",
        () async {
      d.reply = (_, __) => _finished;
      final next = await plain().input(AuthflowInput({}));
      expect(next, isA<AuthflowFinishedState>());
    });

    test("serialize and restore round trip through the container", () {
      final s = plain();
      final restored = authflow.restore(s.serialize());
      expect(restored.stateToken, "t1");
      expect(restored.internalContext.createdFlowType, AuthflowType.login);
      expect(restored.internalContext.codeVerifier, "v");
    });

    test("restore of a string saved under another container fails", () {
      final text = plain().serialize();
      d.name = "other";
      expect(
        () => authflow.restore(text),
        throwsA(isA<AuthgearRuntimeException>().having(
          (e) => e.message,
          "message",
          'This state was saved by the Authgear container named "default". Restore it with that container, not "other".',
        )),
      );
      expect(() => authflow.restore("nope"),
          throwsA(isA<AuthflowInvalidSerializedStateException>()));
    });
  });

  group("starting a flow", () {
    test("login: verifier, jkt, PAR, create, in this order", () async {
      d.internalDefaultScopes = ["a"];
      d.internalDefaultResource = "https://default.example.com/";
      final s = await authflow.login(uiLocales: ["zh-HK"]);
      expect(d.calls, [
        "newCodeVerifier",
        "computeDPoPJKT",
        "par",
        "request /api/v1/authentication_flows",
      ]);
      expect(
          d.parBodies.single,
          {
            "client_id": "clientID",
            "response_type": "code",
            "scope":
                "openid offline_access https://authgear.com/scopes/full-access a",
            "code_challenge": d.verifier.codeChallenge,
            "code_challenge_method": "S256",
            "x_platform": currentPlatform() ?? "",
            "ui_locales": "zh-HK",
            "resource": "https://default.example.com/",
            "dpop_jkt": "jkt",
          }..removeWhere(
              (k, v) => k == "x_platform" && currentPlatform() == null));
      expect(
        d.requests.single.$2,
        '{"type":"login","name":"default","oauth":{"request_uri":"urn:ietf:params:oauth:request_uri:abc","client_id":"clientID"}}',
      );
      expect(s.internalContext.createdFlowType, AuthflowType.login);
      expect(s.internalContext.codeVerifier, d.verifier.value);
    });

    test("the call replaces the defaults, and the name is sent", () async {
      d.internalDefaultScopes = ["default"];
      d.internalDefaultResource = "https://default.example.com/";
      await authflow.signupLogin(
          name: "my_flow", resource: "https://call/", scopes: ["call"]);
      expect(d.parBodies.single["resource"], "https://call/");
      expect(d.parBodies.single["scope"], endsWith(" call"));
      expect(d.parBodies.single["scope"], isNot(contains("default")));
      expect(d.requests.single.$2,
          contains('"type":"signup_login","name":"my_flow"'));
    });

    test("reauth without an ID token fails without a request", () async {
      d.reply = null;
      await expectLater(
        authflow.reauth(),
        throwsA(isA<AuthgearRuntimeException>().having(
            (e) => e.message,
            "message",
            "reauth() needs an ID token. Call refreshIDToken() first.")),
      );
      expect(d.calls, isEmpty);
    });

    test("reauth with an ID token sends id_token_hint", () async {
      d.idTokenHint = "hint";
      d.preAuthenticatedURLEnabled = true;
      await authflow.reauth();
      expect(d.parBodies.single["id_token_hint"], "hint");
      expect(d.parBodies.single["scope"],
          "openid https://authgear.com/scopes/full-access");
      expect(d.requests.single.$2, startsWith('{"type":"reauth"'));
    });

    test("promote without an anonymous user fails without a request", () async {
      d.reply = null;
      await expectLater(
        authflow.promote(),
        throwsA(isA<AuthgearRuntimeException>().having(
            (e) => e.message,
            "message",
            "promote() needs an anonymous user on this device. Call authenticateAnonymously() first.")),
      );
      expect(d.calls, ["makeAnonymousPromotionLoginHint"]);
    });

    test("promote sends login_hint and no SSO scopes", () async {
      d.loginHint = "https://authgear.com/login_hint?type=anonymous&jwt=x";
      d.preAuthenticatedURLEnabled = true;
      await authflow.promote();
      expect(d.parBodies.single["login_hint"], d.loginHint);
      expect(d.parBodies.single["scope"], isNot(contains("device_sso")));
    });

    test("account recovery sends no PAR, and has a url_query", () async {
      final s =
          await authflow.accountRecovery(name: "recover", uiLocales: ["en"]);
      expect(d.calls, ["request /api/v1/authentication_flows"]);
      expect(
        d.requests.single.$2,
        '{"type":"account_recovery","name":"recover","url_query":"client_id=clientID&ui_locales=en"}',
      );
      expect(s.internalContext.createdFlowType, AuthflowType.accountRecovery);
      expect(s.internalContext.codeVerifier, isNull);
    });

    test("a PAR failure sends no create request", () async {
      final failing = _FailingPar();
      await expectLater(
          Authflow(failing).login(), throwsA(isA<OAuthException>()));
      expect(failing.created, false);
    });
  });

  group("accountRecoveryWithLink", () {
    test("a link without a code throws and sends nothing", () async {
      d.reply = null;
      await expectLater(
        authflow
            .accountRecoveryWithLink(Uri.parse("https://example.com/reset")),
        throwsA(isA<AuthflowInvalidLinkException>()),
      );
      expect(d.requests, isEmpty);
    });

    test("sends the code, with no state token", () async {
      final s = await authflow.accountRecoveryWithLink(
          Uri.parse("https://example.com/reset?code=a+b"));
      expect(d.requests.single, (
        "/api/v1/authentication_flows/states/input",
        '{"input":{"account_recovery_code":"a b"}}',
      ));
      expect(s.internalContext.createdFlowType, AuthflowType.accountRecovery);
    });
  });

  group("finishing", () {
    test("login, signup and signupLogin exchange the code with the verifier",
        () async {
      await authflow.finishLogin(finishedState(d, AuthflowType.login));
      await authflow.finishSignup(finishedState(d, AuthflowType.signup));
      await authflow
          .finishSignupLogin(finishedState(d, AuthflowType.signupLogin));
      expect(d.calls, ["exchange", "exchange", "exchange"]);
      expect(d.exchanges,
          ["code1/verifier1", "code1/verifier1", "code1/verifier1"]);
    });

    test("reauth uses the reauthentication exchange", () async {
      final info =
          await authflow.finishReauth(finishedState(d, AuthflowType.reauth));
      expect(d.calls, ["exchangeReauth"]);
      expect(info.sub, "u1");
    });

    test("promote disables the anonymous key after the exchange", () async {
      await authflow.finishPromote(finishedState(d, AuthflowType.promote));
      expect(d.calls, ["exchange", "disableAnonymous"]);
    });

    test("a failed exchange does not disable the anonymous key", () async {
      d.exchangeError = OAuthException(error: "invalid_grant");
      await expectLater(
        authflow.finishPromote(finishedState(d, AuthflowType.promote)),
        throwsA(isA<OAuthException>()),
      );
      expect(d.calls, ["exchange"]);
    });

    test("the wrong finish method fails before any call", () async {
      await expectLater(
        authflow.finishLogin(finishedState(d, AuthflowType.signup)),
        throwsA(isA<AuthgearRuntimeException>()),
      );
      expect(d.calls, isEmpty);
    });
  });
}

class _FailingPar extends FakeAuthflowDelegate {
  bool created = false;

  @override
  Future<PushedAuthorizationResponse> internalPushedAuthorizationRequest(
    Map<String, String> body,
  ) async {
    throw OAuthException(error: "invalid_client");
  }

  @override
  Future<String> internalAuthflowRequest(String path, String body) async {
    created = true;
    return "";
  }
}
