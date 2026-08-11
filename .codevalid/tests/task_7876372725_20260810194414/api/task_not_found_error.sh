#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="task_not_found_error"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY"
}
trap cleanup_files EXIT

NONEXISTENT_ID="nonexistent-task-${CASE_SUFFIX}"

echo "STEP: Given — prepare an update payload for a non-existent task id"
echo "PREREQ: creating request payload for a task id that does not exist"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Any Title ${CASE_SUFFIX}"
}
EOF

echo "STEP: When — send PUT request for a task that does not exist"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
update_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$NONEXISTENT_ID" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify the API returns a not-found error"
[ "$update_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${update_code}"; exit 1; }
grep -F '"error":"Task not found"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error body"; exit 1; }

echo "STEP: Cleanup — no cleanup required for missing task"
echo "CODEVALID_TEST_ASSERTION_OK:task_not_found_error"
