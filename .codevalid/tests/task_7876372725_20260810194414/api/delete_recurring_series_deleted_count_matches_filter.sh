#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-series-count-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_recurring_series_deleted_count_matches_filter-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_recurring_series_deleted_count_matches_filter-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_recurring_series_deleted_count_matches_filter-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_recurring_series_deleted_count_matches_filter-delete-body-${CASE_SUFFIX}.json"
TASK_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring task series with a known number of occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"deletedCount verification case","start_date":"2026-08-19","due_date":"2026-08-19","priority":"medium","remarks":"verify deletedCount matches deleted tasks length","recurrence":{"frequency":"daily","interval":1,"count":4}}' "$TASK_TITLE")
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
jq -e 'type == "array" and length == 4' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected four recurring tasks to be created"; exit 1; }
TASK_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the recurring series using scope=series"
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
echo "STEP: Then — verify deletedCount matches the number of deletedTasks returned"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Recurring series deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series deleted successfully message"; exit 1; }
jq -e '.deletedCount == 4' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount 4"; exit 1; }
jq -e '.deletedTasks | length == 4' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTasks length 4"; exit 1; }
jq -e '.deletedCount == (.deletedTasks | length)' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount to equal deletedTasks array length"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'all(.deletedTasks[]; .recurrence_group_id == $gid)' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected all deleted tasks to belong to the deleted recurrence group"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no additional cleanup required because series was deleted in test"

echo "CODEVALID_TEST_ASSERTION_OK:delete_recurring_series_deleted_count_matches_filter"
