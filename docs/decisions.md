# Technical decisions

Package and approach choices with rationale (maintenance status checked on
pub.dev at selection time, 2026-10-24).

> **2026-10-27:** rows 1-5 and the deferred list belonged to the Flutter app,
> which was removed after the build audit; the UI is rebuilt from scratch on
> the concept in `design/`. Rows 6-7 still apply to the engine; row 8's
> notebook was removed with the results made before the engine fixes.

| # | Choice | Rationale |
|---|---|---|
| 1 | `flutter_riverpod` 3.x with **manual Notifier providers** (no riverpod_generator) | same package as the planned stack; avoids a build_runner codegen step in the initial build; migrating to generated annotations later is mechanical |
| 2 | `go_router` | official routing package, actively maintained |
| 3 | `pocketbase` Dart SDK | first-party, maintained; needed for auth + realtime |
| 4 | `http` | core-team maintained, zero transitive deps; the engine client only needs POST/GET JSON |
| 5 | `intl` | localization backbone; the first release ships Turkish strings inline and gen-l10n (TR arb + EN arb) is the next polish step — see PROGRESS.md F9 notes |
| 6 | Engine HTTP client on stdlib `urllib` (no requests/httpx in core) | plan §6: the engine core depends only on numpy + stdlib; the service adds httpx |
| 7 | OR-Tools as optional extra | CP-SAT is a comparison method; the core (GA/checker/simulator) must run without it |
| 8 | matplotlib only in the notebook layer (not an engine dependency) | keeps the installable engine light |

## The rebuilt app (`app/`, 2026-11-23)

Maintenance checked on pub.dev on 2026-11-23. Versions are capped by the
pinned Flutter 3.41.4 / Dart 3.11.1: the newest riverpod releases need Dart
3.12, so the riverpod set is pinned exactly.

| # | Choice | Rationale |
|---|---|---|
| 9 | `flutter_riverpod` 3.3.1, `riverpod_annotation` 4.0.2, `riverpod_generator` 4.0.3 + `build_runner` | the planned stack (plan §12) with code generation; these are the last versions that resolve on Dart 3.11 (later ones need Dart ≥ 3.12); generated `*.g.dart` files are committed so a build needs no codegen step |
| 10 | `go_router` 17 | official routing package (flutter.dev publisher); role-based redirects and a shell route for the tab bar |
| 11 | `pocketbase` 0.26 | first-party SDK; auth, records, realtime subscriptions |
| 12 | `http` 1.x | dart.dev publisher; the engine client only needs JSON POST/GET with a bearer token |
| 13 | `intl` + gen-l10n (`flutter_localizations`) | Turkish template ARB, English second; no strings inline in widgets |
| 14 | `shared_preferences` | flutter.dev publisher; small local settings (language) |
| 15 | Android share target without a package | a 40-line `MethodChannel` in `MainActivity.kt` (ACTION_SEND text/plain); `receive_sharing_intent` pulls in more than one text intent needs |
| 16 | Fonts and textures bundled as assets | Fraunces, Bricolage Grotesque, JetBrains Mono (SIL OFL 1.1, licence files beside the fonts); ambientCG CC0 textures downsized from the design's sources; nothing fetched at run time |
| 17 | In-memory `FakeBackend` behind the `Backend` interface | screens run without servers (no `PB_URL`), seeded with the sample club and eight weeks the engine's GA solved offline; its rule check and message parser are stand-ins, the real ones are the engine's |
| 18 | `usesCleartextTraffic` on Android | the local dev servers speak plain HTTP (emulator → 10.0.2.2); the public deployment goes through the HTTPS tunnel |
