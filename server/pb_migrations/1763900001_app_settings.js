/// <reference path="../pb_data/types.d.ts" />
// App settings: built-in rate limiting on (PocketBase's default rules), and
// the built-in backup daily at 03:00 server time, keeping the last 7.

migrate((app) => {
  const settings = app.settings()
  settings.meta.appName = "Shift Planner"
  settings.rateLimits.enabled = true
  settings.backups.cron = "0 3 * * *"
  settings.backups.cronMaxKeep = 7
  app.save(settings)
}, (app) => {
  const settings = app.settings()
  settings.rateLimits.enabled = false
  settings.backups.cron = ""
  app.save(settings)
})
