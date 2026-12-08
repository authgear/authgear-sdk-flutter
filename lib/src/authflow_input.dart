import 'exception.dart';

/// A JSON object passed as the input of a step.
///
/// A value is a `String`, `bool`, `null`, a `num` (not `NaN` or infinite), a `Map` with `String` keys or an `Iterable` of
/// such values, or another [AuthflowInput]. The raw WebAuthn JSON of a state is a `Map<String, dynamic>`, so it can be
/// passed on as it is. The values are checked, and copied, when the input is created.
final class AuthflowInput {
  /// Internal. Not for use by apps.
  final Map<String, Object?> internalJson;

  AuthflowInput(Map<String, Object?> fields)
      : internalJson = Map.unmodifiable(_convertMap(fields));
}

Map<String, Object?> _convertMap(Map<dynamic, dynamic> map) {
  final result = <String, Object?>{};
  for (final entry in map.entries) {
    final key = entry.key;
    if (key is! String) {
      throw _unsupported(key);
    }
    result[key] = _convert(entry.value);
  }
  return result;
}

Object? _convert(Object? value) {
  if (value == null || value is String || value is bool) {
    return value;
  }
  if (value is num) {
    if (value.isNaN || value.isInfinite) {
      throw const AuthgearRuntimeException(
        "AuthflowInput does not accept NaN or an infinite number, which are not JSON.",
      );
    }
    return value;
  }
  if (value is AuthflowInput) {
    return _convertMap(value.internalJson);
  }
  if (value is Map) {
    return _convertMap(value);
  }
  if (value is Iterable) {
    return value.map(_convert).toList();
  }
  throw _unsupported(value);
}

AuthgearRuntimeException _unsupported(Object? value) {
  return AuthgearRuntimeException(
    "AuthflowInput does not accept a value of type ${value.runtimeType}. "
    "Use String, num, bool, null, List, Map or AuthflowInput.",
  );
}
