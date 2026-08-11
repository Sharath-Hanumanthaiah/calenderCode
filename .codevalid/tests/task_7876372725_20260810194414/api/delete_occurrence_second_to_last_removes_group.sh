#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-second-to-last-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_occurrence_second_to_last_removes_group-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_occurrence_second_to_last_removes_group-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_occurrence_second_to_last_removes_group-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_occurrence_second_to_last_removes_group-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_occurrence_second_to_last_removes_group-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_occurrence_second_to_last_removes_group-list-body-${CASE_SUFFIX}.json"
TASK_ID=""
REMAINING_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series with exactly two occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"two occurrence series","start_date":"2026-08-25","due_date":"2026-08-25","priority":"medium","remarks":"leave one task after delete","recurrence":{"frequency":"daily","interval":1,"count":2}}' "$TASK_TITLE")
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
jq -e 'type == "array" and length == 2' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected two created occurrences"; exit 1; }
TASK_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected first task id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete one occurrence so one task remains"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify remaining task has recurrence metadata cleared"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after deleting one of two occurrences"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected no remaining task to keep old recurrence_group_id"; exit 1; }
REMAINING_ID=$(jq -r --arg deleted_id "$TASK_ID" --arg prefix "$TASK_TITLE" 'map(select(.id != $deleted_id and .task_title == $prefix)) | .[0].id // empty' "$LIST_BODY")
[ -n "$REMAINING_ID" ] || { echo "ASSERTION_FAILED: expected one remaining task from the original series"; exit 1; }
jq -e --arg id "$REMAINING_ID" 'map(select(.id == $id and .recurrence_group_id == null and .recurrence_index == null and .recurrence_rule == null and .is_recurrence_master == false)) | length == 1' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remaining task recurrence metadata to be cleared"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — delete the remaining task"
cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$REMAINING_ID") || cleanup_code="000"
[ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ] || { echo "ASSERTION_FAILED: cleanup delete returned unexpected HTTP ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:delete_occurrence_second_to_last_removes_group"
