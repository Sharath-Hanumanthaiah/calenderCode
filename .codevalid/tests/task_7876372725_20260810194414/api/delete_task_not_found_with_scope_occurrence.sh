#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_ID="nonexistent-occ-${CASE_SUFFIX}"
DELETE_HEADERS="/tmp/delete_task_not_found_with_scope_occurrence-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_task_not_found_with_scope_occurrence-delete-body-${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — choose an occurrence task id that does not exist"
echo "PREREQ: using a unique nonexistent id for this test run"

# When — perform the action under test
echo "STEP: When — delete nonexistent task with scope=occurrence"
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
echo "STEP: Then — verify not found takes precedence over occurrence scope"
[ "$delete_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${delete_code}"; exit 1; }
jq -e '.error == "Task not found"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required"

echo "CODEVALID_TEST_ASSERTION_OK:delete_task_not_found_with_scope_occurrence"
