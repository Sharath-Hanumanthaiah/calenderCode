#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="recurring-series-delete-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_recurring_series_success-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_recurring_series_success-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_recurring_series_success-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_recurring_series_success-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_recurring_series_success-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_recurring_series_success-list-body-${CASE_SUFFIX}.json"
FIRST_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring task series with at least three occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"series delete case","start_date":"2026-08-10","due_date":"2026-08-11","priority":"high","remarks":"delete entire series","recurrence":{"frequency":"weekly","interval":1,"count":3}}' "$SERIES_TITLE")
echo "PREREQ: create recurring series via POST /api/v1/tasks"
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
jq -e 'type == "array" and length == 3' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring create to return array of 3 tasks"; exit 1; }
FIRST_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$FIRST_ID" != "null" ] && [ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the entire recurring series with scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify all occurrences in the series are deleted"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Recurring series deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series delete success message"; exit 1; }
jq -e '.deletedCount == 3' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount to equal 3"; exit 1; }
jq -e --arg gid "$GROUP_ID" '.deletedTasks | type == "array" and length == 3 and all(.[]; .recurrence_group_id == $gid)' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTasks to contain only group members"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after series deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected no tasks with recurrence group id to remain"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no additional cleanup required because the series was deleted in test"

echo "CODEVALID_TEST_ASSERTION_OK:delete_recurring_series_success"
