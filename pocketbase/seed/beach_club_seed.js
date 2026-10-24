// Seed data: "start with the sample beach club" loads the 25-person scenario
// (plan SS4.4) into a fresh business. Ozcan runs this during installation:
//   pocketbase superuser ... (see docs/deploy.md)
// The app offers this as a one-click action; the same payload is exposed at
// POST /api/collections/businesses/records + batch employees create.

/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  // no-op for migration purposes; seeding happens via the app/API so each
  // visitor's business stays isolated. This file documents the payload.
  console.log("seed payload lives in seed/beach_club_seed_data.json");
}, (app) => {});
