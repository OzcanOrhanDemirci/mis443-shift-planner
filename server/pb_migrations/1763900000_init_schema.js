/// <reference path="../pb_data/types.d.ts" />
// Schema and access rules for the shift planner (PocketBase v0.40).
//
// Every collection is scoped to the caller's business:
//   business = @request.auth.business
// Managers write; employees read what concerns them. The users rules are
// the registration flow, with no server-side code:
//   1. a guest signs up as a manager with an empty business;
//   2. that manager creates a business with owner = self;
//   3. the manager sets their own business, only to one they own;
//   4. the manager creates employee accounts inside that business.
// Nobody can change their own role, and a user's business changes only
// through step 3. server/tests/test_access.py checks every rule.

const SCOPE = '@request.auth.business != "" && business = @request.auth.business'
const MANAGER = '@request.auth.role = "manager" && ' + SCOPE
// a linked employee user; guards against matching empty relations
const EMPLOYEE_SELF = '@request.auth.role = "employee" && @request.auth.employee != ""'

// "the request leaves this field as it is" (not sent, or sent unchanged)
function same(field) {
  return '@request.body.' + field + ':changed = false'
}

function stamps() {
  return [
    ({ type: "autodate", name: "created", onCreate: true, onUpdate: false }),
    ({ type: "autodate", name: "updated", onCreate: true, onUpdate: true }),
  ]
}

function businessField(businessesId) {
  return ({
    type: "relation", name: "business", required: true, maxSelect: 1,
    collectionId: businessesId, cascadeDelete: true,
  })
}

migrate((app) => {
  const users = app.findCollectionByNameOrId("users")

  // ---- businesses ------------------------------------------------------
  const businesses = new Collection({
    type: "base",
    name: "businesses",
    listRule: '@request.auth.id != "" && (id = @request.auth.business || owner = @request.auth.id)',
    viewRule: '@request.auth.id != "" && (id = @request.auth.business || owner = @request.auth.id)',
    // a manager without a business creates one they own
    createRule: '@request.auth.role = "manager" && @request.auth.business = "" && owner = @request.auth.id',
    updateRule: '@request.auth.role = "manager" && id = @request.auth.business && ' + same("owner"),
    deleteRule: null,
    fields: [
      ({ type: "text", name: "name", required: true, max: 120 }),
      ({
        type: "relation", name: "owner", required: true, maxSelect: 1,
        collectionId: users.id, cascadeDelete: false,
      }),
      ({ type: "json", name: "settings", maxSize: 500000 }),
      ...stamps(),
    ],
  })
  app.save(businesses)

  // ---- employees -------------------------------------------------------
  const employees = new Collection({
    type: "base",
    name: "employees",
    listRule: SCOPE,
    viewRule: SCOPE,
    createRule: MANAGER,
    updateRule: MANAGER + ' && ' + same("business"),
    deleteRule: MANAGER,
    fields: [
      businessField(businesses.id),
      ({ type: "text", name: "display_name", required: true, max: 80 }),
      ({ type: "text", name: "role", max: 40 }),
      ({ type: "json", name: "positions", maxSize: 4000 }),
      ({ type: "text", name: "primary", max: 40 }),
      ({ type: "number", name: "experience", min: 1, max: 3, onlyInt: true }),
      ({ type: "bool", name: "is_key" }),
      ({ type: "bool", name: "planned" }),
      ({ type: "json", name: "tags", maxSize: 4000 }),
      ({ type: "bool", name: "active" }),
      ...stamps(),
    ],
    indexes: ["CREATE INDEX idx_employees_business ON employees (business)"],
  })
  app.save(employees)

  // ---- users (built-in auth collection) --------------------------------
  users.fields.add(new SelectField({
    name: "role", required: true, maxSelect: 1, values: ["manager", "employee"],
  }))
  users.fields.add(new RelationField({
    name: "business", maxSelect: 1, collectionId: businesses.id, cascadeDelete: false,
  }))
  users.fields.add(new RelationField({
    name: "employee", maxSelect: 1, collectionId: employees.id, cascadeDelete: false,
  }))
  users.listRule = 'id = @request.auth.id || (' + SCOPE + ')'
  users.viewRule = users.listRule
  users.createRule = [
    // public sign-up: always a manager, never inside a business
    '(@request.auth.id = "" && @request.body.role = "manager"',
    ' && @request.body.business = "" && @request.body.employee = "")',
    // a manager opens employee accounts in their own business
    ' || (@request.auth.role = "manager" && @request.auth.business != ""',
    ' && @request.body.role = "employee" && @request.body.business = @request.auth.business',
    ' && (@request.body.employee = "" || @request.body.employee.business = @request.auth.business))',
  ].join("")
  users.updateRule = [
    '@request.auth.id != "" && ' + same("role") + ' && (',
    // self: business only to one the manager owns; the employee link is the manager's
    '(id = @request.auth.id && ' + same("employee"),
    ' && (' + same("business"),
    ' || (role = "manager" && @request.body.business.owner = @request.auth.id)))',
    // a manager edits the employee accounts of their own business
    ' || (id != @request.auth.id && role = "employee" && ' + MANAGER,
    ' && ' + same("business"),
    ' && (' + same("employee") + ' || @request.body.employee = ""',
    ' || @request.body.employee.business = @request.auth.business)))',
  ].join("")
  users.deleteRule = 'role = "employee" && ' + MANAGER
  // lets the manager reset an employee's password without the old one
  users.manageRule = 'role = "employee" && ' + MANAGER
  app.save(users)

  // ---- schedules -------------------------------------------------------
  const schedules = new Collection({
    type: "base",
    name: "schedules",
    listRule: SCOPE + ' && (@request.auth.role = "manager" || status = "published")',
    viewRule: SCOPE + ' && (@request.auth.role = "manager" || status = "published")',
    createRule: MANAGER + ' && created_by = @request.auth.id',
    updateRule: MANAGER + ' && ' + same("business"),
    deleteRule: MANAGER,
    fields: [
      businessField(businesses.id),
      ({ type: "date", name: "week_start", required: true }),
      ({ type: "select", name: "status", required: true, maxSelect: 1, values: ["draft", "published"] }),
      ({ type: "number", name: "version", min: 0, onlyInt: true }),
      ({ type: "json", name: "plan", maxSize: 500000 }),
      ({ type: "json", name: "evaluation", maxSize: 200000 }),
      ({ type: "json", name: "violations", maxSize: 200000 }),
      ({ type: "json", name: "solver_info", maxSize: 20000 }),
      ({ type: "relation", name: "created_by", maxSelect: 1, collectionId: users.id }),
      ...stamps(),
    ],
    indexes: [
      "CREATE UNIQUE INDEX idx_schedules_version ON schedules (business, week_start, version)",
    ],
  })
  app.save(schedules)

  // ---- requests --------------------------------------------------------
  const PROTECTED = ["business", "employee", "counterpart", "raw_text", "source",
    "parsed", "validation", "explanation", "decided_by", "decided_at"]
  const requests = new Collection({
    type: "base",
    name: "requests",
    listRule: SCOPE + ' && (@request.auth.role = "manager" || (' + EMPLOYEE_SELF +
      ' && (employee = @request.auth.employee || counterpart = @request.auth.employee)))',
    viewRule: SCOPE + ' && (@request.auth.role = "manager" || (' + EMPLOYEE_SELF +
      ' && (employee = @request.auth.employee || counterpart = @request.auth.employee)))',
    createRule: SCOPE +
      ' && employee.business = business && (counterpart = "" || counterpart.business = business)' +
      ' && (@request.auth.role = "manager" || (' + EMPLOYEE_SELF +
      ' && employee = @request.auth.employee && counterpart != @request.auth.employee' +
      ' && (status = "pending" || status = "needs_clarification")' +
      ' && decided_by = "" && decided_at = ""))',
    updateRule: SCOPE + ' && (' +
      // the manager decides and signs the decision
      '(@request.auth.role = "manager" && ' + same("business") +
      ' && (' + same("employee") + ' || @request.body.employee.business = business)' +
      ' && (' + same("counterpart") + ' || @request.body.counterpart = ""' +
      ' || @request.body.counterpart.business = business)' +
      ' && ((@request.body.status != "approved" && @request.body.status != "rejected")' +
      ' || @request.body.decided_by = @request.auth.id))' +
      // the swap counterpart only accepts a pending request addressed to them
      ' || (' + EMPLOYEE_SELF + ' && counterpart = @request.auth.employee && status = "pending"' +
      ' && @request.body.status = "counterpart_accepted"' +
      PROTECTED.map((f) => ' && ' + same(f)).join("") +
      '))',
    deleteRule: MANAGER,
    fields: [
      businessField(businesses.id),
      ({ type: "relation", name: "employee", required: true, maxSelect: 1, collectionId: employees.id, cascadeDelete: true }),
      ({ type: "relation", name: "counterpart", maxSelect: 1, collectionId: employees.id, cascadeDelete: false }),
      ({ type: "text", name: "raw_text", max: 1000 }),
      ({ type: "select", name: "source", maxSelect: 1, values: ["app", "share", "manager"] }),
      ({ type: "json", name: "parsed", maxSize: 20000 }),
      ({
        type: "select", name: "status", required: true, maxSelect: 1,
        values: ["pending", "counterpart_accepted", "approved", "rejected", "needs_clarification"],
      }),
      ({ type: "json", name: "validation", maxSize: 200000 }),
      ({ type: "text", name: "explanation", max: 4000 }),
      ({ type: "relation", name: "decided_by", maxSelect: 1, collectionId: users.id }),
      ({ type: "date", name: "decided_at" }),
      ...stamps(),
    ],
    indexes: ["CREATE INDEX idx_requests_business ON requests (business, status)"],
  })
  app.save(requests)

  // ---- events (night events) -------------------------------------------
  const events = new Collection({
    type: "base",
    name: "events",
    listRule: SCOPE,
    viewRule: SCOPE,
    createRule: MANAGER,
    updateRule: MANAGER + ' && ' + same("business"),
    deleteRule: MANAGER,
    fields: [
      businessField(businesses.id),
      ({ type: "date", name: "date", required: true }),
      ({ type: "number", name: "staff_needed", min: 0, max: 100, onlyInt: true }),
      ({ type: "text", name: "note", max: 500 }),
      ...stamps(),
    ],
  })
  app.save(events)

  // ---- overtime_log (overtime entered by hand) -------------------------
  const overtime = new Collection({
    type: "base",
    name: "overtime_log",
    listRule: SCOPE + ' && (@request.auth.role = "manager" || (' + EMPLOYEE_SELF +
      ' && employee = @request.auth.employee))',
    viewRule: SCOPE + ' && (@request.auth.role = "manager" || (' + EMPLOYEE_SELF +
      ' && employee = @request.auth.employee))',
    createRule: MANAGER + ' && employee.business = business && approved_by = @request.auth.id',
    updateRule: MANAGER + ' && ' + same("business") +
      ' && (' + same("employee") + ' || @request.body.employee.business = business)',
    deleteRule: MANAGER,
    fields: [
      businessField(businesses.id),
      ({ type: "relation", name: "employee", required: true, maxSelect: 1, collectionId: employees.id, cascadeDelete: true }),
      ({ type: "date", name: "date", required: true }),
      ({ type: "number", name: "hours", required: true, min: 0, max: 24 }),
      ({ type: "relation", name: "approved_by", maxSelect: 1, collectionId: users.id }),
      ...stamps(),
    ],
  })
  app.save(overtime)

  // ---- audit_log (append-only) -----------------------------------------
  const audit = new Collection({
    type: "base",
    name: "audit_log",
    listRule: MANAGER,
    viewRule: MANAGER,
    createRule: SCOPE + ' && actor = @request.auth.id',
    updateRule: null,
    deleteRule: null,
    fields: [
      businessField(businesses.id),
      ({ type: "relation", name: "actor", required: true, maxSelect: 1, collectionId: users.id }),
      ({ type: "text", name: "action", required: true, max: 60 }),
      ({ type: "text", name: "target", max: 200 }),
      ({ type: "json", name: "diff", maxSize: 200000 }),
      ...stamps(),
    ],
    indexes: ["CREATE INDEX idx_audit_business ON audit_log (business, created)"],
  })
  app.save(audit)
}, (app) => {
  for (const name of ["audit_log", "overtime_log", "events", "requests", "schedules"]) {
    app.delete(app.findCollectionByNameOrId(name))
  }
  const users = app.findCollectionByNameOrId("users")
  for (const name of ["role", "business", "employee"]) {
    users.fields.removeByName(name)
  }
  users.listRule = "id = @request.auth.id"
  users.viewRule = "id = @request.auth.id"
  users.createRule = ""
  users.updateRule = "id = @request.auth.id"
  users.deleteRule = "id = @request.auth.id"
  users.manageRule = null
  app.save(users)
  app.delete(app.findCollectionByNameOrId("employees"))
  app.delete(app.findCollectionByNameOrId("businesses"))
})
