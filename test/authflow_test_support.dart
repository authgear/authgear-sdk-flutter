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

String jsonOf(Object? o) => jsonEncode(o);
