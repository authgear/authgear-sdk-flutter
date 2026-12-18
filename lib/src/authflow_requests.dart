import 'dart:convert';

import 'authflow_enums.dart';
import 'authflow_input.dart';
import 'container.dart' show getAuthenticationScopes, ReauthenticateOptions;
import 'type.dart';

// The bodies of the requests of the Authentication Flow API and the PAR endpoint. They are built here, in pure
// functions, so that tests pin the exact bodies the server receives.

const authflowCreatePath = "/api/v1/authentication_flows";
const authflowInputPath = "/api/v1/authentication_flows/states/input";
const authflowRetrievePath = "/api/v1/authentication_flows/states";
const authflowLoginLinkInspectPath = "/api/v1/login_link/inspect";
const authflowLoginLinkApprovePath = "/api/v1/login_link/approve";

/// The form body of `POST /oauth2/par`. It has no `redirect_uri`, `response_mode` or `prompt`, which the server rejects.
Map<String, String> authflowAuthorizationBody({
  required String clientID,
  required List<String> scope,
  required String codeChallenge,
  List<String>? uiLocales,
  String? resource,
  String? dpopJKT,
  String? idTokenHint,
  String? loginHint,
  String? platform,
}) {
  final q = {
    "client_id": clientID,
    "response_type": ResponseType.code.value,
    "scope": scope.join(" "),
    "code_challenge": codeChallenge,
    "code_challenge_method": "S256",
  };
  if (platform != null) {
    q["x_platform"] = platform;
  }
  if (uiLocales != null && uiLocales.isNotEmpty) {
    q["ui_locales"] = uiLocales.join(" ");
  }
  if (resource != null) {
    q["resource"] = resource;
  }
  if (dpopJKT != null) {
    q["dpop_jkt"] = dpopJKT;
  }
  if (idTokenHint != null) {
    q["id_token_hint"] = idTokenHint;
  }
  if (loginHint != null) {
    q["login_hint"] = loginHint;
  }
  return q;
}

List<String> authflowAuthorizationScopes(
  AuthflowType flowType,
  bool preAuthenticatedURLEnabled,
  List<String>? scopes,
) {
  switch (flowType) {
    case AuthflowType.login:
    case AuthflowType.signup:
    case AuthflowType.signupLogin:
      return getAuthenticationScopes(
        preAuthenticatedURLEnabled: preAuthenticatedURLEnabled,
        additionalScopes: scopes,
      );
    case AuthflowType.promote:
      // As promoteAnonymousUser: an anonymous user cannot do SSO.
      return getAuthenticationScopes(
        preAuthenticatedURLEnabled: false,
        additionalScopes: scopes,
      );
    case AuthflowType.reauth:
      return ReauthenticateOptions.getScopes(scopes);
    case AuthflowType.accountRecovery:
    case AuthflowType.unknown:
      throw StateError("${flowType.name} has no authorization request");
  }
}

String authflowCreateBody(
  AuthflowType type,
  String name, {
  ({String requestUri, String clientID})? oauth,
  String? urlQuery,
}) {
  return jsonEncode({
    "type": type.value,
    "name": name,
    // The server rejects a request_uri pushed by a client other than client_id.
    if (oauth != null)
      "oauth": {"request_uri": oauth.requestUri, "client_id": oauth.clientID},
    if (urlQuery != null) "url_query": urlQuery,
  });
}

String authflowAccountRecoveryUrlQuery(
  String clientID,
  List<String>? uiLocales,
) {
  return Uri(
    queryParameters: {
      "client_id": clientID,
      if (uiLocales != null && uiLocales.isNotEmpty)
        "ui_locales": uiLocales.join(" "),
    },
  ).query;
}

String authflowInputBody(
  String? stateToken,
  AuthflowInput? input,
  List<AuthflowInput>? batchInput,
) {
  return jsonEncode({
    if (stateToken != null) "state_token": stateToken,
    if (input != null) "input": input.internalJson,
    if (batchInput != null)
      "batch_input": batchInput.map((i) => i.internalJson).toList(),
  });
}

String authflowStateTokenBody(String stateToken) {
  return jsonEncode({"state_token": stateToken});
}

String authflowLoginLinkCodeBody(String code) {
  return jsonEncode({"code": code});
}
