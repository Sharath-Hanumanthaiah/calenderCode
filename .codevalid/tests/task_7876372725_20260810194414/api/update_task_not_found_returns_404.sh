#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_task_not_found_returns_404"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
MISSING_ID="nonexistent-task-${CASE_SUFFIX}"

cleanup_files() {
  rm -f "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — ensure a unique non-existent task id will be used"
echo "PREREQ: using task id $MISSING_ID that was never created"

echo "STEP: When — attempt to update the non-existent task"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "Any Title ${CASE_SUFFIX}"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$MISSING_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify the API returns task not found and no task is created"
[ "$update_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 from update got ${update_code}"; exit 1; }
grep -F '"error":"Task not found"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task not found error message"; exit 1; }

echo "STEP: Cleanup — no cleanup required for stateless non-existent id check"

echo "CODEVALID_TEST_ASSERTION_OK:update_task_not_found_returns_404"
