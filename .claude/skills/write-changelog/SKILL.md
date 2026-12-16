---
name: write-changelog
description: Decide whether a change needs a CHANGELOG.md entry, and write it in this repo's format; stamp the Unreleased section when bumping the version for a release. Use for every change an app developer could notice (public Dart API, behavior on Android or iOS, Flutter/platform requirements, new native dependencies), when asked to update the changelog or record a breaking change, and when preparing a release.
---

# Write Changelog

`CHANGELOG.md` is written by hand, one entry at a time, **in the same PR as the change it describes**, not in bulk before a release. pub.dev shows it on the package page. Its reader is an app developer deciding whether to upgrade `flutter_authgear` and what to do when they do.

## When to add an entry

Add one when an app using the plugin can notice the change:

- a public API added, changed, deprecated or removed (anything exported by `lib/flutter_authgear.dart`)
- a behavior change on either platform: what a method returns or throws, when the session is cleared, what the web view shows
- a bug fix an app could have observed
- a change to what apps need to build: minimum Flutter or Dart version, Android `compileSdk`/AGP/Kotlin/JDK, iOS minimum version, how the iOS plugin is installed (Swift Package Manager or CocoaPods)
- a new native dependency the plugin brings in (Gradle or Swift package)
- a security fix

Do **not** add one for internal refactors, tests, CI, fastlane, the Ruby `Gemfile.lock`, docs typos, or changes only to `example/`. Effort spent is not a reason for an entry: if no app can observe it, it does not belong here.

If a later change in the same release cycle changes something already under `## Unreleased`, **edit that bullet** so it describes the net effect. Do not append a second bullet that corrects the first.

## What to write

Write for someone reading the file once, quickly, right before upgrading.

- Say what changed for the app, and what the app must do about it, if anything. Name the public API (`authenticate()`, `SessionStateChangeEvent.error`).
- A change on one platform only starts with the platform: `iOS: …`, `Android: …`, or `On iOS 16+, …` / `On Android, …`.
- State only what changed. Do not list things that stayed the same.
- Leave out how the work was done or verified, internal class names, and commit or PR history. No Linear refs: readers cannot open them.
- A raised requirement: give the new and old value ("raised to X.Y.Z (from A.B.C)") and why apps must follow, with a link if the reason is an upstream issue.
- A new native dependency: name it with its version only, not what it is for.
- A new API made of many methods is one bullet with a nested list of its public methods (`Authgear.authflow`, `Authflow.login()`, …), not a bullet for each.
- One bullet per line: never hard-wrap. Keep each bullet to a few sentences.

### What counts as breaking

A change is breaking when an app that builds and works today can fail to build, or behave differently, after upgrading without changing its own code:

- a public class, method, parameter or property removed or renamed, its type changed, or a parameter made required
- a changed default, or stricter validation of input that was accepted
- a removed install method (such as dropping the podspec, so apps that build with CocoaPods can no longer use the plugin)
- a removed native class apps could reference from their own Android or iOS code

**A new enum entry is not breaking.** It goes under `### Added`, although a `switch` that lists every value needs a new branch to compile: no existing code behaves differently, and the fix is one line. It is breaking only if existing code then behaves differently, such as the SDK returning the new value where it returned another known one. A value that arrived as `unknown` may arrive as the new entry; that is not breaking. The same holds for a new subclass of a `class` documented as open.

**Raised minimum versions** (Flutter, Dart, Android `compileSdk`/AGP/Kotlin/JDK, iOS deployment target) can go under `### Changed` in a minor release when raising them is common practice, as when a dependency requires a newer `compileSdk` or Flutter's own tooling moves on. Give the new and old value and why apps must follow. Use `### Breaking` when the raise is unusual for the ecosystem, or when it ships with other breaking changes and apps need it to upgrade.

Put each breaking change under `### Breaking`, and not also under another category (a removed install method is not `Removed`). Say what to do about it. A breaking entry means the next release is a major version. Prefer deprecating with `@Deprecated` first, and record that under `### Deprecated`.

### Changes ported from the native SDKs

This plugin often ports a feature from authgear-sdk-android and authgear-sdk-ios. Reuse the wording of their entries where it fits, adjusted to the Dart API names and with the platform prefix.

## Format

```markdown
## Unreleased

### Breaking

- `authenticate()` now throws `CancelException` when the user closes the browser, instead of returning normally. Apps must catch it.

### Added

- `makePreAuthenticatedURL()` accepts an optional `resource`.
```

- `## Unreleased` (no brackets, no link, no date) holds unreleased changes and sits directly under `# Changelog`. If it is missing (right after a release), add it back above the latest version.
- A released version is `## [X.Y.Z](https://github.com/authgear/authgear-sdk-flutter/compare/PREVIOUS...X.Y.Z) (YYYY-MM-DD)`, where `PREVIOUS` is the tag of the release below it.
- Categories, in this order, only when they have entries: `### Breaking`, `### Added`, `### Changed`, `### Deprecated`, `### Removed`, `### Fixed`, `### Security`. No empty headings, and no other names (not `Breaking changes`).
- Each bullet is `- ` followed by the whole entry on one line. Do not hard-wrap any line in the file.
- Leave released entries as they are.

## Cutting a release

Only when asked to prepare a release. Follow [DEVELOPER.md](../../../DEVELOPER.md); in this workspace the upstream remote is `authgear` and `origin` is your fork.

1. Pick the version from `## Unreleased`: any `### Breaking` entry → major; otherwise `Added` or `Deprecated` → minor; only `Fixed`/`Security` → patch.
2. In one commit `Bump version to X.Y.Z`: rename `## Unreleased` to `## [X.Y.Z](https://github.com/authgear/authgear-sdk-flutter/compare/PREVIOUS...X.Y.Z) (YYYY-MM-DD)` with today's date and the previous release's tag (`git tag --sort=-creatordate` on `authgear`), and set `version: X.Y.Z` in `pubspec.yaml`. Do not add an empty `## Unreleased`; the next change adds it.
3. Run `cd example && flutter pub get` and commit the updated `example/pubspec.lock`.
4. Open the PR (`Release X.Y.Z`) from your fork against `authgear/authgear-sdk-flutter:main`. Publishing (`flutter pub publish`) and tagging (bare semver, no `v`, pushed to `authgear`) happen after merge; do not do either unless asked. Every release must be tagged, or the next release's compare link breaks.
