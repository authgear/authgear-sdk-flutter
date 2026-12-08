import 'authflow_decoder.dart';
import 'authflow_delegate.dart';
import 'authflow_enums.dart';
import 'authflow_exceptions.dart';
import 'authflow_input.dart';
import 'authflow_link.dart';
import 'authflow_requests.dart';
import 'authflow_serialization.dart';
import 'authflow_state.dart';
import 'authflow_state_context.dart';
import 'client.dart' show currentPlatform;
import 'exception.dart';
import 'type.dart' show UserInfo;

/// Runs an Authentication Flow with your own UI instead of AuthUI, reached as `Authgear.authflow`.
///
/// Start a flow with [login], [signup], [signupLogin], [reauth], [promote] or [accountRecovery]. Each returns an
/// [AuthflowState], which tells what step the flow is on. Pass the user's input to `AuthflowState.input` to get the next
/// state. When the state is an [AuthflowFinishedState], pass it to the finish method of the flow, such as [finishLogin],
/// to sign the user in.
///
/// The flow needs a server that supports the Pushed Authorization Request endpoint (`/oauth2/par`), and an OAuth client
/// that is first-party. Like every other call, it sends its requests through the `Client` given to `Authgear`. The SDK
/// stores no cookie of the flow; a `Client` that keeps cookies is outside its control.
class Authflow {
  final AuthflowDelegate _delegate;

  /// Created by `Authgear`; use `Authgear.authflow`.
  Authflow(AuthflowDelegate delegate) : _delegate = delegate;

  /// Starts a login flow, the counterpart of `Authgear.authenticate`.
  ///
  /// [name] is the name of the flow in `authentication_flow` of `authgear.yaml`. It defaults to `default`.
  /// [uiLocales] are UI locale tags. [resource] is the resource indicator (RFC 8707); it defaults to the `resource` given
  /// to `Authgear.configure`. [scopes] are the scopes of the API Resource given in [resource], merged with the scopes
  /// required by the SDK; they default to the `scopes` given to `Authgear.configure`.
  Future<AuthflowState> login({
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  }) {
    return _start(AuthflowType.login, name, uiLocales, resource, scopes);
  }

  /// Starts a signup flow. See [login] for the parameters.
  Future<AuthflowState> signup({
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  }) {
    return _start(AuthflowType.signup, name, uiLocales, resource, scopes);
  }

  /// Starts a flow that lets the user sign up or log in. The `type` of its states becomes `login` or `signup` as it
  /// runs. See [login] for the parameters.
  Future<AuthflowState> signupLogin({
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  }) {
    return _start(AuthflowType.signupLogin, name, uiLocales, resource, scopes);
  }

  /// Starts a reauthentication flow, the counterpart of `Authgear.reauthenticate`. Call `Authgear.refreshIDToken` first:
  /// the flow needs the ID token of the user, and fails without one. It does not check `Authgear.canReauthenticate`.
  /// See [login] for the parameters.
  Future<AuthflowState> reauth({
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  }) {
    return _start(AuthflowType.reauth, name, uiLocales, resource, scopes);
  }

  /// Starts a flow that promotes the anonymous user of this device, the counterpart of `Authgear.promoteAnonymousUser`.
  /// It fails when this device has no anonymous user. See [login] for the parameters.
  Future<AuthflowState> promote({
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  }) {
    return _start(AuthflowType.promote, name, uiLocales, resource, scopes);
  }

  /// Starts an account recovery flow, for a user who forgot the password. It has no finish method: the flow is
  /// complete when `AuthflowState.isFinished` is true.
  Future<AuthflowState> accountRecovery({
    String? name,
    List<String>? uiLocales,
  }) async {
    final text = await _delegate.internalAuthflowRequest(
      authflowCreatePath,
      authflowCreateBody(
        AuthflowType.accountRecovery,
        name ?? "default",
        urlQuery:
            authflowAccountRecoveryUrlQuery(_delegate.clientID, uiLocales),
      ),
    );
    return decodeAuthflowState(
      decodeAuthflowResult(text),
      AuthflowStateContext(_delegate, AuthflowType.accountRecovery, null),
    );
  }

  /// Continues the account recovery flow that sent a link, and returns the state after the code of the link is verified.
  /// [link] is the URL the email or SMS links to. It fails with [AuthflowInvalidLinkException] when the link has no `code`.
  Future<AuthflowState> accountRecoveryWithLink(Uri link) async {
    final code =
        authflowLinkCode(link) ?? (throw const AuthflowInvalidLinkException());
    final text = await _delegate.internalAuthflowRequest(
      authflowInputPath,
      authflowInputBody(
          null, AuthflowInput({"account_recovery_code": code}), null),
    );
    return decodeAuthflowState(
      decodeAuthflowResult(text),
      AuthflowStateContext(_delegate, AuthflowType.accountRecovery, null),
    );
  }

  /// Signs the user in with the code of a finished login flow. It saves the new session, replacing any current one, and
  /// the session state becomes `authenticated`. Biometric login is disabled.
  ///
  /// It fails with an [AuthgearRuntimeException] when the state was not started, or restored, by [login], or by another
  /// container. The code can be used once.
  Future<UserInfo> finishLogin(AuthflowFinishedState state) {
    return _finish(state, AuthflowType.login, "finishLogin()");
  }

  /// As [finishLogin], for a flow started by [signup].
  Future<UserInfo> finishSignup(AuthflowFinishedState state) {
    return _finish(state, AuthflowType.signup, "finishSignup()");
  }

  /// As [finishLogin], for a flow started by [signupLogin].
  Future<UserInfo> finishSignupLogin(AuthflowFinishedState state) {
    return _finish(state, AuthflowType.signupLogin, "finishSignupLogin()");
  }

  /// As [finishLogin], for a flow started by [promote]. The anonymous user's key is removed from the device.
  Future<UserInfo> finishPromote(AuthflowFinishedState state) {
    return _finish(state, AuthflowType.promote, "finishPromote()");
  }

  /// Finishes a flow started by [reauth]. It replaces the ID token, which then has a new `auth_time`. Nothing else
  /// changes, and `Authgear.onSessionStateChange` does not fire, as `Authgear.reauthenticate` does.
  Future<UserInfo> finishReauth(AuthflowFinishedState state) {
    return _finish(state, AuthflowType.reauth, "finishReauth()");
  }

  /// Checks that a login link can be approved, without approving it. It is what an approval page does first, so an invalid
  /// link fails before anything is approved. It needs no flow on this device. It fails with [AuthflowInvalidLinkException]
  /// when the link has no `code`, and with a `ServerException` when the server rejects it, such as for an invalid or a
  /// rate limited code.
  ///
  /// [link] is the URL the email or SMS links to.
  Future<void> inspectLoginLink(Uri link) {
    return _inspectOrApprove(authflowLoginLinkInspectPath, link);
  }

  /// Approves a login link, which lets the wait for it, on this or another device, go on. It needs no flow on this
  /// device. It fails like [inspectLoginLink].
  Future<void> approveLoginLink(Uri link) {
    return _inspectOrApprove(authflowLoginLinkApprovePath, link);
  }

  /// Resumes a flow saved with `AuthflowState.serialize`, such as after the app was ended. It makes no request.
  ///
  /// It throws [AuthflowInvalidSerializedStateException] when the string cannot be read, for example one saved by an
  /// older SDK: start a new flow. It throws an [AuthgearRuntimeException] when the string was saved by another container.
  AuthflowState restore(String serialized) {
    final saved = parseSerializedAuthflowState(serialized);
    if (saved.containerName != _delegate.name) {
      throw AuthgearRuntimeException(
        "This state was saved by the Authgear container named \"${saved.containerName}\". "
        "Restore it with that container, not \"${_delegate.name}\".",
      );
    }
    return decodeAuthflowState(
      saved.result,
      AuthflowStateContext(
          _delegate, saved.createdFlowType, saved.codeVerifier),
    );
  }

  Future<AuthflowState> _start(
    AuthflowType flowType,
    String? name,
    List<String>? uiLocales,
    String? resource,
    List<String>? scopes,
  ) async {
    String? idTokenHint;
    if (flowType == AuthflowType.reauth) {
      // The app calls refreshIDToken() first, which it needs anyway to read canReauthenticate.
      idTokenHint = _delegate.idTokenHint ??
          (throw const AuthgearRuntimeException(
            "reauth() needs an ID token. Call refreshIDToken() first.",
          ));
    }
    String? loginHint;
    if (flowType == AuthflowType.promote) {
      loginHint = await _delegate.internalMakeAnonymousPromotionLoginHint() ??
          (throw const AuthgearRuntimeException(
            "promote() needs an anonymous user on this device. Call authenticateAnonymously() first.",
          ));
    }
    final verifier = _delegate.internalNewCodeVerifier();
    final body = authflowAuthorizationBody(
      clientID: _delegate.clientID,
      scope: authflowAuthorizationScopes(
        flowType,
        _delegate.preAuthenticatedURLEnabled,
        scopes ?? _delegate.internalDefaultScopes,
      ),
      codeChallenge: verifier.codeChallenge,
      uiLocales: uiLocales,
      resource: resource ?? _delegate.internalDefaultResource,
      dpopJKT: await _delegate.internalComputeDPoPJKT(),
      idTokenHint: idTokenHint,
      loginHint: loginHint,
      platform: currentPlatform(),
    );
    // A failure after this leaves the request_uri unused, and it expires in 60 seconds.
    final par = await _delegate.internalPushedAuthorizationRequest(body);
    final text = await _delegate.internalAuthflowRequest(
      authflowCreatePath,
      authflowCreateBody(flowType, name ?? "default",
          requestUri: par.requestUri),
    );
    return decodeAuthflowState(
      decodeAuthflowResult(text),
      AuthflowStateContext(_delegate, flowType, verifier.value),
    );
  }

  Future<void> _inspectOrApprove(String path, Uri link) async {
    final code =
        authflowLinkCode(link) ?? (throw const AuthflowInvalidLinkException());
    // A success body, `{"result": {}}`, has nothing to read.
    await _delegate.internalAuthflowRequest(
        path, authflowLoginLinkCodeBody(code));
  }

  Future<UserInfo> _finish(
    AuthflowFinishedState state,
    AuthflowType flowType,
    String methodName,
  ) async {
    final request = validateAuthflowFinish(
      state,
      flowType,
      methodName,
      _delegate.name,
    );
    final UserInfo userInfo;
    if (flowType == AuthflowType.reauth) {
      userInfo =
          await _delegate.internalExchangeAuthflowCodeForReauthentication(
        code: request.code,
        codeVerifier: request.codeVerifier,
      );
    } else {
      userInfo = await _delegate.internalExchangeAuthflowCode(
        code: request.code,
        codeVerifier: request.codeVerifier,
      );
    }
    if (flowType == AuthflowType.promote) {
      await _delegate.internalDisableAnonymous();
    }
    return userInfo;
  }
}

class AuthflowFinishRequest {
  final String code;
  final String codeVerifier;

  AuthflowFinishRequest(this.code, this.codeVerifier);
}

/// Checks that a state is finished by the method of the flow it was started by, on the container that holds it. Both
/// mistakes are the app's, and the messages say how to fix them.
AuthflowFinishRequest validateAuthflowFinish(
  AuthflowFinishedState state,
  AuthflowType flowType,
  String methodName,
  String containerName,
) {
  final context = state.internalContext;
  final createdFlowType = context.createdFlowType;
  if (createdFlowType != flowType) {
    final start = _startFunctionName(createdFlowType);
    final finish = _finishFunctionName(createdFlowType);
    if (finish == null) {
      throw AuthgearRuntimeException(
        "$methodName was called with a state from $start, which has no finish method. "
        "The flow is complete when isFinished is true.",
      );
    }
    throw AuthgearRuntimeException(
      "$methodName was called with a state from $start. Use $finish for this state.",
    );
  }
  if (context.containerName != containerName) {
    throw AuthgearRuntimeException(
      "This state belongs to the Authgear container named \"${context.containerName}\", "
      "but $methodName was called on \"$containerName\". "
      "Finish it with the container that created or restored it.",
    );
  }
  final codeVerifier = context.codeVerifier;
  if (codeVerifier == null) {
    throw StateError("The state has no code verifier.");
  }
  return AuthflowFinishRequest(state.internalCode, codeVerifier);
}

String _startFunctionName(AuthflowType type) {
  switch (type) {
    case AuthflowType.login:
      return "login()";
    case AuthflowType.signup:
      return "signup()";
    case AuthflowType.signupLogin:
      return "signupLogin()";
    case AuthflowType.reauth:
      return "reauth()";
    case AuthflowType.promote:
      return "promote()";
    case AuthflowType.accountRecovery:
      return "accountRecovery()";
    case AuthflowType.unknown:
      return "an unknown flow";
  }
}

String? _finishFunctionName(AuthflowType type) {
  switch (type) {
    case AuthflowType.login:
      return "finishLogin()";
    case AuthflowType.signup:
      return "finishSignup()";
    case AuthflowType.signupLogin:
      return "finishSignupLogin()";
    case AuthflowType.reauth:
      return "finishReauth()";
    case AuthflowType.promote:
      return "finishPromote()";
    case AuthflowType.accountRecovery:
    case AuthflowType.unknown:
      return null;
  }
}
