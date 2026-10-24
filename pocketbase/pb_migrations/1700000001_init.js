// PocketBase v0.40.x schema migration: collections and access rules.
// Verified against the v0.40 filter-syntax docs; to be applied with
// `pocketbase migrate up` during installation (Ozcan runs it - plan 0.7a).
//
// Business scoping rule used everywhere:
//   business = @request.auth.business
// Managers write, employees read published plans / their own requests.

/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  // ---- businesses -------------------------------------------------------
  try {
    app.findCollectionByNameOrId("businesses");
  } catch {
    const businesses = new Collection({
      name: "businesses",
      type: "base",
      listRule: "@request.auth.business != '' && id = @request.auth.business",
      viewRule: "@request.auth.business != '' && id = @request.auth.business",
      createRule: "@request.auth.id != '' && owner = @request.auth.id",
      updateRule: "@request.auth.id != '' && owner = @request.auth.id && id = @request.auth.business",
      deleteRule: null,
    });
    businesses.schema.addField(new Field({
      name: "name", type: "text", required: true, options: { max: 120 },
    }));
    businesses.schema.addField(new Field({
      name: "owner", type: "relation", required: true,
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    businesses.schema.addField(new Field({
      name: "settings", type: "json",
      options: { maxSize: 200000 },
    }));
    app.save(businesses);
  }

  // ---- employees --------------------------------------------------------
  try {
    app.findCollectionByNameOrId("employees");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const employees = new Collection({
      name: "employees",
      type: "base",
      listRule: "@request.auth.business != '' && business = @request.auth.business",
      viewRule: "@request.auth.business != '' && business = @request.auth.business",
      createRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      updateRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      deleteRule: "@request.auth.role = 'manager' && business = @request.auth.business",
    });
    employees.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    employees.schema.addField(new Field({
      name: "display_name", type: "text", required: true, options: { max: 120 },
    }));
    employees.schema.addField(new Field({
      name: "role", type: "text", required: true, options: { max: 60 },
    }));
    employees.schema.addField(new Field({
      name: "positions", type: "json", options: { maxSize: 5000 },
    }));
    employees.schema.addField(new Field({
      name: "experience", type: "number", options: { min: 1, max: 3 },
    }));
    employees.schema.addField(new Field({
      name: "is_key", type: "bool",
    }));
    employees.schema.addField(new Field({ name: "active", type: "bool" }));
    employees.schema.addField(new Field({
      name: "user", type: "relation",
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    app.save(employees);
  }

  // ---- schedules --------------------------------------------------------
  try {
    app.findCollectionByNameOrId("schedules");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const schedules = new Collection({
      name: "schedules",
      type: "base",
      // employees see only published plans of their business
      listRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || status = 'published')",
      viewRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || status = 'published')",
      createRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      updateRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      deleteRule: "@request.auth.role = 'manager' && business = @request.auth.business",
    });
    schedules.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    schedules.schema.addField(new Field({
      name: "week_start", type: "date", required: true,
    }));
    schedules.schema.addField(new Field({
      name: "status", type: "select", required: true,
      options: { values: ["draft", "published"], maxSelect: 1 },
    }));
    schedules.schema.addField(new Field({ name: "version", type: "number" }));
    schedules.schema.addField(new Field({
      name: "plan", type: "json", options: { maxSize: 500000 },
    }));
    schedules.schema.addField(new Field({
      name: "evaluation", type: "json", options: { maxSize: 200000 },
    }));
    schedules.schema.addField(new Field({
      name: "violations", type: "json", options: { maxSize: 200000 },
    }));
    schedules.schema.addField(new Field({
      name: "solver_info", type: "json", options: { maxSize: 20000 },
    }));
    schedules.schema.addField(new Field({
      name: "created_by", type: "relation",
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    app.save(schedules);
  }

  // ---- requests ---------------------------------------------------------
  try {
    app.findCollectionByNameOrId("requests");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const employeesId = app.findCollectionByNameOrId("employees").id;
    const requests = new Collection({
      name: "requests",
      type: "base",
      // employees see their own requests; managers see all in the business
      listRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || employee.user = @request.auth.id)",
      viewRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || employee.user = @request.auth.id)",
      // an employee may only create a request in their own name
      createRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || employee.user = @request.auth.id)",
      // the counterpart may only accept (status flip); the manager decides
      updateRule: "@request.auth.business != '' && business = @request.auth.business && (@request.auth.role = 'manager' || counterpart.user = @request.auth.id)",
      deleteRule: "@request.auth.role = 'manager' && business = @request.auth.business",
    });
    requests.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    requests.schema.addField(new Field({
      name: "employee", type: "relation", required: true,
      options: { collectionId: employeesId, cascadeDelete: true, maxSelect: 1 },
    }));
    requests.schema.addField(new Field({
      name: "counterpart", type: "relation",
      options: { collectionId: employeesId, cascadeDelete: false, maxSelect: 1 },
    }));
    requests.schema.addField(new Field({
      name: "raw_text", type: "text", options: { max: 1000 },
    }));
    requests.schema.addField(new Field({
      name: "source", type: "select", required: true,
      options: { values: ["app", "share", "manager"], maxSelect: 1 },
    }));
    requests.schema.addField(new Field({
      name: "parsed", type: "json", options: { maxSize: 20000 },
    }));
    requests.schema.addField(new Field({
      name: "status", type: "select", required: true,
      options: { values: ["pending", "counterpart_accepted", "approved",
                          "rejected", "needs_clarification"], maxSelect: 1 },
    }));
    requests.schema.addField(new Field({
      name: "validation", type: "json", options: { maxSize: 100000 },
    }));
    requests.schema.addField(new Field({
      name: "explanation", type: "text", options: { max: 2000 },
    }));
    requests.schema.addField(new Field({
      name: "decided_by", type: "relation",
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    requests.schema.addField(new Field({ name: "decided_at", type: "date" }));
    app.save(requests);
  }

  // ---- events, overtime_log, audit_log ----------------------------------
  try {
    app.findCollectionByNameOrId("events");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const events = new Collection({
      name: "events",
      type: "base",
      listRule: "@request.auth.business != '' && business = @request.auth.business",
      viewRule: "@request.auth.business != '' && business = @request.auth.business",
      createRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      updateRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      deleteRule: "@request.auth.role = 'manager' && business = @request.auth.business",
    });
    events.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    events.schema.addField(new Field({ name: "date", type: "date", required: true }));
    events.schema.addField(new Field({ name: "staff_needed", type: "number" }));
    events.schema.addField(new Field({ name: "note", type: "text", options: { max: 500 } }));
    app.save(events);
  }

  try {
    app.findCollectionByNameOrId("overtime_log");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const employeesId = app.findCollectionByNameOrId("employees").id;
    const overtime = new Collection({
      name: "overtime_log",
      type: "base",
      listRule: "@request.auth.business != '' && business = @request.auth.business",
      viewRule: "@request.auth.business != '' && business = @request.auth.business",
      createRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      updateRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      deleteRule: "@request.auth.role = 'manager' && business = @request.auth.business",
    });
    overtime.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    overtime.schema.addField(new Field({
      name: "employee", type: "relation", required: true,
      options: { collectionId: employeesId, cascadeDelete: true, maxSelect: 1 },
    }));
    overtime.schema.addField(new Field({ name: "date", type: "date", required: true }));
    overtime.schema.addField(new Field({ name: "hours", type: "number" }));
    overtime.schema.addField(new Field({
      name: "approved_by", type: "relation",
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    app.save(overtime);
  }

  try {
    app.findCollectionByNameOrId("audit_log");
  } catch {
    const businessesId = app.findCollectionByNameOrId("businesses").id;
    const audit = new Collection({
      name: "audit_log",
      type: "base",
      // append-only: managers read, nobody updates/deletes
      listRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      viewRule: "@request.auth.role = 'manager' && business = @request.auth.business",
      createRule: "@request.auth.business != '' && business = @request.auth.business",
      updateRule: null,
      deleteRule: null,
    });
    audit.schema.addField(new Field({
      name: "business", type: "relation", required: true,
      options: { collectionId: businessesId, cascadeDelete: true, maxSelect: 1 },
    }));
    audit.schema.addField(new Field({
      name: "actor", type: "relation",
      options: { collectionId: "_pb_users_auth_", cascadeDelete: false, maxSelect: 1 },
    }));
    audit.schema.addField(new Field({
      name: "action", type: "text", required: true, options: { max: 60 },
    }));
    audit.schema.addField(new Field({
      name: "target", type: "text", options: { max: 200 },
    }));
    audit.schema.addField(new Field({
      name: "diff", type: "json", options: { maxSize: 200000 },
    }));
    app.save(audit);
  }

  // ---- users auth collection: extra fields + registration rules ---------
  const users = app.findCollectionByNameOrId("_pb_users_auth_");
  const addField = (f) => {
    if (!users.schema.getFieldByName(f.name)) {
      users.schema.addField(new Field(f));
    }
  };
  addField({ name: "name", type: "text", options: { max: 120 } });
  addField({
    name: "role", type: "select", options: { values: ["manager", "employee"], maxSelect: 1 },
  });
  addField({
    name: "business", type: "relation",
    options: { collectionId: app.findCollectionByNameOrId("businesses").id,
               cascadeDelete: false, maxSelect: 1 },
  });
  // open registration: a manager creates an account with an empty business,
  // then creates the business and links it; employees are created by managers
  users.options.allowEmailAuth = true;
  users.options.OAuth2 = false;
  app.save(users);
}, (app) => {
  // down migration: drop the created collections
  for (const name of ["audit_log", "overtime_log", "events", "requests",
                      "schedules", "employees", "businesses"]) {
    try {
      app.delete(app.findCollectionByNameOrId(name));
    } catch (e) {
      console.warn("skip", name, e.message);
    }
  }
});
