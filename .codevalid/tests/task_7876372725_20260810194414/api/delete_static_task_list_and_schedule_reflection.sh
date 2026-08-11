#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-views-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_static_task_list_and_schedule_reflection-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_static_task_list_and_schedule_reflection-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_static_task_list_and_schedule_reflection-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_static_task_list_and_schedule_reflection-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_static_task_list_and_schedule_reflection-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_static_task_list_and_schedule_reflection-list-body-${CASE_SUFFIX}.json"
TASK_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a task that should appear in the task list representation"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"task list and schedule reflection","start_date":"2026-09-20","due_date":"2026-09-21","priority":"high","remarks":"delete reflection test"}' "$TASK_TITLE")
echo "PREREQ: creating standalone task via POST /api/v1/tasks"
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
TASK_ID=$(jq -r '.id' "$CREATE_BODY")
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify deletion is reflected in the task list representation"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg id "$TASK_ID" 'map(select(.id == $id)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deleted task to be absent from task list"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because task was deleted"

echo "CODEVALID_TEST_ASSERTION_OK:delete_static_task_list_and_schedule_reflection"
