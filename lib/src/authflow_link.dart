/// The `code` query parameter of a link of an email or SMS, or null when the link has none.
///
/// A `+` is a space, then `%XX` is decoded, as Go's `url.ParseQuery` does. The fragment is not read. `Uri` keeps a
/// malformed escape as text, so such a code reaches the server, which rejects it.
String? authflowLinkCode(Uri link) {
  for (final code in link.queryParametersAll["code"] ?? const <String>[]) {
    if (code.isNotEmpty) {
      return code;
    }
  }
  return null;
}
