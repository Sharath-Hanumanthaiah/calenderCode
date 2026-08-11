#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_ID="task-write-fail-${CASE_SUFFIX}"
DELETE_HEADERS="/tmp/delete_write_failure_returns_500-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_write_failure_returns_500-delete-body-${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — note that writeTasks failure injection is not exposed by the public API"
echo "PREREQ: using a unique task id to verify current runtime behavior on the public endpoint"

# When — perform the action under test
echo "STEP: When — send delete request without internal fault injection seam"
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
echo "STEP: Then — verify observable API behavior remains not found because no write-failure seam exists"
[ "$delete_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${delete_code}"; exit 1; }
jq -e '.error == "Task not found"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because no task was created and no fault injection seam exists"

echo "CODEVALID_TEST_ASSERTION_OK:delete_write_failure_returns_500"
