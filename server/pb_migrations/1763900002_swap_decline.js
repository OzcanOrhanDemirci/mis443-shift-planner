/// <reference path="../pb_data/types.d.ts" />
// The swap counterpart can decline.
//
// Until now the counterpart of a swap request could only accept it
// (pending -> counterpart_accepted). This adds the status
// `counterpart_declined`:
// - the counterpart moves a `pending` request addressed to them to
//   `counterpart_accepted` or `counterpart_declined` and changes nothing else;
// - a declined request is closed for approval: a manager may still edit its
//   other fields, reject it (signed, as any decision) or delete it, but may
//   not move its status anywhere except `rejected`. Without that last part a
//   manager could reopen it as `pending` and approve it in a second call.
// The requester sees the new status through the unchanged read rules.
// server/tests/test_access.py checks all of it.

const SCOPE = '@request.auth.business != "" && business = @request.auth.business'
const EMPLOYEE_SELF = '@request.auth.role = "employee" && @request.auth.employee != ""'
const PROTECTED = ["business", "employee", "counterpart", "raw_text", "source",
  "parsed", "validation", "explanation", "decided_by", "decided_at"]
const OLD_STATUSES = ["pending", "counterpart_accepted", "approved", "rejected", "needs_clarification"]

// "the request leaves this field as it is" (not sent, or sent unchanged)
function same(field) {
  return '@request.body.' + field + ':changed = false'
}

function updateRule(withDecline) {
  return SCOPE + ' && (' +
    // the manager decides and signs the decision
    '(@request.auth.role = "manager" && ' + same("business") +
    ' && (' + same("employee") + ' || @request.body.employee.business = business)' +
    ' && (' + same("counterpart") + ' || @request.body.counterpart = ""' +
    ' || @request.body.counterpart.business = business)' +
    ' && ((@request.body.status != "approved" && @request.body.status != "rejected")' +
    ' || @request.body.decided_by = @request.auth.id)' +
    // a declined swap leaves that status only by being rejected
    (withDecline
      ? ' && (status != "counterpart_declined" || ' + same("status") +
        ' || @request.body.status = "rejected")'
      : '') +
    ')' +
    // the swap counterpart only answers a pending request addressed to them
    ' || (' + EMPLOYEE_SELF + ' && counterpart = @request.auth.employee && status = "pending"' +
    (withDecline
      ? ' && (@request.body.status = "counterpart_accepted"' +
        ' || @request.body.status = "counterpart_declined")'
      : ' && @request.body.status = "counterpart_accepted"') +
    PROTECTED.map((f) => ' && ' + same(f)).join("") +
    '))'
}

migrate((app) => {
  const requests = app.findCollectionByNameOrId("requests")
  requests.fields.getByName("status").values = [...OLD_STATUSES, "counterpart_declined"]
  requests.updateRule = updateRule(true)
  app.save(requests)
}, (app) => {
  // the status goes away; a declined swap is closest to a rejected one
  app.db().newQuery(
    "UPDATE requests SET status = 'rejected' WHERE status = 'counterpart_declined'").execute()
  const requests = app.findCollectionByNameOrId("requests")
  requests.fields.getByName("status").values = OLD_STATUSES
  requests.updateRule = updateRule(false)
  app.save(requests)
})
