import 'client.dart' show PushedAuthorizationResponse;
import 'code_verifier.dart';
import 'type.dart' show UserInfo;

/// What `Authflow` and an `AuthflowState` use of the container, so a test can fake it. `Authgear` implements it.
///
/// Internal. Not for use by apps.
abstract class AuthflowDelegate {
  /// The name of the container.
  String get name;
  String get clientID;
  bool get preAuthenticatedURLEnabled;
  String? get idTokenHint;
  String? get internalDefaultResource;
  List<String>? get internalDefaultScopes;
  CodeVerifier internalNewCodeVerifier();

  /// Null when DPoP is off.
  Future<String?> internalComputeDPoPJKT();

  /// Null when this device has no anonymous user.
  Future<String?> internalMakeAnonymousPromotionLoginHint();
  Future<PushedAuthorizationResponse> internalPushedAuthorizationRequest(
    Map<String, String> body,
  );

  /// POSTs [body] to [path] of the Authentication Flow API and returns the response body.
  Future<String> internalAuthflowRequest(String path, String body);

  /// Exchanges the code of a finished flow, and saves the session.
  Future<UserInfo> internalExchangeAuthflowCode({
    required String code,
    required String codeVerifier,
  });

  /// Exchanges the code of a finished reauth flow, and replaces the ID token.
  Future<UserInfo> internalExchangeAuthflowCodeForReauthentication({
    required String code,
    required String codeVerifier,
  });
  Future<void> internalDisableAnonymous();
}
