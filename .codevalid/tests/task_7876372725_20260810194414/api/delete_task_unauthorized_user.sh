#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_ID="task-other-${CASE_SUFFIX}"
DELETE_HEADERS="/tmp/delete_task_unauthorized_user-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_task_unauthorized_user-delete-body-${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/delete_task_unauthorized_user-get-headers-${CASE_SUFFIX}.txt"
GET_BODY="/tmp/delete_task_unauthorized_user-get-body-${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$DELETE_HEADERS" "$DELETE_BODY" "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — choose a task id that is not present for the demo user"
echo "PREREQ: verify demo user cannot read the target id"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code=$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 on demo-user read got ${get_code}"; exit 1; }
jq -e '.error == "Task not found"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found on read"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete a task id that does not belong to the demo user"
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
echo "STEP: Then — verify the API treats the other user's task as not found"
[ "$delete_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${delete_code}"; exit 1; }
jq -e '.error == "Task not found"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because no demo-user task was created"

echo "CODEVALID_TEST_ASSERTION_OK:delete_task_unauthorized_user"
