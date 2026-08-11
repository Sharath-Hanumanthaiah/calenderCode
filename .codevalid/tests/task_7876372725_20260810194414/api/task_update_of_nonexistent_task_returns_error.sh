#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
NONEXISTENT_ID="nonexistent-update-${CASE_SUFFIX}"
UPDATE_BODY="/tmp/task_update_of_nonexistent_task_returns_error_update_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/task_update_of_nonexistent_task_returns_error_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE="/tmp/task_update_of_nonexistent_task_returns_error_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/task_update_of_nonexistent_task_returns_error_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/task_update_of_nonexistent_task_returns_error_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$UPDATE_BODY" "$UPDATE_HEADERS" "$UPDATE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a non-existent task id and update payload"
cat > "$UPDATE_BODY" <<EOF
{"task_title":"Missing Update ${CASE_SUFFIX}","start_date":"2025-02-01","due_date":"2025-02-02","remarks":"missing-update-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: using task id $NONEXISTENT_ID that should not exist"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY"

echo "STEP: When — attempt update and retrieve task list"
update_code=$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_RESPONSE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY" "$BASE_URL/api/v1/tasks/$NONEXISTENT_ID")
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_RESPONSE"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert update returns 404 and no changes are applied"
[ "$update_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${update_code}"; exit 1; }
grep -F 'Task not found' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected Task not found error body"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"task_title":"Missing Update '"$CASE_SUFFIX"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: nonexistent update payload should not appear in task list"
  exit 1
fi

echo "STEP: Cleanup — no cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:task_update_of_nonexistent_task_returns_error"
