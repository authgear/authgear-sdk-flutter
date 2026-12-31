import 'dart:convert';

import 'package:flutter_authgear/src/authflow_input.dart';
import 'package:flutter_authgear/src/exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("accepts every JSON value", () {
    final input = AuthflowInput({
      "s": "text",
      "b": true,
      "n": null,
      "i": 1,
      "d": 1.5,
      "list": [1, "a", null, true],
      "map": {"k": "v"},
    });
    expect(
      jsonEncode(input.internalJson),
      '{"s":"text","b":true,"n":null,"i":1,"d":1.5,"list":[1,"a",null,true],"map":{"k":"v"}}',
    );
  });

  test("nests an AuthflowInput, an Iterable and the raw JSON of a state", () {
    final inner = AuthflowInput({"a": 1});
    final input = AuthflowInput({
      "inner": inner,
      "set": {1, 2},
      "raw": Map<String, dynamic>.unmodifiable({
        "challenge": "abc",
        "list": List<dynamic>.unmodifiable([1]),
      }),
    });
    expect(
      jsonEncode(input.internalJson),
      '{"inner":{"a":1},"set":[1,2],"raw":{"challenge":"abc","list":[1]}}',
    );
  });

  test("a later change of the source does not change the input", () {
    final list = [1];
    final map = <String, Object?>{"list": list};
    final input = AuthflowInput(map);
    list.add(2);
    map["x"] = 1;
    expect(jsonEncode(input.internalJson), '{"list":[1]}');
  });

  test("an unsupported value throws and names the type, not the value", () {
    for (final bad in <Object>[DateTime(2026), () {}, Object()]) {
      try {
        AuthflowInput({"k": bad});
        fail("must throw");
      } on AuthgearRuntimeException catch (e) {
        expect(e.message,
            startsWith("AuthflowInput does not accept a value of type "));
        expect(e.message, contains("${bad.runtimeType}"));
      }
    }
    try {
      AuthflowInput({"k": "SECRET", "d": DateTime(2026)});
    } on AuthgearRuntimeException catch (e) {
      expect(e.message, isNot(contains("SECRET")));
    }
  });

  test("a key that is not a String throws, also when nested", () {
    expect(
      () => AuthflowInput({
        "k": {1: "v"}
      }),
      throwsA(isA<AuthgearRuntimeException>()),
    );
  });

  test("NaN and infinity throw", () {
    expect(() => AuthflowInput({"k": double.nan}),
        throwsA(isA<AuthgearRuntimeException>()));
    expect(() => AuthflowInput({"k": double.infinity}),
        throwsA(isA<AuthgearRuntimeException>()));
    expect(
        () => AuthflowInput({
              "k": [double.negativeInfinity]
            }),
        throwsA(isA<AuthgearRuntimeException>()));
  });

  test("the input cannot be modified", () {
    final input = AuthflowInput({"k": 1});
    expect(() => input.internalJson["x"] = 1, throwsUnsupportedError);
  });
}
