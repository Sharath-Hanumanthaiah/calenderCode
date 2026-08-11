#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
LIST_HEADERS="/tmp/get_tasks_empty_when_no_tasks_for_user_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/get_tasks_empty_when_no_tasks_for_user_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$LIST_HEADERS" "$LIST_RESPONSE"
}
trap cleanup_files EXIT

echo "STEP: Given — rely on fresh environment where demo user has no tasks"
echo "PREREQ: no setup requests are issued for this empty-state check"

echo "STEP: When — retrieve task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert response is an empty array"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
body_compact=$(tr -d '[:space:]' < "$LIST_RESPONSE")
[ "$body_compact" = "[]" ] || { echo "ASSERTION_FAILED: expected empty array [] got ${body_compact}"; exit 1; }

echo "STEP: Cleanup — no cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_empty_when_no_tasks_for_user"
