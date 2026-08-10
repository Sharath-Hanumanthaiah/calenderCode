#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-series-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_recurring_series_success-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_recurring_series_success-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_recurring_series_success-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_recurring_series_success-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_recurring_series_success-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_recurring_series_success-list-body-${CASE_SUFFIX}.json"
TASK_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring task series"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"series delete case","start_date":"2026-08-10","due_date":"2026-08-10","priority":"medium","remarks":"delete full series","recurrence":{"frequency":"daily","interval":1,"count":5}}' "$TASK_TITLE")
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
jq -e 'type == "array" and length > 1' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring create response array with multiple tasks"; exit 1; }
TASK_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the entire recurring series with scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify entire series is deleted"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Recurring series deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series deleted message"; exit 1; }
jq -e '.deletedCount == 5' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount 5"; exit 1; }
jq -e --arg gid "$GROUP_ID" '(.deletedTasks | length == 5) and (all(.deletedTasks[]; .recurrence_group_id == $gid))' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected five deleted tasks from same recurrence group"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after series deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected no remaining tasks for deleted recurrence group"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no additional cleanup required because series was deleted in test"
if [ -n "$TASK_ID" ]; then
  cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series") || cleanup_code="000"
  if [ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ]; then
    :
  else
    echo "ASSERTION_FAILED: cleanup delete returned unexpected HTTP ${cleanup_code}"
    exit 1
  fi
fi

echo "CODEVALID_TEST_ASSERTION_OK:delete_recurring_series_success"
