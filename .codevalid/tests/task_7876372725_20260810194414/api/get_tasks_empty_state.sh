#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
LIST_HEADERS_FILE="/tmp/get_tasks_empty_state_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_empty_state_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — no test-specific tasks are created for this case"
echo "PREREQ: using a unique suffix ${CASE_SUFFIX} so this case does not depend on prior state"

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' \
  -H 'Accept: application/json' \
  "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert the endpoint returns a JSON array"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -Eq '^\[' "$LIST_RESPONSE_FILE" || { echo "ASSERTION_FAILED: expected response body to start with JSON array"; exit 1; }

echo "STEP: Cleanup — no cleanup required because Given created no state"
echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_empty_state"
