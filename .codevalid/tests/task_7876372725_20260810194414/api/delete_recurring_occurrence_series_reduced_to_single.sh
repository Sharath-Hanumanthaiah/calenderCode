#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-occurrence-single-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_recurring_occurrence_series_reduced_to_single-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_recurring_occurrence_series_reduced_to_single-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_recurring_occurrence_series_reduced_to_single-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_recurring_occurrence_series_reduced_to_single-delete-body-${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/delete_recurring_occurrence_series_reduced_to_single-get-headers-${CASE_SUFFIX}.txt"
GET_BODY="/tmp/delete_recurring_occurrence_series_reduced_to_single-get-body-${CASE_SUFFIX}.json"
FIRST_ID=""
SECOND_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series with exactly two occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"reduce series to single case","start_date":"2026-08-10","due_date":"2026-08-10","priority":"medium","remarks":"delete one of two occurrences","recurrence":{"frequency":"daily","interval":1,"count":2}}' "$TASK_TITLE")
echo "PREREQ: creating two-occurrence recurring series via POST /api/v1/tasks"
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
jq -e 'type == "array" and length == 2' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected exactly two recurring tasks to be created"; exit 1; }
FIRST_ID=$(jq -r '.[0].id' "$CREATE_BODY")
SECOND_ID=$(jq -r '.[1].id' "$CREATE_BODY")
[ "$FIRST_ID" != "null" ] && [ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first task id"; exit 1; }
[ "$SECOND_ID" != "null" ] && [ -n "$SECOND_ID" ] || { echo "ASSERTION_FAILED: expected second task id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete one occurrence with scope=occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify the remaining task has recurrence metadata cleared"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Task deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task deleted successfully message"; exit 1; }
jq -e --arg id "$FIRST_ID" '.deletedTask.id == $id' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTask.id to match deleted occurrence"; exit 1; }
get_code=$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks/$SECOND_ID")
echo "PREREQ: fetch the single remaining task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from get got ${get_code}"; exit 1; }
jq -e '.recurrence_group_id == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id to be cleared"; exit 1; }
jq -e '.recurrence_index == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index to be cleared"; exit 1; }
jq -e '.recurrence_rule == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_rule to be cleared"; exit 1; }
jq -e '.is_recurrence_master == false' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_recurrence_master to be false"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — delete the remaining standalone task"
cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$SECOND_ID") || cleanup_code="000"
[ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ] || { echo "ASSERTION_FAILED: cleanup delete returned unexpected HTTP ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:delete_recurring_occurrence_series_reduced_to_single"
