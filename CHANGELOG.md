# Changelog

## Unreleased

### Added

- Authflow API support, which runs an Authentication Flow with your own UI. It needs a server that supports `POST /oauth2/par`, and a first-party OAuth client. Including:
  - `Authgear.authflow`
  - `Authflow.login()`, `signup()`, `signupLogin()`, `reauth()`, `promote()`, `accountRecovery()`, `accountRecoveryWithLink()`, `inspectLoginLink()`, `approveLoginLink()`
  - `Authflow.finishLogin()`, `finishSignup()`, `finishSignupLogin()`, `finishReauth()`, `finishPromote()`
  - `Authflow.restore()`
  - `AuthflowState.input()`, `batchInput()`, `refresh()`, `serialize()`
  - `AuthflowLoginLinkState.waitForLoginLinkApproval()`, `AuthflowCancellable.cancel()`
  - `AuthgearRuntimeException`, thrown for a mistake in the app's code

### Fixed

- On Android, the WebView bridge of `WebKitWebViewUIImplementation` no longer drops its reply when the page's URL has a character such as `|` in its path, query or fragment. Before, the page waited for the reply forever.
- On Android, an invalid URL in `bridgeAllowedOrigins` is skipped. Before, it turned off the bridge for every origin.
- On Android, when a navigation cancels a pending passkey request, the bridge replies with the error `cancelled`, as on iOS. Before, it did not reply.
- `AuthgearExperimental.createReauthenticateRequest()` now sends the given `state` to the server, so it is returned in the redirect.
- `AuthgearExperimental.createReauthenticateRequest()` now sends `max_age=0`, as `reauthenticate()` does, so the user must authenticate again instead of being let through by an existing session.

## [6.0.0](https://github.com/authgear/authgear-sdk-flutter/compare/5.2.0...6.0.0) (2026-12-03)

### Breaking

- iOS: The plugin is distributed as a Swift package only. The podspec is removed, so apps that build with CocoaPods can no longer use the plugin. Apps must build with Swift Package Manager, which Flutter enables by default since 3.44.0.
- The minimum Flutter version is raised to 3.50.0 (from 3.0.0). Earlier versions fail to resolve the Swift package of the plugin when it is a git dependency or a path dependency ([flutter/flutter#186881](https://github.com/flutter/flutter/issues/186881)).
- iOS: The Objective-C `AuthgearPlugin` class is removed. Flutter now registers the plugin with `SwiftAuthgearPlugin` directly. This only affects apps that referenced `AuthgearPlugin` in their own iOS code.
- iOS: The minimum iOS version is raised to 13.0 (from 9.0 in the removed podspec), as declared by the Swift package.

### Added

- On iOS 16+, `WebKitWebViewUIImplementation` provides `authgearBridge` to the pages of the endpoint. When the login page loads, AuthUI uses it to ask the app for a passkey that is already on this device, so the passkey sheet appears without a tap. No change is needed in the app beyond the existing `webcredentials:` associated domain. As in a browser, `credentials.get` accepts only an `rpId` that is the page's host or a parent domain of it, compared without case.
- On Android, `WebKitWebViewUIImplementation` lets AuthUI check this device for a passkey when the login page loads, where the device's WebView supports web message listeners. If the device has a passkey for the site, the passkey sheet of Credential Manager appears with no tap; otherwise nothing appears. As in a browser, the request is refused unless its `rpId` is the page's host or a parent domain of it, compared without case. Adds the dependencies `androidx.credentials:credentials` and `androidx.credentials:credentials-play-services-auth` 1.5.0, and `org.jetbrains.kotlinx:kotlinx-serialization-json` 1.6.0.
- `WebKitWebViewUIImplementationOptions.bridgeAllowedOrigins`: URLs whose origins may use the bridge besides the endpoint's, such as a Custom UI's URL. A URL is ignored unless its scheme is `https`, or it is `http` with the host `localhost`. A listed page can show the passkey sheet in the app, so list only origins you control.

### Changed

- Upgraded Flutter tooling to 3.50.1 (from 3.44.5). Consuming apps should be on a compatible Flutter version.
- Android: The plugin sets the Kotlin JVM target with `kotlin.compilerOptions` instead of `kotlinOptions`, so that it builds with Kotlin 2.4, which Flutter 3.50 requires. Consuming apps must use Kotlin Gradle Plugin 2.0 or later.
- On Android, apps must compile with `compileSdk` 35 or higher, because `androidx.credentials:credentials` and `androidx.credentials:credentials-play-services-auth` 1.5.0 require it.
- On Android, the activity of `WebKitWebViewUIImplementation` handles rotation and window resizing itself instead of being recreated, so the page is no longer reloaded and a pending passkey sheet stays usable.

## [5.2.0](https://github.com/authgear/authgear-sdk-flutter/compare/5.1.0...5.2.0) (2026-11-11)

### Added

- `authenticate()` accepts an optional `resource` (RFC 8707 resource indicator). Access tokens of the resulting session, including refreshed ones, have `aud` set to that resource URI.
- `authenticate()` accepts optional `scopes` to request the scopes of the API resource given in `resource`. They are merged with the scopes required by the SDK, so the scopes required by the SDK are always requested.
- `authenticateAnonymously()`, `promoteAnonymousUser()` and `authenticateBiometric()` accept optional `resource` and `scopes`, with the same meaning as in `authenticate()`.
- `makePreAuthenticatedURL()` accepts an optional `resource`.
- `configure()` accepts optional `resource` and `scopes` as defaults. `resource` applies to `authenticate()`, `authenticateAnonymously()`, `promoteAnonymousUser()`, `authenticateBiometric()` and `makePreAuthenticatedURL()`. `scopes` applies to the first four. A value given to a method replaces the default; the scopes required by the SDK are always requested. `enableBiometric()` never sends them.
- `authenticateAnonymously()` sends `scope` only when scopes are given by the call or by `configure()`, the same as the other Authgear SDKs. Otherwise it sends none, as before.

## [5.1.0](https://github.com/authgear/authgear-sdk-flutter/compare/5.0.0...5.1.0) (2026-09-03)

### Fixed

- The SDK now clears the session when a token refresh fails with `invalid_dpop_proof` (previously only `invalid_grant` was handled), so a restored refresh token that no longer matches the DPoP key no longer leaves `sessionState` stuck at `authenticated` with refresh retrying forever.

### Added

- `SessionStateChangeEvent.error` now carries the error that triggered a session clear (e.g. an `OAuthException` with `invalid_grant` or `invalid_dpop_proof`) when `reason == SessionStateChangeReason.invalid`. It is `null` for all other reasons.

### Deprecated

- `SettingsPage.identity` is deprecated. Use `SettingsPage.settings` to list identities, and methods like `changeEmail`/`changePhone` to change them.

## [5.0.0](https://github.com/authgear/authgear-sdk-flutter/compare/4.0.0...5.0.0) (2026-07-28)

### Breaking

- Upgraded Flutter tooling to 3.44.5 (from 3.32.8). Consuming apps should be on a compatible Flutter version.
- Android: raised the Android Gradle Plugin to 9.0.1 (from 8.7.3), Kotlin to 2.3.20 (from 2.1.0), `compileSdk` to 36 (from 35), and the Java/Kotlin build target to 17 (from 11). Consuming apps must build with a JDK 17 toolchain and an AGP/Gradle version compatible with AGP 9.
