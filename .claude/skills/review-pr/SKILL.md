---
name: review-pr
description: Produce a structured code review report for the current branch's PR (purpose, API interface changes, code quality, bugs, behavior changes, security, performance), with a mandatory second verification pass. Use when the user asks "what does this PR do", "review this branch/PR", or asks to confirm/double-check review findings and look for more issues.
argument-hint: "[remote/branch to compare against, defaults to authgear/main]"
---

Produce a code review report for the commits on the current branch that are not yet on the upstream `main` branch. This skill has three phases: scoping, an initial report, and a mandatory verification pass that re-derives every finding with an objective check (not re-reading the same code and nodding along).

## Phase 1: Scope the PR correctly

Do NOT assume the local `main` branch is up to date — it is often stale. Establish the true upstream base first:

1. Run `git remote -v` and identify the upstream remote (the one pointing at `authgear/authgear-sdk-flutter`, conventionally named `authgear`; `origin` is usually the user's fork). Ask the user if it is ambiguous or absent. If an argument was given, use it as `<upstream-remote>/<branch>` instead.
2. `git fetch <upstream-remote> main --quiet`
3. `git merge-base HEAD <upstream-remote>/main` — this is the true base, regardless of what local `main` points at.
4. `git log --oneline <base>..HEAD` to enumerate exactly the commits in scope. Sanity-check the list against `git log --oneline -5` — if the top commits are not what the user expects, stop and re-check the remote/branch before going on.
5. `git diff --stat <base>..HEAD`, then `git show --stat <commit>` for each commit from step 4, to get the true per-commit file list. A branch based on an old `main` can show upstream churn in a two-dot diff against `<upstream-remote>/main`; do not let it inflate the scope.

PRs here are merged with a merge commit, so every commit on the branch lands on `main` as is: a commit that does not build on its own, or whose message misdescribes it, is worth a Code quality finding.

## Phase 2: Write the report

Structure the report under the seven headings below. Base every claim on an actual diff read (`git show <commit>`, `git diff <base>..HEAD -- <path>`), not on commit message text alone — commit messages describe intent, not necessarily what the code does.

### Give every finding an ID and a name

Every finding under **Code quality**, **Bugs**, **Behavior changes**, **Security** and **Performance** gets an ID, a severity, and a short name — not just bugs. Bare bullets make findings impossible to accept, reject or refer back to one at a time.

Format: `**<ID> (<severity>) — <short name>**`, then the body.

| Heading | ID prefix | Example |
|---|---|---|
| Code quality issues | `Q` | `**Q3 (low) — Comment contradicts the code**` |
| Bugs | `B` | `**B1 (high) — iOS never replies to a native call on key-not-found**` |
| Behavior changes | `BC` | `**BC2 (medium) — Anonymous login now sends scope**` |
| Security issues | `S` | `**S1 (high) — Bridge accepts messages from subframes**` |
| Performance issues | `P` | `**P1 (medium) — Token refresh on every wrapped HTTP request**` |

Severity is `high` / `medium` / `low`. Number within each heading, most severe first. The name is a noun phrase naming the defect, not the fix — it is what the user will type back ("fix Q3", "BC2 is intended"), so keep it short and distinct.

### Classifying a finding: bug vs. behavior change vs. code quality

Decide by **what the change does to the app developer or end user**, not by how the code looks. Getting this wrong is itself a review defect — a deliberate redesign filed as a "bug" reads as an accusation, and a user-visible regression filed as "code quality" gets skipped.

- **Bug** — the code produces a wrong result that nobody chose: a `Future` that never completes, a generic `AuthgearException` where a `CancelException` was meant, Android and iOS disagreeing about the same call, a session cleared on the wrong error. **Anything observable and unintended is a bug, never code quality.**
- **Behavior change** — the diff deliberately changes what an app or user sees or gets: a parameter now sent or no longer sent, a default that moved, a raised minimum platform version, a new runtime prompt. The author may answer "accepted as intended" — a valid outcome — so state the consequence and let them decide. Report it even when clearly intentional; this heading is where the app-facing impact gets surfaced.
- **Code quality** — no observable effect at all. Readability, dead code, duplication, a comment that misdescribes the code, a literal restating an existing constant that still agrees with it. If you cannot describe a symptom, it belongs here.

When a finding could be two of these, file it under the more user-facing one (Bug > Behavior change > Code quality) and say in one clause why.

1. **Major purpose** — 3-6 sentences on what the commits accomplish and why, grouped by theme (Dart API, Android, iOS, example, tooling) if they span several concerns.

2. **API interface changes** — enumerate concretely, and mark each additive (safe) or breaking:
   - **Public Dart API**: anything added to, removed from, or changed in what `lib/flutter_authgear.dart` exports, and the signatures of the exported classes, option types and exceptions. A symbol that is not exported is not public.
   - Classify each as additive (new optional named parameter, new class, new enum entry unless the SDK now returns it where it returned another known one) or breaking (removed/renamed symbol, changed type, newly required parameter, changed default, changed exception type thrown for a case). State the semver impact against `version` in `pubspec.yaml`.
   - **Platform requirements**: changes to `environment` in `pubspec.yaml`, the Android `minSdk`/`compileSdk`/JVM target/AGP/Kotlin, the iOS platforms in `Package.swift`, and new required app configuration (manifest entries, associated domains, activity type). Apps that no longer meet them cannot upgrade. Per `write-changelog`, a raised minimum version can be a `### Changed` entry when the raise is common practice, and is `### Breaking` otherwise; a removed install method is always `### Breaking`.
   - **Method channel contract** (internal, but must agree on three sides): new or changed method names, argument keys, argument and return types, and error codes between the Dart side and both native handlers, including any per-call channels the Dart side creates.
   - **AuthUI bridge contract**: message names, statuses and reply shapes the WebView bridge exchanges with AuthUI, on both platforms; AuthUI in authgear-server depends on them. These must match the server's spec (`docs/specs/` in authgear-server); a name that differs from the spec is a Bug.
   - **CHANGELOG**: every user-visible change needs an entry under `## Unreleased` in `CHANGELOG.md`, breaking ones under `### Breaking`, one line per bullet, added in the same PR and written per the `write-changelog` skill (platform prefix for one-platform changes, what the app must do, nothing about what did not change). A missing, misfiled or padded entry is a finding under this heading. A CHANGELOG entry that claims something the code doesn't do is a Bug.
   - **Dependencies**: new or bumped entries in `pubspec.yaml`, the Android Gradle build, `Package.swift`, `Gemfile`/`Gemfile.lock`. A new Android dependency that raises `minCompileSdk` is a platform requirement change. Android dependency versions should still match the Authgear Android SDK's.
   - **Sibling SDKs**: if the diff changes a cross-SDK feature (authentication parameters, DPoP, the WebView bridge), say whether authgear-sdk-android, authgear-sdk-ios and authgear-sdk-js need the same change. Report it as a follow-up, not a defect.
   - Spec names: a public method or type name, signature, default, error or behaviour that differs from the spec (`docs/specs/` in authgear-server), or a name that differs from the sibling SDKs' for the same thing, without a deviation the user approved and the PR states, is a Bug.

3. **Code quality issues** — look specifically for:
   - Format/analyze: run `dart format --set-exit-if-changed lib` (root and `example/`) and `flutter analyze --no-fatal-infos`; new infos introduced by the diff are worth a low finding even though CI allows them (full CI parity is mandatory in Phase 3).
   - A native call added on the Dart side that does not follow the existing shape (`invokeMethod` inside `try`, a `PlatformException` turned into an SDK exception by the shared mapping).
   - Literals restating an existing constant: an error code string already defined on the Dart side or produced by a native error helper; a storage key built by hand instead of through the existing key builder; a bridge status string instead of the status type. Grep the literal (`git grep -n '"<value>"' -- lib android ios`). File it under Bugs if the copy already disagrees.
   - Integration code changed without a test (AGENTS.md, "Unit tests for integration code"): a new or changed authorization URL parameter, request body, redirect parsing, bridge message, or method channel argument or error code with no test in the diff that asserts the exact wire format. A request sent over HTTP needs a test that drives the public call on a real `Authgear` built with the shared helper (`createTestAuthgear` in `test/test_authgear.dart`); a test of the pure builder function alone does not show what is sent, and a test that copies the fake HTTP client or method channel handler instead of extending the helper is a finding. Check that the test asserts the whole query, body or argument map, not only the new key, and that it would fail without the change (revert the source hunk, run `flutter test test/<file>_test.dart`, restore).
   - Example app code that throws an `AuthgearException` subclass (`CancelException`, `AuthgearRuntimeException`) to signal its own failure or cancel. The example uses its own exception type, and its error display recognises it (AGENTS.md).
   - Dead or unreachable code introduced by the diff (e.g. an error mapping for a code no platform returns, or one shadowed by an earlier mapping).
   - Regressions in refactors: a check that existed on one path and silently disappeared on the new one (e.g. a main-frame check, an rpId check, an `SDK_INT` / `#available` guard).
   - Public API without `///` docs (dartdoc publishes them), or a `@Deprecated` without a replacement named.
   - Comments that restate the code or run longer than the code they introduce; rationale belongs in the commit message.
   - Example app not updated for a new public option, or still using a removed one.
   - Commit hygiene: each commit should be self-describing and, ideally, build on its own, since PRs are merged without squashing.

   Before filing anything here, ask what an app developer or user would see. If there is a symptom, it is a Bug.

4. **Bugs** — trace actual runtime behavior, don't just eyeball it. Prioritize:
   - **Three-sided contract mismatch**: a method name, argument key, or argument type that differs between the Dart side and either platform; a Dart `null` passed where Kotlin uses `!!` or Swift force-casts; a map returned where Dart expects a string. Check every new key on all three sides.
   - **Error mapping**: a new native failure path whose code matches nothing in the Dart error mapping (the app gets `AuthgearException` instead of `CancelException` or a specific biometric exception), or a platform-specific predicate updated for one platform only.
   - **`result` called zero or two times**: every branch of a native handler must call `result` exactly once. A missing call hangs the Dart `Future`; a second call crashes on Android (`Reply already submitted`). Look at early `return`s, `guard`s, callbacks that can fire twice, and cancellation paths (the bridge code guarantees one reply per request; keep that).
   - **Android/iOS parity**: the same call behaving differently per platform (different default, different error, a check present on one side only). Diff the two implementations side by side.
   - **Async pitfalls in Dart**: an un-`await`ed `Future` whose error becomes an unhandled zone error; `catch (e)` that swallows instead of rethrowing; a session-clearing path that runs for errors other than `invalid_grant` / `invalid_dpop_proof`; breaking the single-flight token refresh so concurrent callers start two refreshes with the same refresh token; state read before and written after an `await` without considering interleaving; the session state not updated (or updated twice) on a new path.
   - **Swallowed errors**: every `catch` (Dart), `catch`/`runCatching` (Kotlin), `try?`/`catch` (Swift) the diff adds must fail, log and continue, or match one expected error and let others through. A bare `catch {}` or `try?` that turns a Keychain/Keystore failure into "no token" silently logs the user out or keeps a stale session.
   - **Android lifecycle and threading**: `result` or UI work done off the main thread (post to the main looper as the existing code does); an `Activity`, `View` or plugin binding captured in a long-lived object or static (leak); state lost on configuration change (the plugin's activities declare `configChanges` to avoid this); a destroyed activity not cancelling a pending request; assuming the plugin binding or activity is non-null after detach.
   - **iOS main thread and retain cycles**: `result(...)` and UIKit calls from a background queue (the existing code hops to `DispatchQueue.main`); closures stored on `self`-owned objects capturing `self` strongly; `WKUserContentController` script message handlers retaining their owner.
   - **Platform version guards**: Kotlin APIs above `minSdk` used without `Build.VERSION.SDK_INT` checks; Swift APIs above the iOS minimum without `#available`.
   - **Storage namespacing**: new persisted values not scoped by the container `name` the way existing keys are, so two `Authgear` instances overwrite each other; values not removed on logout.

   For each bug, state the concrete failure scenario (inputs/state → wrong output), not just "this looks suspicious."

   A finding belongs here only if the result is wrong by the author's own standard. If the diff deliberately changed what the developer or user gets, it is a **Behavior change** — see the classification rule above.

5. **Behavior changes** — what this diff changes about what apps or users see or get, where the change looks deliberate. Include the heading even when the PR is pure refactoring; say explicitly that behavior is unchanged. Look for:
   - **Requests sent to the server**: a parameter now sent, dropped, or defaulted differently (`scope`, `resource`, `prompt`, `x_device_info`) — compare with how the other Authgear SDKs behave.
   - **Session state transitions**: a case that now clears or keeps the session, or emits a different `SessionStateChangeReason` or error.
   - **UI the user sees**: new system sheets or prompts (passkey sheet, biometric prompt), WebView behavior (rotation, reload, back button), browser vs. WebView choice, ephemeral session defaults.
   - **Platform requirements and app setup**: raised minimums, new manifest/entitlement/associated-domain requirements, a dropped integration path (such as an install method).
   - **Exceptions**: a case that now throws a different exception type or no longer throws.

   For each, state before → after in app-visible terms and the consequence for apps upgrading. Check that CHANGELOG describes it. Then stop — do not argue the design.

6. **Security issues** — this is an OAuth/OIDC client SDK; check every changed path for:
   - **Token and secret storage**: refresh tokens, ID tokens and device secrets only through the plugin's secure storage (EncryptedSharedPreferences / Keychain) or a user-supplied `TokenStorage`; never in plain `SharedPreferences`, `UserDefaults`, files, or Dart globals that outlive the session. Private keys (biometric, anonymous, DPoP) stay in Android Keystore / Keychain and only signatures cross the channel. Keychain accessibility and biometric access-control flags not weakened.
   - **PKCE / state / redirect**: the code verifier uses a secure random source and S256; `state` is checked where expected; the redirect URI is matched exactly (scheme/host/path) before the result is accepted, on every UI path (browser, `ASWebAuthenticationSession`, WebView); an authorization `code` or `error` is never accepted from an unexpected URL.
   - **WebView / JS bridge**: the bridge is installed only for the endpoint's origin and only the top-level frame on both platforms; rpId is checked against the page host before calling Credential Manager / `ASAuthorization`; replies are dropped when the page has navigated away; no `addJavascriptInterface`; no new JS enabled for arbitrary origins; inspectability defaults unchanged.
   - **Logging and PII**: no token, code, device secret, JWT, user info, or full URL with a `code`/`state` query in `Log.*`, `NSLog`/`print`, Dart `print`/`debugPrint`, or exception messages surfaced to the app.
   - **Biometric flows**: key invalidation on biometric enrollment change preserved (surfacing as the SDK's private-key-not-found exception); the prompt guards the key use (CryptoObject on Android, `SecAccessControl` on iOS) rather than just showing a dialog.
   - **DPoP / JWT**: proofs signed with the per-namespace key, `jkt` computed from the right key, no algorithm downgrade.
   - **Exported components**: new Android activities/receivers are `android:exported="false"` unless they must receive external intents (only the redirect activity, in the app's manifest).
   - Treat findings here as high-priority even if the report has few other findings, and call out explicitly if a check produced none ("bridge origin and frame checks unchanged") rather than omitting the section.

7. **Performance issues** — check for:
   - Extra native round trips or network calls on hot paths: requests through the wrapped HTTP client (which checks whether to refresh the access token), `configure()` at app start (e.g. reading storage or fetching device info more than once per operation).
   - Blocking work on the Android main thread or iOS main queue (Keystore/Keychain operations, crypto, disk I/O) that could hang the UI.
   - Unbounded growth: listeners or method channel handlers not removed (a per-call channel must be cleared in `finally`), broadcast stream subscriptions, pending requests never cancelled.
   - Larger binaries: heavy new native dependencies added for a small feature.

## Phase 3: Verification pass (mandatory, do not skip)

Re-derive every reported bug, security issue, and objective quality issue using an independent check — do not just re-read the code a second time and confirm your own reasoning:

- **CI parity (mandatory, not "if easy to run")**: read `.github/workflows/*` and run what it runs for every area the diff touches (AGENTS.md, Commands and Verification), and quote the real result line of each (`All tests passed!`, `No issues found!`, `Formatted N files (0 changed)`, `BUILD SUCCESSFUL`). At least:
  - `lib/`, `test/`, `pubspec.yaml`: the plugin checks.
  - Anything the example compiles: the example app checks.
  - Android native code or Android-facing Dart: the unsigned Android example build (needs an Android SDK and a JDK).
  - iOS native code or iOS-facing Dart: the iOS config-only and unsigned iOS example builds (need macOS, Xcode, and `bundle install` for fastlane).
  - Run `pub get` before `dart format`. If `pub get` rewrites tracked files the PR is not about, revert them afterwards.
  - If the local Flutter differs from the version CI pins, or a command cannot run locally (no Xcode, no Android SDK, missing Ruby bundle, needs a device/emulator or signing credentials), say exactly which one and why — never report it as passed. If a command fails because of the diff, report it as a finding (or fix it if asked) and re-run; quote the final output.
- **Three-sided contract claims**: for each method or key in the finding, `git grep -n '"<name>"' -- lib android ios` and quote all three sides. For error codes, quote the native line that produces the code and the Dart mapping that does (or does not) match it.
- **`result`-exactly-once claims**: list every exit path of the handler (each `return`, `guard ... else`, callback, `catch`) with its line, and mark which call `result`.
- **Parity claims**: quote the corresponding Kotlin and Swift lines side by side.
- **Dart logic / async claims**: reproduce with a throwaway test in `test/` (tests can import `package:flutter_authgear/src/...` directly), run `flutter test test/<file>`, quote the output, then delete the test. Don't hand-derive interleavings in prose only.
- **Threading claims**: cite the callback's origin (which API invokes it, on which thread/queue per its docs) and the line that calls `result` or touches UI.
- **Security claims**: cite the exact line that checks (or fails to check) the origin, frame, rpId, redirect URI, or storage location, and say whether the input is attacker-controlled (a web page in the WebView is; the app's own config is not).
- **Platform-version claims**: cite the API's minimum version from its declaration or docs and the guard (or its absence) in the diff, against the declared Android `minSdk` / iOS minimum.
- **Spec claims**: quote the server spec or server code (authgear-server) beside the SDK line.
- **CHANGELOG claims**: quote the entry (or `grep -n` showing its absence) next to the code change it should describe.
- **Every `file:line` citation**: re-derive each one against the file on disk *after* the report is drafted, and quote the line's actual text beside the number. `grep -n '<the exact text>' <file>` is the check; if the text is gone, the finding is stale.
- **Behavior-change claims**: show the before and the after — `git show <base>:<path>` for the old code, the working file for the new — don't assert the delta.
- **Classification check**: re-read each finding's heading against the classification rule in Phase 2. Look for an observable wrong result filed under Code quality, and a deliberate change filed under Bugs. Moving findings between headings at this stage is normal.
- **Sibling SDK parity claims**: when a finding says the plugin diverges from a sibling SDK, grep the sibling in the workspace (`../authgear-sdk-android`, `../authgear-sdk-ios`, `../authgear-sdk-js`) and cite its file and line; if it is not available, say you could not check it.
- **Scope check**: re-check `git diff --stat` against `git show --stat` per commit, so no claim is about upstream `main`'s unrelated churn.

While verifying, also spend one pass on files the PR touched but you have not fully read (compare the per-commit `--stat` from Phase 1 with what you opened) — new bugs are often in the files that got the least attention, typically the second platform's implementation.

## Output format

- The seven Phase 2 headings, each finding carrying its `<ID> (<severity>) — <name>` label and a `file:line` reference. Include the Behavior changes, Security and Performance headings even when empty — state explicitly that none were found.
- Quote the cited line's text next to the first `file:line` of each finding, not the number alone.
- A CI parity block: each command run, its quoted result, and each command not run with the reason.
- For a follow-up verification request specifically, present findings as: original claim → verification method used → outcome (confirmed / refined / retracted), keeping each finding's original ID. Follow with any newly found issues, numbered after the existing ones.
- Close with what blocks merge and what does not, by ID.
- Keep prose tight — this is a report to act on, not an essay.
