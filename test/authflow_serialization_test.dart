import 'package:flutter_authgear/src/authflow_decoder.dart';
import 'package:flutter_authgear/src/authflow_enums.dart';
import 'package:flutter_authgear/src/authflow_exceptions.dart';
import 'package:flutter_authgear/src/authflow_serialization.dart';
import 'package:flutter_authgear/src/authflow_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'authflow_test_support.dart';

const _plain =
    '{"state_token":"t1","type":"login","name":"n","action":{"type":"identify","identification":"email","data":{"type":"identification_data","options":[{"identification":"email"}]}}}';
const _link =
    '{"state_token":"t2","type":"login","name":"n","action":{"type":"authenticate","data":{"type":"verify_oob_otp_data","otp_form":"link","websocket_url":"ws://localhost/ws?channel=a","can_resend_at":"2026-12-08T03:04:05Z","can_check":false,"delivery_status":""}}}';
const _finished =
    '{"state_token":"t3","type":"login","name":"n","action":{"type":"finished","data":{"code":"c1"}}}';

void main() {
  AuthflowState roundTrip(String resultJson, AuthflowType flowType) {
    final result = decodeAuthflowResult('{"result":$resultJson}');
    final text = serializeAuthflowState(
      result,
      "container",
      flowType,
      flowType == AuthflowType.accountRecovery ? null : "verifier",
    );
    final saved = parseSerializedAuthflowState(text);
    expect(saved.containerName, "container");
    expect(saved.createdFlowType, flowType);
    expect(saved.codeVerifier,
        flowType == AuthflowType.accountRecovery ? null : "verifier");
    return decodeAuthflowState(saved.result, testContext(flowType: flowType));
  }

  test("a plain state round trips", () {
    final original = decodeTestState('{"result":$_plain}');
    final restored = roundTrip(_plain, AuthflowType.login);
    expect(restored.runtimeType, AuthflowState);
    expect(restored.stateToken, original.stateToken);
    expect(restored.type, original.type);
    expect(restored.name, original.name);
    expect(restored.action.type, original.action.type);
    expect(restored.action.rawData, original.action.rawData);
  });

  test("a login link state round trips as a login link state", () {
    expect(roundTrip(_link, AuthflowType.login), isA<AuthflowLoginLinkState>());
  });

  test("a finished state round trips as a finished state", () {
    final s = roundTrip(_finished, AuthflowType.login);
    expect(s, isA<AuthflowFinishedState>());
    expect((s as AuthflowFinishedState).internalCode, "c1");
  });

  test("the string of each flow type, with the key order", () {
    final result =
        decodeAuthflowResult('{"result":{"state_token":"t","type":"login"}}');
    for (final type in [
      AuthflowType.signup,
      AuthflowType.promote,
      AuthflowType.login,
      AuthflowType.signupLogin,
      AuthflowType.reauth,
    ]) {
      expect(
        serializeAuthflowState(result, "c", type, "v"),
        '{"version":1,"container":"c","created_flow_type":"${type.value}","code_verifier":"v","result":{"state_token":"t","type":"login"}}',
      );
    }
    expect(
      serializeAuthflowState(result, "c", AuthflowType.accountRecovery, null),
      '{"version":1,"container":"c","created_flow_type":"account_recovery","result":{"state_token":"t","type":"login"}}',
    );
  });

  test("an unreadable string throws AuthflowInvalidSerializedStateException",
      () {
    const bad = [
      "",
      "{}",
      "[]",
      "nope",
      '{"version":2,"container":"c","created_flow_type":"login","code_verifier":"v","result":{}}',
      '{"version":1,"container":"c","created_flow_type":"login","code_verifier":"v"}',
      '{"version":1,"container":"c","created_flow_type":"login","code_verifier":"v","result":1}',
      '{"version":1,"container":"c","created_flow_type":"nope","code_verifier":"v","result":{}}',
      '{"version":1,"container":"c","created_flow_type":"login","result":{}}',
      '{"version":1,"container":1,"created_flow_type":"login","code_verifier":"v","result":{}}',
      '{"version":1,"container":"c","created_flow_type":"login","code_verifier":1,"result":{}}',
    ];
    for (final text in bad) {
      expect(
        () => parseSerializedAuthflowState(text),
        throwsA(isA<AuthflowInvalidSerializedStateException>()),
        reason: text,
      );
    }
  });
}
