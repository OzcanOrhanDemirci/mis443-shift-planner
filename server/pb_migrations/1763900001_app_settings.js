/// <reference path="../pb_data/types.d.ts" />
// App settings:
// - built-in rate limiting on, with PocketBase's default rules;
// - the client IP is read from Cloudflare's header, because behind the
//   tunnel every request arrives from 127.0.0.1 and would share one bucket;
// - the batch API on, so the app can seed the sample business (one business
//   settings update and ~25 staff records) in one atomic request instead of
//   tripping the per-IP create limit;
// - the built-in backup daily at 03:00 server time, keeping the last 7.

migrate((app) => {
  const settings = app.settings()
  settings.meta.appName = "Shift Planner"
  settings.rateLimits.enabled = true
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
  settings.trustedProxy.headers = []
  settings.batch.enabled = false
  settings.backups.cron = ""
  app.save(settings)
})
