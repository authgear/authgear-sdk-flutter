---
name: review-pr
description: Produce a structured code review report for the current branch's PR (purpose, API interface changes, code quality, bugs, behavior changes, security, performance), with a mandatory second verification pass. Use when the user asks "what does this PR do", "review this branch/PR", or asks to confirm/double-check review findings and look for more issues.
argument-hint: "[remote/branch to compare against, defaults to authgear/main]"
---

Produce a code review report for the commits on the current branch that are not yet on the upstream main branch. This skill has three phases: scoping, an initial report, and a mandatory verification pass that re-derives every finding with an objective check (not re-reading the same code and nodding along).

## Phase 1: Scope the PR correctly

Do NOT assume the local `main` branch is up to date — in this workspace it is often behind `authgear/main`. Establish the true upstream base first:

1. Run `git remote -v` and identify the canonical upstream remote: the one pointing at `authgear/authgear-sdk-flutter`, conventionally named `authgear`. `origin` is the user's personal fork, not upstream. Ask the user if this is ambiguous or absent.
2. `git fetch authgear main --quiet`
3. `git merge-base HEAD authgear/main` — this is the true base, regardless of what local `main` points at.
4. `git log --oneline <base>..HEAD` to enumerate exactly the commits in scope. Sanity-check the top commits against what the user expects; if they don't match, stop and re-check the remote/branch choice.
5. `git diff --stat authgear/main..HEAD` — if the stat includes files unrelated to the commit subjects, upstream `main` has advanced independently; that churn is not part of the PR. Cross-check with `git show --stat <commit>` for each commit from step 4 to get the true per-commit file list. Prefer `git diff <base>..HEAD` (three-dot semantics) when reading the PR's own changes.

PRs here are merged with a merge commit, so every commit on the branch lands on `main` as is: a commit that does not build on its own, or whose message misdescribes it, is worth a Code quality finding.

## Phase 2: Write the report

Structure the report under these seven headings. Base every claim on an actual diff read (`git show <commit>`, `git diff <base>..HEAD -- <path>`), not on commit message text alone — commit messages describe intent, not necessarily what the code does.

### Give every finding an ID and a name

Every finding under **Code quality**, **Bugs**, **Behavior changes**, **Security** and **Performance** gets an ID, a severity, and a short name — not just bugs. Bare bullets make findings impossible to accept, reject or refer back to one at a time.

Format: `**<ID> (<severity>) — <short name>**`, then the body.

| Heading | ID prefix | Example |
|---|---|---|
| Code quality issues | `Q` | `**Q3 (low) — Comment contradicts the code**` |
| Bugs | `B` | `**B1 (high) — iOS never replies to signWithDPoPPrivateKey on key-not-found**` |
| Behavior changes | `BC` | `**BC2 (medium) — authenticateAnonymously now sends scope**` |
| Security issues | `S` | `**S1 (high) — Bridge accepts messages from subframes**` |
| Performance issues | `P` | `**P1 (medium) — Token refresh on every wrapped HTTP request**` |

Severity is `high` / `medium` / `low`. Number within each heading, most severe first. The name is a noun phrase naming the defect, not the fix — it is what the user will type back at you ("fix Q3", "BC2 is intended"), so keep it short and distinct.

### Classifying a finding: bug vs. behavior change vs. code quality

These three are decided by **what the change does to the app developer or end user**, not by how the code looks. Getting this wrong is itself a review defect — a deliberate redesign filed as a "bug" reads as an accusation, and a user-visible regression filed as "code quality" gets skipped.

- **Bug** — the code produces a wrong result that nobody chose: a `Future` that never completes, a generic `AuthgearException` where a `CancelException` was meant, Android and iOS disagreeing about the same call, a session cleared on the wrong error. **Anything observable and unintended is a bug, never code quality.**
- **Behavior change** — the diff deliberately changes what an app or user sees or gets: a parameter now sent or no longer sent, a default that moved, a raised minimum platform version, a new runtime prompt. The author may answer "accepted as intended" — a valid outcome — so state the consequence and let them decide. Report it even when clearly intentional; this heading is where the app-facing impact gets surfaced.
- **Code quality** — no observable effect at all. Readability, dead code, duplication, a comment that misdescribes the code, a literal restating an existing constant that still agrees with it. If you cannot describe a symptom, it belongs here.

When a finding could be two of these, file it under the more user-facing one (Bug > Behavior change > Code quality) and say in one clause why.

1. **Major purpose** — 3-6 sentences synthesizing what the set of commits accomplishes and why, grouped by theme (Dart API, Android, iOS, example, tooling) if the commits span multiple concerns.

2. **API interface changes** — enumerate concretely:
   - **Public Dart API**: anything added to, removed from, or changed in the `export ... show` lists of `lib/flutter_authgear.dart`, and the signatures of the exported classes (`Authgear`, `AuthgearExperimental`, option classes in `type.dart` / `ui_implementation.dart`, exceptions in `exception.dart`). A symbol defined in `lib/src/` but not exported is not public.
   - Classify each as additive (new optional named parameter, new class; a new enum value breaks apps that `switch` on it exhaustively — say so) or breaking (removed/renamed symbol, changed type, newly required parameter, changed default, changed exception type thrown for a case). State the semver impact against `version` in `pubspec.yaml`.
   - **Platform requirements**: changes to `environment` in `pubspec.yaml`, `minSdk`/`compileSdk`/JVM target/AGP/Kotlin in `android/build.gradle`, `platforms` in `ios/flutter_authgear/Package.swift`, new required app configuration (manifest entries, associated domains, `FlutterFragmentActivity`). Apps that no longer meet them cannot upgrade. Per `write-changelog`, a raised minimum version can be a `### Changed` entry when the raise is common practice, and is `### Breaking` otherwise; a removed install method is always `### Breaking`.
   - **MethodChannel contract** (internal, but must agree on three sides): new/changed method names, argument keys, argument/return types, and error codes across `lib/src/native.dart`, `onMethodCall` in `android/.../AuthgearPlugin.kt`, and `handle` in `ios/.../SwiftAuthgearPlugin.swift`. Also the per-call wechat channel created in `ui_implementation.dart` (`flutter_authgear:wechat:<id>`).
   - **AuthUI bridge contract**: message names (`bridge.capabilities`, `credentials.get`), statuses, and reply shapes in `WebViewBridge.kt` and `AGWKWebViewBridge.swift`; AuthUI in authgear-server depends on them.
   - **CHANGELOG**: every user-visible change needs an entry under `## Unreleased` in `CHANGELOG.md`, breaking ones under `### Breaking`, one line per bullet, added in the same PR and written per the `write-changelog` skill (platform prefix for one-platform changes, what the app must do, nothing about what did not change). A missing, misfiled or padded entry is a finding under this heading. A CHANGELOG entry that claims something the code doesn't do is a Bug.
   - **Dependencies**: new or bumped entries in `pubspec.yaml`, `android/build.gradle`, `Package.swift`, `Gemfile`/`Gemfile.lock`. A new Android dependency that raises `minCompileSdk` (as `androidx.credentials` 1.5.0 did) is a platform requirement change. Check whether `android/build.gradle`'s "same versions as the Authgear Android SDK" comment still holds.

3. **Code quality issues** — look specifically for:
   - Format/analyze: run `dart format --set-exit-if-changed lib` (root and `example/`) and `flutter analyze --no-fatal-infos`; new infos introduced by the diff are worth a low finding even though CI allows them (full CI parity is mandatory in Phase 3).
   - A native call added to `native.dart` that does not follow the existing shape (`invokeMethod` inside `try`, `on PlatformException catch (e) { throw wrapException(e); }`).
   - Literals restating an existing constant: an error code string already defined in `exception.dart` or produced by a `Result.*` helper in `AuthgearPlugin.kt` / a `FlutterError` initializer in `SwiftAuthgearPlugin.swift`; a storage key built by hand instead of through `_KeyMaker` in `storage.dart`; a bridge status string instead of `BridgeStatus` / `AGWKWebViewBridgeStatus`. Grep the literal (`git grep -n '"CANCEL"'`). File it under Bugs if the copy already disagrees.
   - Dead/unreachable code introduced by the diff (e.g. a `wrapException` mapping for a code no platform returns, an `_exceptionMappings` entry shadowed by an earlier one).
   - Regressions in refactors: a check that existed on one path and silently disappeared on the new one (e.g. the `isMainFrame` check, the rpId check, an `SDK_INT` / `#available` guard).
   - Public API without `///` docs (dartdoc publishes them), or a `@Deprecated` without a replacement named.
   - Comments that restate the code or run longer than the code they introduce; rationale belongs in the commit message.
   - Commit hygiene: each commit should be self-describing and, ideally, build on its own, since PRs are merged without squashing.

   Before filing anything here, ask what an app developer or user would see. If there is a symptom, it is a Bug.

4. **Bugs** — trace actual runtime behavior, don't just eyeball it. Prioritize:
   - **Three-sided contract mismatch**: a method name, argument key, or argument type that differs between `native.dart` and either platform; a Dart `null` passed where Kotlin does `call.argument<String>("x")!!` or Swift force-casts `as! String`; a Kotlin `Map`/Swift `Dictionary` returned where Dart expects `String`. Check every new key on all three sides.
   - **Error mapping**: a new native failure path whose `code` matches no predicate in `exception.dart` (the app gets `AuthgearException` instead of `CancelException` / a `Biometric*Exception`), or a `Platform.isIOS` / `Platform.isAndroid` predicate updated for one platform only.
   - **`result` called zero or two times**: every branch of a native handler must call `result` / `result.success` / `result.error` exactly once. A missing call hangs the Dart `Future`; a second call crashes on Android (`Reply already submitted`). Look at early `return`s, `guard`s, callbacks that can fire twice, and cancellation paths (the bridge code explicitly guarantees one reply per request; keep that).
   - **Android/iOS parity**: the same call behaving differently per platform (different default, different error, a check present on one side only — e.g. the rpId check had to be added separately for iOS in 1595eca and Android in 2665075). Diff the two implementations side by side.
   - **Async pitfalls in Dart**: an un-`await`ed `Future` whose error becomes an unhandled zone error (e.g. `sendWechatAuthRequest(state)` inside the wechat handler in `ui_implementation.dart`); `catch (e)` that swallows instead of rethrowing; a session-clearing path that runs for errors other than `invalid_grant` / `invalid_dpop_proof`; breaking the single-flight `_refreshAccessTokenTask` in `refreshAccessToken` so concurrent callers start two refreshes with the same refresh token; state read before and written after an `await` without considering interleaving; `_setSessionState` not called (or called twice) on a new path.
   - **Swallowed errors**: every `catch` (Dart), `catch`/`runCatching` (Kotlin), `try?`/`catch` (Swift) the diff adds must fail, log and continue, or match one expected error and let others through. A bare `catch {}` or `try?` that turns a Keychain/Keystore failure into "no token" silently logs the user out or keeps a stale session.
   - **Android lifecycle and threading**: `result` or UI work done off the main thread (biometric prompts are posted with `Handler(Looper.getMainLooper())`; follow that); an `Activity`, `View` or `FlutterPluginBinding` captured in a long-lived object or static (leak); state lost on configuration change (`WebKitWebViewActivity` and the example's `MainActivity` declare `configChanges` precisely to avoid this — see 89c1116, b32017a); `onDestroy` not cancelling a pending request; assuming `pluginBinding` / `activity` is non-null (`!!`) after detach.
   - **iOS main thread and retain cycles**: `result(...)` and UIKit calls from a background queue (existing code hops with `DispatchQueue.main.async`); closures stored on `self`-owned objects capturing `self` strongly (the controller uses `[weak self]` for `presentationAnchorProvider`); `WKUserContentController` script message handlers retaining their owner; new API used without `#available` against the iOS 13 minimum.
   - **Platform version guards**: Kotlin APIs above `minSdk = 16` used without `Build.VERSION.SDK_INT` checks; Swift APIs above iOS 13 without `#available`.
   - **Storage namespacing**: new persisted values not scoped by the container `name` the way `_KeyMaker` does, so two `Authgear` instances overwrite each other; values not removed on logout (`onLogout`, `_clearSession`).

   For each bug, state the concrete failure scenario (inputs/state → wrong output), not just "this looks suspicious."

   A finding belongs here only if the result is wrong by the author's own standard. If the diff deliberately changed what the developer or user gets, it is a **Behavior change** — see the classification rule above.

5. **Behavior changes** — what this diff changes about what apps or users see or get, where the change looks deliberate. Include the heading even when the PR is pure refactoring; say explicitly that behavior is unchanged. Look for:
   - **Requests sent to the server**: a parameter now sent, dropped, or defaulted differently (`scope`, `resource`, `prompt`, `x_device_info`) in `client.dart` / `container.dart` — compare with how the other Authgear SDKs behave.
   - **Session state transitions**: a case that now clears or keeps the session, or emits a different `SessionStateChangeReason` / `SessionStateChangeEvent.error`.
   - **UI the user sees**: new system sheets or prompts (passkey sheet, biometric prompt), WebView behavior (rotation, reload, back button), browser vs. WebView choice, ephemeral session defaults.
   - **Platform requirements and app setup**: raised minimums, new manifest/entitlement/associated-domain requirements, a dropped integration path (as CocoaPods support was dropped in #124).
   - **Exceptions**: a case that now throws a different exception type or no longer throws.

   For each, state before → after in app-visible terms and the consequence for apps upgrading. Check that CHANGELOG describes it. Then stop — do not argue the design.

6. **Security issues** — this is an OAuth/OIDC client SDK; check every changed path for:
   - **Token and secret storage**: refresh tokens, ID tokens and device secrets only through `storageSetItem` (EncryptedSharedPreferences / Keychain) or a user-supplied `TokenStorage`; never in plain `SharedPreferences`, `UserDefaults`, files, or Dart globals that outlive the session. Private keys (biometric, anonymous, DPoP) stay in Android Keystore / Keychain and only signatures cross the channel. Keychain accessibility and biometric access-control flags not weakened.
   - **PKCE / state / redirect**: `CodeVerifier` uses `Random.secure()` and S256; `state` is checked where expected; the redirect URI is matched exactly (scheme/host/path) before the result is accepted in `OAuthRedirectActivity.kt` / the `ASWebAuthenticationSession` callback / the WebView navigation handlers; an authorization `code` or `error` is never accepted from an unexpected URL.
   - **WebView / JS bridge**: `authgearBridge` installed only for the endpoint's origin and only the top-level frame (`isMainFrame` on Android, `frameInfo.isMainFrame` + `securityOrigin` on iOS); rpId checked against the page host before calling Credential Manager / `ASAuthorization`; replies dropped when the page has navigated away; no `addJavascriptInterface`; no new JS enabled for arbitrary origins; `isInspectable` defaults unchanged.
   - **Logging and PII**: no token, code, device secret, JWT, user info, or full URL with a `code`/`state` query in `Log.*`, `NSLog`/`print`, Dart `print`/`debugPrint`, or exception messages surfaced to the app.
   - **Biometric flows**: key invalidation on biometric enrollment change preserved (`KeyPermanentlyInvalidatedException` → `BiometricPrivateKeyNotFoundException`); the prompt guards the key use (CryptoObject on Android, `SecAccessControl` on iOS) rather than just showing a dialog.
   - **DPoP / JWT**: proofs signed with the per-namespace key, `jkt` computed from the right key, no algorithm downgrade.
   - **Exported components**: new Android activities/receivers are `android:exported="false"` unless they must receive external intents (only the redirect activity, in the app's manifest).
   - Treat findings here as high-priority even if the report has few other findings, and call out explicitly if a check produced none ("bridge origin and frame checks unchanged") rather than omitting the section.

7. **Performance issues** — check for:
   - Extra native round trips or network calls on hot paths: requests through `wrapHttpClient` (which checks `shouldRefreshAccessToken`), `configure()` at app start (e.g. reading storage or calling `getDeviceInfo` more than once per operation).
   - Blocking work on the Android main thread or iOS main queue (Keystore/Keychain operations, crypto, disk I/O) that could hang the UI.
   - Unbounded growth: listeners or `MethodChannel` handlers not removed (the per-call wechat channel must be cleared in `finally`), broadcast stream subscriptions, pending requests never cancelled.
   - Larger binaries: heavy new native dependencies added for a small feature.

## Phase 3: Verification pass (mandatory, do not skip)

Re-derive every reported bug, security issue, and objective quality issue using an independent check — do not just re-read the code a second time and confirm your own reasoning:

- **CI parity (mandatory, not "if easy to run")**: run the commands `.github/workflows/ci.yaml` runs for every area the diff touches, and quote the real result line of each (`All tests passed!`, `N issues found`, `Formatted N files (0 changed)`, `BUILD SUCCESSFUL`):
  - `lib/`, `test/`, `pubspec.yaml` touched (`deploy-docs` job): `make sdk-flutter-pub-get sdk-flutter-test sdk-flutter-analyze sdk-dart-format`
  - Always when anything the example compiles is touched (`test-ios` / `test-android` jobs): `make example-flutter-pub-get example-flutter-test example-flutter-analyze example-dart-format`
  - `android/` or Android-facing Dart touched: `make example-build-unsigned-android-aab` (needs an Android SDK and JDK 17)
  - `ios/` or iOS-facing Dart touched: `make example-ios-config-only example-build-unsigned-ios-app` (needs macOS, Xcode, and `bundle install` for fastlane)
  - Run `pub get` before `dart format`; the CI comment says format results are unpredictable otherwise. With Flutter 3.50.1, `pub get` may rewrite `analysis_options.yaml` and `example/pubspec.lock`; revert those afterwards unless the PR is about them.
  - If a command cannot run locally (no Xcode, no Android SDK, missing Ruby bundle, needs a device/emulator or signing credentials), say exactly which one and why — never report it as passed. If a command fails because of the diff, report it as a finding (or fix it if asked) and re-run; quote the final output.
- **Three-sided contract claims**: for each method or key in the finding, `git grep -n '"<name>"' -- lib android ios` and quote all three sides. For error codes, quote the native line that produces the code and the `exception.dart` predicate that does (or does not) match it.
- **`result`-exactly-once claims**: list every exit path of the handler (each `return`, `guard ... else`, callback, `catch`) with its line, and mark which call `result`.
- **Parity claims**: quote the corresponding Kotlin and Swift lines side by side.
- **Dart logic / async claims**: reproduce with a throwaway test in `test/` (the existing `container_test.dart` / `client_test.dart` import `package:flutter_authgear/src/...` directly), run `flutter test test/<file>`, quote the output, then delete the test. Don't hand-derive interleavings in prose only.
- **Threading claims**: cite the callback's origin (which API invokes it, on which thread/queue per its docs) and the line that calls `result` or touches UI.
- **Security claims**: cite the exact line that checks (or fails to check) the origin, frame, rpId, redirect URI, or storage location, and say whether the input is attacker-controlled (a web page in the WebView is; the app's own config is not).
- **Platform-version claims**: cite the API's minimum version from its declaration or docs and the guard (or its absence) in the diff, against `minSdk` in `android/build.gradle` / `platforms` in `Package.swift`.
- **CHANGELOG claims**: quote the entry (or `grep -n` showing its absence) next to the code change it should describe.
- **Every `file:line` citation**: re-derive each one against the file on disk *after* the report is drafted, and quote the line's actual text beside the number. `grep -n '<the exact text>' <file>` is the check; if the text is gone, the finding is stale.
- **Behavior-change claims**: show the before and the after — `git show <base>:<path>` for the old code, the working file for the new — don't assert the delta.
- **Classification check**: re-read each finding's heading against the classification rule in Phase 2. Look for an observable wrong result filed under Code quality, and a deliberate change filed under Bugs. Moving findings between headings at this stage is normal.
- **Sibling SDK parity claims**: when a finding says the plugin diverges from `authgear-sdk-android` / `authgear-sdk-ios`, cite the sibling's file and line if the repo is available in the workspace (e.g. `../authgear-sdk-ios`); otherwise say you could not check it.
- Re-check `git diff --stat` scope once more against `git show --stat` per commit, so no claim is about upstream `main`'s unrelated churn.

While verifying, also spend one pass on files the PR touched but you have not fully read (compare the per-commit `--stat` from Phase 1 with what you opened) — new bugs are often in the files that got the least attention, typically the second platform's implementation.

## Output format

Present the final report as:
- The seven Phase 2 headings, each finding carrying its `<ID> (<severity>) — <name>` label and a `file:line` reference. Include the Behavior changes, Security and Performance headings even when empty — state explicitly that none were found.
- Quote the cited line's text next to the first `file:line` of each finding, not the number alone.
- A CI parity block: each command run, its quoted result, and each command not run with the reason.
- For a follow-up verification request specifically, present findings as: original claim → verification method used → outcome (confirmed / refined / retracted), keeping each finding's original ID. Follow with any newly found issues, numbered after the existing ones.
- Close with what blocks merge and what does not, by ID.
- Keep prose tight — this is a report to act on, not an essay.
