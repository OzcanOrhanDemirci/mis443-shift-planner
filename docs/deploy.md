# Deployment (Windows, self-hosted)

This project intentionally runs on Özcan's own always-on Windows PC — a
conscious choice for a course project, not a hosted SaaS. WSL and Docker are
deliberately **not** used (the machine runs other production systems that must
not be disturbed).

Everything below is run by **Özcan**; the agent only wrote the scripts
(plan §0.7a). All scripts support `-WhatIf` dry runs and are annotated
step by step.

## 1. Install

```powershell
# 1.1 engine venv (project-local)
cd C:\dev\vardiya\engine
py -3.14 -m venv .venv
.venv\Scripts\pip install -e ".[service,ortools,dev]"

# 1.2 PocketBase binary (pinned v0.40.5, SHA256-verified)
cd ..\pocketbase
.\download.ps1                      # pin the official SHA256 on first run!
.\pocketbase.exe migrate up         # applies pb_migrations/

# 1.3 choose free ports (installation-day measurement)
netstat -ano | findstr LISTENING    # pick PB_PORT / ENGINE_PORT, defaults 8090/8000

# 1.4 register the autostart tasks (Task Scheduler, distinct names)
cd ..\scripts\windows
.\install-services.ps1 -PbPort 8090 -EnginePort 8000
Start-ScheduledTask vardiya-pocketbase
Start-ScheduledTask vardiya-engine

# 1.5 smoke test
curl http://127.0.0.1:8090/api/health
curl http://127.0.0.1:8000/health

# 1.6 access-rule tests against the live PocketBase
..\..\engine\.venv\Scripts\python ..\..\pocketbase\tests\access_rules.py `
    --manager <email> --manager-pass <pw> --employee <email> --employee-pass <pw>
```

First-run accounts: manager signs up in the app (email+password) → creates the
business ("start with sample data" loads `pocketbase/seed/beach_club_seed_data.json`)
→ creates employee users.

## 2. App

```powershell
cd app
flutter build windows                 # desktop
flutter build apk --release --dart-define=PB_URL=http://<lan-ip>:8090 `
                            --dart-define=ENGINE_URL=http://<lan-ip>:8000
# Android emulator uses 10.0.2.2 for the host loopback; a real phone uses the
# PC's LAN IP. No secrets ship in the APK (plan §14).
```

## 3. Tunnel (optional, after the domain is bought)

```powershell
.\install-tunnel.ps1 -Domain ozcanorhandemirci.com -TunnelToken <token>
# then in the Cloudflare dashboard map:
#   vardiya.<domain>     -> http://127.0.0.1:8090
#   vardiya-api.<domain> -> http://127.0.0.1:8000
```

The script uses its own config directory (`~/.cloudflared-vardiya`) and the
task name `vardiya-tunnel`; it never touches the machine's existing
cloudflared services (plan §13).

## 4. Backups

```powershell
.\backup-pocketbase.ps1               # zip snapshot + 7-copy retention
# register it daily:
Register-ScheduledTask -TaskName vardiya-backup -Action (New-ScheduledTaskAction `
  -Execute powershell.exe -Argument "-File `"$PWD\backup-pocketbase.ps1`"") `
  -Trigger (New-ScheduledTaskTrigger -Daily -At 03:30)
```

**Restore (tested once at installation):** stop the `vardiya-pocketbase`
task, `Expand-Archive pb_<stamp>.zip -DestinationPath pocketbase\pb_data -Force`,
start the task, verify a published plan loads in the app.

## 5. LLM key

Set `LLM_BASE_URL/LLM_API_KEY/LLM_MODEL` in the engine task's environment
only. Record the cache once: `scripts/record_llm.py --yes`. Spend guards:
60 solves/user/hour, 50 LLM calls/user/day, 300 global/day (service) and a
provider-side spending cap (recommended, plan §14).

## 6. Update

```powershell
git pull
cd engine; .venv\Scripts\pip install -e ".[service,ortools,dev]"
cd ..\scripts\windows; .\uninstall-services.ps1; .\install-services.ps1
```

## 7. Uninstall

```powershell
.\uninstall-services.ps1              # removes vardiya-* tasks only
Unregister-ScheduledTask -TaskName vardiya-backup -Confirm:$false
Unregister-ScheduledTask -TaskName vardiya-tunnel -Confirm:$false
```
