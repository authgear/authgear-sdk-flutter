import 'exception.dart';

// The helpers read a decoded JSON object the way the Authentication Flow API writes it. An absent key and a null are the same.

Never authflowInvalidResponse(String detail) {
  throw AuthgearException(
    FormatException(
      "unexpected response from the server: $detail. Contact Authgear support.",
    ),
  );
}

/// Makes every map and list in [json] unmodifiable, so a state never changes under the app.
Object? authflowFreeze(Object? json) {
  if (json is Map) {
    return Map<String, dynamic>.unmodifiable({
      for (final e in json.entries) e.key as String: authflowFreeze(e.value),
    });
  }
  if (json is List) {
    return List<dynamic>.unmodifiable(json.map(authflowFreeze));
  }
  return json;
}

extension AuthflowJsonObject on Map<String, dynamic> {
  String? authflowString(String key) {
    final v = this[key];
    return v is String ? v : null;
  }

  String authflowRequiredString(String key) {
    return authflowString(key) ?? authflowInvalidResponse("missing $key");
  }

  bool authflowBoolean(String key, bool defaultValue) {
    final v = this[key];
    return v is bool ? v : defaultValue;
  }

  int? authflowInt(String key) {
    final v = this[key];
    return v is int ? v : null;
  }

  double? authflowDouble(String key) {
    final v = this[key];
    return v is num ? v.toDouble() : null;
  }

  Map<String, dynamic>? authflowObject(String key) {
    final v = this[key];
    return v is Map<String, dynamic> ? v : null;
  }

  List<dynamic> authflowArray(String key) {
    final v = this[key];
    return v is List ? v : const [];
  }

  List<String> authflowStringList(String key) {
    return List.unmodifiable(authflowArray(key).whereType<String>());
  }

  List<T> authflowObjectList<T>(
    String key,
    T Function(Map<String, dynamic>) decode,
  ) {
    return List.unmodifiable(
      authflowArray(key).map((element) {
        if (element is! Map<String, dynamic>) {
          authflowInvalidResponse("$key has an item that is not an object");
        }
        return decode(element);
      }),
    );
  }
}

DateTime authflowDecodeDate(String text) {
  try {
    return DateTime.parse(text).toUtc();
  } on FormatException {
    authflowInvalidResponse("invalid time");
  }
}
