/// <reference path="../pb_data/types.d.ts" />
// App settings:
// - built-in rate limiting on, with PocketBase's default rules plus one:
//   a signed-in manager seeding the sample club creates ~25 staff records at
//   once, over the default 20 creates per 5 s (batch sub-requests count too);
// - the client IP is read from Cloudflare's header, because behind the
//   tunnel every request arrives from 127.0.0.1 and would share one bucket;
// - the batch API on, so that seeding is one atomic request;
// - the built-in backup daily at 03:00 server time, keeping the last 7.

migrate((app) => {
  const settings = app.settings()
  settings.meta.appName = "Shift Planner"
  settings.rateLimits.enabled = true
  settings.rateLimits.rules.push({
    label: "employees:create", audience: "@auth", duration: 10, maxRequests: 60,
  })
  settings.trustedProxy.headers = ["CF-Connecting-IP"]
  settings.trustedProxy.useLeftmostIP = false
  settings.batch.enabled = true
  settings.batch.maxRequests = 100
  settings.backups.cron = "0 3 * * *"
  settings.backups.cronMaxKeep = 7
  app.save(settings)
}, (app) => {
  const settings = app.settings()
  settings.rateLimits.enabled = false
  settings.rateLimits.rules = settings.rateLimits.rules.filter((r) => r.label !== "employees:create")
  settings.trustedProxy.headers = []
  settings.batch.enabled = false
  settings.backups.cron = ""
  app.save(settings)
})
