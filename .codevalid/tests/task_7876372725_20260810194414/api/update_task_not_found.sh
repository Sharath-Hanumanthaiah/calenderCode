#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_task_not_found"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — ensure a unique non-existent task id is selected"
echo "PREREQ: using an id that is not created during this test run"
TASK_ID="nonexistent-task-${CASE_SUFFIX}"

echo "STEP: When — attempt to update a task that does not exist"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Should Not Exist ${CASE_SUFFIX}",
  "remarks": "No task should match this id"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ_BODY"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify the API returns task not found"
[ "$update_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${update_code}"; exit 1; }
grep -F '"error":"Task not found"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task not found error body"; exit 1; }

echo "STEP: Cleanup — no state to clean up"
echo "CODEVALID_TEST_ASSERTION_OK:update_task_not_found"
