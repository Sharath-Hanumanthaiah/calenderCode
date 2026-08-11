#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-structure-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_task_response_structure-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_task_response_structure-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_task_response_structure-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_task_response_structure-delete-body-${CASE_SUFFIX}.json"
TASK_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a task whose delete response structure can be asserted"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"response shape test","start_date":"2026-09-10","due_date":"2026-09-11","priority":"high","remarks":"validate delete response fields"}' "$TASK_TITLE")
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
echo "STEP: Then — verify successful single delete response structure"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e --arg id "$TASK_ID" '
  .message == "Task deleted successfully"
  and (.deletedTask | type == "object")
  and .deletedTask.id == $id
  and (.deletedTask | has("task_title"))
  and (.deletedTask | has("task_description"))
  and (.deletedTask | has("start_date"))
  and (.deletedTask | has("due_date"))
  and (.deletedTask | has("priority"))
  and (.deletedTask | has("remarks"))
  and (.deletedTask | has("recurrence_group_id"))
  and (.deletedTask | has("recurrence_index"))
  and (.deletedTask | has("recurrence_rule"))
  and (.deletedTask | has("is_recurrence_master"))
  and (.deletedTask | has("user_id"))
' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected delete response structure with message and deletedTask fields"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because task was deleted"

echo "CODEVALID_TEST_ASSERTION_OK:delete_task_response_structure"
