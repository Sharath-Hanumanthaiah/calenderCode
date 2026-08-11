#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-series-case-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_recurring_series_scope_case_insensitive-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_recurring_series_scope_case_insensitive-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_recurring_series_scope_case_insensitive-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_recurring_series_scope_case_insensitive-delete-body-${CASE_SUFFIX}.json"
TASK_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring task series"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"case insensitive series delete","start_date":"2026-08-16","due_date":"2026-08-16","priority":"medium","remarks":"scope Series case test","recurrence":{"frequency":"daily","interval":1,"count":3}}' "$TASK_TITLE")
echo "PREREQ: creating recurring series via POST /api/v1/tasks"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY: $CREATE_BODY_JSON"
create_code=$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' \
  -X POST "$BASE_URL/api/v1/tasks" \
  -H 'Content-Type: application/json' \
  --data "$CREATE_BODY_JSON")
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
jq -e 'type == "array" and length == 3' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected three recurring tasks to be created"; exit 1; }
TASK_ID=$(jq -r '.[1].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected task id from series"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the recurring series using mixed-case scope parameter"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=Series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify mixed-case scope still triggers recurring series deletion"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Recurring series deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series deleted successfully message"; exit 1; }
jq -e '.deletedCount == 3' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount 3"; exit 1; }
jq -e --arg gid "$GROUP_ID" '(.deletedTasks | length == 3) and (all(.deletedTasks[]; .recurrence_group_id == $gid))' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTasks to all belong to the recurrence group"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no additional cleanup required because series was deleted in test"

echo "CODEVALID_TEST_ASSERTION_OK:delete_recurring_series_scope_case_insensitive"
