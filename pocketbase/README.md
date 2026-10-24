# PocketBase (backend data + auth)

- **Version pinned:** v0.40.5 (pre-1.0 software; minor patch updates allowed,
  minor-version jumps need Özcan's approval).
- `pocketbase.exe` never enters the repo. `download.ps1` fetches the pinned
  version and verifies SHA256.
- Schema and access rules live in `pb_migrations/` as JS migrations (no
  `pb_hooks` — no server-side business logic).
- Seed data (`seed/`) contains the 25-person fictional beach club scenario
  for the "start with sample data" option.
- Backups: PocketBase's built-in backup (daily, 7 copies, see
  `../docs/deploy.md`). Restore is tested once during installation.

## Setup (Özcan runs this — plan §0.7a)

```powershell
cd pocketbase
.\download.ps1            # downloads pocketbase.exe v0.40.5 + SHA256 check
.\pocketbase.exe migrate up
.\pocketbase.exe serve    # local dev; see scripts/windows for service setup
```

Registration flow (no custom code): manager signs up with email+password
(role `manager`, empty business) → creates a `businesses` record owned by
themselves → links their user's `business` field → creates `employee` users
and their `users` accounts. Every collection is scoped to
`business = @request.auth.business`; a visitor's data is never visible to
another business.

## Access-rule tests

`tests/access_rules.py` (engine venv) exercises every rule: authorized
passes, unauthorized is rejected, other businesses stay invisible. It needs
a running PocketBase — marked to run during installation with Özcan
(plan §11/§15), not part of CI.
