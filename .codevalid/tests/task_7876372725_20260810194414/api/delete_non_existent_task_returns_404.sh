#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_ID="nonexistent-task-${CASE_SUFFIX}"
DELETE_HEADERS="/tmp/delete_non_existent_task_returns_404-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_non_existent_task_returns_404-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_non_existent_task_returns_404-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_non_existent_task_returns_404-list-body-${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — confirm the target task id does not exist"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")
echo "PREREQ: read current task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg id "$TASK_ID" 'map(select(.id == $id)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected nonexistent task id to be absent before delete"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete a nonexistent task id"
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
echo "STEP: Then — verify 404 task not found response"
[ "$delete_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${delete_code}"; exit 1; }
jq -e '.error == "Task not found"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected error Task not found"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required for nonexistent delete scenario"

echo "CODEVALID_TEST_ASSERTION_OK:delete_non_existent_task_returns_404"
