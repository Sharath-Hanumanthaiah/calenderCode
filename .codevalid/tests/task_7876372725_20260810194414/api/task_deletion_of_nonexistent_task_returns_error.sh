#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
NONEXISTENT_ID="nonexistent-delete-${CASE_SUFFIX}"
DELETE_HEADERS="/tmp/task_deletion_of_nonexistent_task_returns_error_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/task_deletion_of_nonexistent_task_returns_error_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/task_deletion_of_nonexistent_task_returns_error_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/task_deletion_of_nonexistent_task_returns_error_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$DELETE_HEADERS" "$DELETE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a non-existent task id"
echo "PREREQ: using task id $NONEXISTENT_ID that should not exist"

echo "STEP: When — attempt deletion and retrieve task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$NONEXISTENT_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert delete returns 404 and list remains queryable"
[ "$delete_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${delete_code}"; exit 1; }
grep -F 'Task not found' "$DELETE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected Task not found error body"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }

echo "STEP: Cleanup — no cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:task_deletion_of_nonexistent_task_returns_error"
