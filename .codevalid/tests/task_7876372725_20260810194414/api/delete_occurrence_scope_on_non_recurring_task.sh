#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="non-recurring-occurrence-scope-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_occurrence_scope_on_non_recurring_task-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_occurrence_scope_on_non_recurring_task-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_occurrence_scope_on_non_recurring_task-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_occurrence_scope_on_non_recurring_task-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_occurrence_scope_on_non_recurring_task-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_occurrence_scope_on_non_recurring_task-list-body-${CASE_SUFFIX}.json"
TASK_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a standalone non-recurring task"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"non recurring task with occurrence scope delete","start_date":"2026-08-10","due_date":"2026-08-11","priority":"low","remarks":"occurrence scope should still delete"}' "$TASK_TITLE")
echo "PREREQ: create non-recurring task via POST /api/v1/tasks"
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
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }
jq -e '.recurrence_group_id == null' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected non-recurring task recurrence_group_id to be null"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the non-recurring task with scope=occurrence"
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
echo "STEP: Then — verify the single non-recurring task is deleted"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Task deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected standard task deleted message"; exit 1; }
jq -e --arg id "$TASK_ID" '.deletedTask.id == $id' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTask.id to match created task"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg id "$TASK_ID" 'map(select(.id == $id)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deleted task to be absent after delete"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no additional cleanup required because task was deleted in test"

echo "CODEVALID_TEST_ASSERTION_OK:delete_occurrence_scope_on_non_recurring_task"
