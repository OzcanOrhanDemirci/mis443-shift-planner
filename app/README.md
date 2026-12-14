# Vardiya: the app

The Flutter app of the MIS443 course project (see the [repository
README](../README.md)): a shift planner for a fictional three-floor beach
club, for Android, Windows and macOS. It is a course assignment concept,
not a product, and is not published to any store. The macOS build is made
from source on an Apple-silicon Mac for the class presentation
(`docs/deploy.md`, "Presentation on a Mac").

The app does not send event nights to the engine yet: they are part of the
engine, the study and the API, but every week the app plans has none.

The app holds the product logic and talks to two servers: PocketBase (sign-in
and all data) and the stateless engine service (planning, rule check,
reading and explaining requests). No secret is built into it; the language
model's key lives on the server.

## Screens

| Who | Screens |
|---|---|
| Manager | weekly plan (build, edit by hand, publish), who is where (floor by floor, hour by hour), requests and swaps (paste or share a WhatsApp message, see what was understood, the proposed change and its check, approve or reject), team hours against the 45-hour week, reports, settings and staff |
| Employee | my week, my hours and requests, the published plan, who is where, swaps waiting for my answer |

Screenshots of every screen at phone size are in
[`screenshots/phone/`](screenshots/phone/), taken in the English interface
(the staff's own messages stay Turkish). The
[`screenshots/desktop/`](screenshots/desktop/) set shows the Windows manager
screens in English and the weekly grid after a shift edit in Turkish. Switch
languages in the account menu.

## Run it

Start the local development instance first (`docs/deploy.md`, "Local
development instance"); it prints the two addresses and writes the demo
accounts to `server/dev-credentials.local.md`.

```bash
# Windows
flutter run -d windows \
  --dart-define=PB_URL=http://127.0.0.1:<PB_PORT> \
  --dart-define=ENGINE_URL=http://127.0.0.1:<ENGINE_PORT>

# Android emulator (it reaches the PC at 10.0.2.2)
flutter run -d emulator-5554 \
  --dart-define=PB_URL=http://10.0.2.2:<PB_PORT> \
  --dart-define=ENGINE_URL=http://10.0.2.2:<ENGINE_PORT>
```

Without `PB_URL` the app opens on the in-memory sample club, with no server.

The sample club's season is June to September 2026. To look at it outside
the season, give the app a fixed clock: `--dart-define=DEMO_NOW=2026-07-24T14:00`.
The other development switches are described in `lib/core/config.dart`; a
build that carries them is not handed to anyone.

## Checks

```bash
flutter analyze
# The manager's whole flow against the running development instance
# (the header of the test file lists the defines it needs):
flutter test integration_test/manager_flow_test.dart -d windows ...
```

## Layout

| Path | Contents |
|---|---|
| `lib/app/` | routing and the app shell |
| `lib/core/` | configuration, theme, shared widgets, the PocketBase and engine clients |
| `lib/features/` | one folder per screen group: auth, schedule, floors, requests, hours, reports, settings, employee |
| `lib/l10n/` | Turkish and English texts |
| `assets/` | fonts, textures, the rendered club model |
