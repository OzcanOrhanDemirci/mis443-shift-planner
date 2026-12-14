# Running the shift planner on Windows

This is the term project of MIS443 Applied AI in Business (İzmir Bakırçay
University, Fall 2026), a course assignment concept and not a product. For the
course it runs on purpose on a local Windows PC instead of a cloud host.

Two processes run directly on Windows (no WSL, no Docker):

| Process | What | Scripts |
|---|---|---|
| PocketBase v0.40.6 | login (email + password), all data, access rules, backups | `server/` |
| Engine service | the stateless FastAPI wrapper around the planning engine | `service/` |

Both start at boot without anyone signing in, as two Task Scheduler tasks
(`\ShiftPlanner\PocketBase`, `\ShiftPlanner\Engine`) that run as the installing
user with the S4U logon and restart after a failure. They listen on
`127.0.0.1` only; the outside world reaches them later through a Cloudflare
tunnel (last section). PocketBase is pre-1.0 software: minor versions may
break things, so the version is pinned and only patch releases are taken.

All commands run from the repository root in PowerShell.

## Release builds (sample mode)

The portfolio release contains `beach-shift-planner-android.apk` and a zip
of the `beach-shift-planner-windows` folder. Install the APK on Android or
extract the Windows zip and run `shiftplanner.exe` from the extracted folder.
Both run on the built-in sample beach club without a server. Choose a
sample role on the sign-in screen. On a fresh install the app follows the
device language (Turkish on a Turkish device, English otherwise); the
account menu switches it after signing in.
The sample clock opens on Friday, 24 July 2026, in the published week
of 20 July.

```powershell
cd app
flutter build apk --release
flutter build windows --release
```

These builds take no Dart defines. Package
`app/build/app/outputs/flutter-apk/app-release.apk` and the entire
`app/build/windows/x64/runner/Release/` folder. Follow the rest of this
document to set up the full system with PocketBase, the planning engine
and the live language model.

## Setup

1. **Python environment** for the engine service (Python 3.10 or newer):

   ```powershell
   python -m venv engine\.venv
   engine\.venv\Scripts\pip install -e "engine[service]"
   ```

2. **PocketBase binary.** Downloads the pinned release and checks its SHA256;
   the binary goes to `server\bin\` and stays out of git:

   ```powershell
   powershell -ExecutionPolicy Bypass -File server\download.ps1
   ```

3. **Choose ports.** Two free ports, checked on the day; nothing is hard-coded:

   ```powershell
   netstat -ano | Select-String LISTENING
   # or let the helper pick the first two free ones from 8190-8299:
   . .\scripts\windows\common.ps1; Find-FreePorts 2
   ```

4. **Settings.** Copy `.env.example` to `.env` and fill in `PB_PORT`,
   `ENGINE_PORT`, `PB_DATA_DIR` (an absolute path outside the repository, so
   no git command can ever reach the data) and, when the live LLM is wanted,
   `ANTHROPIC_API_KEY` (an Anthropic API key; the model is `claude-haiku-5-5`
   unless `LLM_MODEL` names another). Without the key the LLM endpoints run
   on the built-in MockLLM. `.env` is ignored by git; the key lives only
   there and in the engine's environment, never in the app.

5. **Superuser** for the admin UI (`http://127.0.0.1:<PB_PORT>/_/`). Choose a
   long password and keep it in the password vault:

   ```powershell
   server\bin\pocketbase.exe superuser upsert <email> <password> --dir <PB_DATA_DIR>
   ```

   The schema, rules, rate limits and the backup schedule come from
   `server\pb_migrations` and are applied automatically when PocketBase starts.

6. **Install and start** (elevated PowerShell, "Run as administrator"):

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\windows\install.ps1 -EnvFile .env -Start
   ```

7. **Check:**

   ```powershell
   Invoke-RestMethod http://127.0.0.1:<PB_PORT>/api/health
   Invoke-RestMethod http://127.0.0.1:<ENGINE_PORT>/health
   Get-ScheduledTask -TaskPath \ShiftPlanner\ | Get-ScheduledTaskInfo
   ```

Logs: one file per start under `LOG_DIR` (default `server\logs\prod`),
`pocketbase-<time>.log`, `engine-<time>.log` and their `.err.log`; files older
than 30 days are deleted at the next start. Tokens and message texts are never
logged, and the engine runs without an access log.

## Update

1. Make a backup first (admin UI: Settings, Backups, "Initialize new backup").
2. Pull and refresh the environment:

   ```powershell
   git pull
   engine\.venv\Scripts\pip install -e "engine[service]"
   powershell -ExecutionPolicy Bypass -File server\download.ps1   # no-op unless the pin changed
   ```

3. Restart both tasks; new migrations apply on start:

   ```powershell
   foreach ($t in "Engine", "PocketBase") { Stop-ScheduledTask -TaskPath \ShiftPlanner\ -TaskName $t }
   foreach ($t in "PocketBase", "Engine") { Start-ScheduledTask -TaskPath \ShiftPlanner\ -TaskName $t }
   ```

To move PocketBase to a newer patch release, change `$Version` and `$Sha256`
in `server\download.ps1` together (the hash is the digest GitHub lists for
`pocketbase_<version>_windows_amd64.zip`), and the Linux pin in
`.github/workflows/ci.yml`; then run the access tests.

## Backups

PocketBase's built-in backup runs daily at 03:00 and keeps the last 7, as zip
files in `<PB_DATA_DIR>\backups`. They are on the same disk as the data, so a
nightly copy of that folder to another place is still needed once real users
are on the server.

## Restore

1. Stop PocketBase: `Stop-ScheduledTask -TaskPath \ShiftPlanner\ -TaskName PocketBase`
2. Restore a zip from `<PB_DATA_DIR>\backups` (or give a full path):

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\windows\restore-backup.ps1 -EnvFile .env -Backup <name>.zip
   ```

   The current data directory is kept beside it as
   `<dir>-before-restore-<time>`, and its backups folder is carried over.
3. Start PocketBase again and check the data; then delete the kept directory.

PocketBase can also restore from its admin UI, which then restarts the
process by itself; that path has not been tried here, the script above has.

**Restore drill, 2026-11-23, on the dev instance:** a backup was made through
the API (`restore-drill.zip`), then an event record was added. The instance
was stopped, the script restored the zip and the instance was started again.
Result: the event made after the backup was gone, the 25 staff records and the
demo accounts were there and could sign in, and the backups folder was intact.

## Uninstall

Elevated PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\windows\uninstall.ps1 -EnvFile .env
```

This removes the two tasks and stops their processes; it touches no other task
or service. Data, backups and logs stay where they are and are deleted by hand
if wanted.

## Local development instance

```powershell
powershell -ExecutionPolicy Bypass -File scripts\windows\start-dev.ps1
powershell -ExecutionPolicy Bypass -File scripts\windows\stop-dev.ps1
```

The first start picks two free ports and writes `server\dev.local.env`,
seeds a demo business from the sample beach club (a manager and an employee
account) and writes the URLs and passwords to
`server\dev-credentials.local.md`. Both files, the data (`server\pb_data\dev`)
and the logs are ignored by git. The servers listen on `127.0.0.1`; the
Android emulator reaches them at `10.0.2.2`. Build the app with
`--dart-define=PB_URL=http://10.0.2.2:<PB_PORT> --dart-define=ENGINE_URL=http://10.0.2.2:<ENGINE_PORT>`.

## Recording real LLM replies

The notebook and the tests need no key: they replay recorded replies from
`data/llm_cache`. The recording is made once, with the key in `.env` (or in
the `ANTHROPIC_API_KEY` environment variable):

```powershell
engine\.venv\Scripts\python scripts\record_llm.py          # dry run: counts the calls
engine\.venv\Scripts\python scripts\record_llm.py --yes    # records
```

It needs the `anthropic` package, which `engine[service]` and `engine[llm]`
install. At the end it prints the calls made, the input and output tokens
the API reported and their cost. A rerun skips what is already recorded.

## Access tests

`server/tests` start a throwaway PocketBase on a free port with a temporary
data directory and check every access rule (and the engine service against
real tokens):

```powershell
engine\.venv\Scripts\pip install -e "engine[dev,service]"
engine\.venv\Scripts\python -m pytest server\tests
```

CI runs them on Linux with the pinned Linux binary.

## Presentation on a Mac

Built and run on an Apple-silicon MacBook (macOS 27, Xcode 27) on 13 Dec
2026. For the presentation everything runs on the one Mac: PocketBase, the
engine and the macOS app, all on `127.0.0.1`. Nothing depends on the Windows
PC, on a tunnel or on the classroom network; only the live language model
needs the internet.

**One-time setup** (already done on the presenter's Mac):

1. Python 3.10 or newer:
   `python3 -m venv engine/.venv && engine/.venv/bin/pip install -e "engine[service]"`
2. The pinned PocketBase for Apple silicon, `pocketbase_0.40.6_darwin_arm64.zip`
   (SHA256 `7f2f7544e9ee5994ab69f84b22a4ab9a3bcfed58c1dad7206d05ebeb753f968b`),
   downloaded with `curl` and unzipped to `server/bin/pocketbase`.
3. The data: a copy of the development instance's data directory
   (`data.db`, `auxiliary.db`) unzipped into `server/pb_data/dev`. The
   accounts come with it.
4. The language model key, one line `ANTHROPIC_API_KEY=...` in
   `server/model.local.env` (gitignored, `chmod 600`).
5. The app: `FLUTTER=<flutter 3.41.x>/bin/flutter scripts/macos/build.sh`.
   The lock file resolves on Flutter 3.41 (the project's version); newer
   Flutter releases pin a `matcher` that conflicts with `riverpod_generator`.
   The build has the local addresses and the fixed clock
   `DEMO_NOW=2026-07-24T14:00` (a moment in a published week of the sample
   season); a build with a fixed clock is for the presenter's own machine
   and is not handed out.

**Running it** (`scripts/macos/`; each `.command` file can be double-clicked
in Finder):

| Command | What it does |
|---|---|
| `start.sh` / `start.command` | PocketBase, the engine with the live model, then the app |
| `start.sh --offline` / `start-offline.command` | the same with the MockLLM: no network at all |
| `start.sh --rehearsal` / `rehearsal.command` | serves a fresh copy of the data, so a rehearsal leaves the real demo data untouched |
| `stop.sh` / `stop.command` | quits the app and stops both servers (by PID) |

`start.sh` checks that the model's API is reachable before it starts the
engine; if it is not, it starts on the MockLLM and says so. If the network
drops after a live start, reading a message can hang until the app gives up
after 90 seconds (the engine would fall back to its keyword reader only
after its own longer limit): `stop.sh`, then `start.sh --offline`. Logs are in `server/logs/mac/`.

**What the macOS runner changes against Flutter's template:**

- `com.apple.security.network.client` in both entitlements files: the
  sandboxed template blocks outgoing connections, even to `127.0.0.1`.
- The window opens at the Windows runner's 1480 x 940, shrunk to the
  visible screen and centred (`MainFlutterWindow.swift`); the app is named
  Vardiya.
- Deployment target macOS 12.0 (Xcode 27 rejects the template's 10.15), and
  the Release build is arm64 only (Flutter 3.41's universal-framework check
  fails under Xcode 27).
- Sharing a message from WhatsApp into the app is an Android feature (an
  intent filter); on the desktop builds the message is pasted.

## Last step: public access through a Cloudflare tunnel

Not set up yet: opening the servers to the internet is a deploy to a live
system and waits for the owner's approval. When approved:

- Subdomains of `ozcanorhandemirci.com` are still to be chosen (for example
  one for PocketBase and one for the engine).
- The tunnel gets **its own name** (for example `shift-planner`) and **its own
  config folder**, separate from any tunnel already on the machine.
- It runs as a third scheduled task (`\ShiftPlanner\Tunnel`, same S4U
  settings as the others) running
  `cloudflared --config <own folder>\config.yml tunnel run shift-planner`.
  `cloudflared service install` is **not** used: it would create or replace a
  Windows service named `cloudflared`, and an existing service of that name
  must not be touched.
- `config.yml` maps each hostname to `http://127.0.0.1:<PB_PORT>` and
  `http://127.0.0.1:<ENGINE_PORT>`, with a final `http_status:404` rule.
- PocketBase already reads the client IP from Cloudflare's `CF-Connecting-IP`
  header, so its per-IP rate limits keep working behind the tunnel. Set the
  public PocketBase URL as the Application URL in the admin UI.
- The app is then built with the two public URLs in `--dart-define`.
