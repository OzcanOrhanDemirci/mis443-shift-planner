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

## Deferred (next pass)

- gen-l10n ARB files (TR default shipped inline today; EN option pending).
- WhatsApp ACTION_SEND intent filter on Android (needs the platform channel
  or `receive_sharing_intent` package; the request screen's text box is ready
  to receive the shared text).
- Windows print/paste box is present; employee self-service account flow
  depends on live PocketBase (installation).
