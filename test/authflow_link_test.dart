import 'package:flutter_authgear/src/authflow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? code(String link) => authflowLinkCode(Uri.parse(link));

  test("a link with a code", () {
    expect(code("https://example.com/reset?code=ABC123"), "ABC123");
    expect(code("https://example.com/reset?x=1&code=ABC123&y=2"), "ABC123");
  });

  test("a + is a space and %2B is a plus", () {
    expect(code("https://example.com/p?code=a+b%2Bc"), "a b+c");
  });

  test("a non-ASCII code", () {
    expect(code("https://example.com/p?code=%E4%BD%A0"), "你");
  });

  test("the first non-empty code is used", () {
    expect(code("https://example.com/p?code=&code=second"), "second");
  });

  test("no code", () {
    expect(code("https://example.com/p"), isNull);
    expect(code("https://example.com/p?x=1"), isNull);
    expect(code("https://example.com/p?code"), isNull);
    expect(code("https://example.com/p?code="), isNull);
  });

  test("the fragment is not read", () {
    expect(code("https://example.com/p#code=abc"), isNull);
  });

  test("a malformed escape is kept as text, and the server rejects the code",
      () {
    expect(code("https://example.com/p?code=a%zzb"), "a%zzb");
  });

  test("a string that is not a URL", () {
    expect(code("a b"), isNull);
  });
}
