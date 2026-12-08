import 'dart:convert';

import 'package:flutter_authgear/src/authflow_decoder.dart';
import 'package:flutter_authgear/src/authflow_delegate.dart';
import 'package:flutter_authgear/src/authflow_enums.dart';
import 'package:flutter_authgear/src/authflow_state.dart';
import 'package:flutter_authgear/src/authflow_state_context.dart';

class FakeNameDelegate implements AuthflowDelegate {
  @override
  final String name;

  FakeNameDelegate([this.name = "default"]);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw AssertionError("unexpected call to ${invocation.memberName}");
  }
}

AuthflowStateContext testContext({
  AuthflowType flowType = AuthflowType.login,
  AuthflowDelegate? delegate,
  String? codeVerifier = "verifier",
}) {
  return AuthflowStateContext(
    delegate ?? FakeNameDelegate(),
    flowType,
    codeVerifier,
  );
}

/// A response body with the given `action` JSON.
String responseJson(String type, String? actionJson,
    {String name = "default"}) {
  final action = actionJson == null ? "" : ',"action":$actionJson';
  return '{"result":{"state_token":"token1","type":"$type","name":"$name"$action}}';
}

AuthflowState decodeTestState(String body, [AuthflowStateContext? context]) {
  return decodeAuthflowState(
    decodeAuthflowResult(body),
    context ?? testContext(),
  );
}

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

String jsonOf(Object? o) => jsonEncode(o);
