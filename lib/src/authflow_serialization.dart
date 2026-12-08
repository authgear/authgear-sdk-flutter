import 'dart:convert';

import 'authflow_enums.dart';
import 'authflow_exceptions.dart';

class SerializedAuthflowState {
  final String containerName;
  final AuthflowType createdFlowType;
  final String? codeVerifier;
  final Map<String, dynamic> result;

  SerializedAuthflowState({
    required this.containerName,
    required this.createdFlowType,
    required this.codeVerifier,
    required this.result,
  });
}

/// The string `AuthflowState.serialize` returns. The format is the one of the iOS and Android SDKs.
String serializeAuthflowState(
  Map<String, dynamic> rawResult,
  String containerName,
  AuthflowType createdFlowType,
  String? codeVerifier,
) {
  return jsonEncode({
    "version": 1,
    "container": containerName,
    "created_flow_type": createdFlowType.value,
    if (codeVerifier != null) "code_verifier": codeVerifier,
    "result": rawResult,
  });
}

SerializedAuthflowState parseSerializedAuthflowState(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    throw const AuthflowInvalidSerializedStateException();
  }
  if (json is! Map || json["version"] != 1) {
    throw const AuthflowInvalidSerializedStateException();
  }
  final container = json["container"];
  final created = json["created_flow_type"];
  final verifier = json["code_verifier"];
  final result = json["result"];
  if (container is! String ||
      created is! String ||
      (verifier != null && verifier is! String) ||
      result is! Map) {
    throw const AuthflowInvalidSerializedStateException();
  }
  final type = authflowTypeFromValue(created);
  if (type == AuthflowType.unknown) {
    throw const AuthflowInvalidSerializedStateException();
  }
  if (type != AuthflowType.accountRecovery && verifier == null) {
    throw const AuthflowInvalidSerializedStateException();
  }
  return SerializedAuthflowState(
    containerName: container,
    createdFlowType: type,
    codeVerifier: verifier as String?,
    result: Map<String, dynamic>.from(result),
  );
}
