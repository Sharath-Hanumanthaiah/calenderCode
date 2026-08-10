#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="task_not_found"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a unique nonexistent task id"
echo "PREREQ: no task is created for this id"
TASK_ID="nonexistent-${CASE_SUFFIX}"

echo "STEP: When — attempt to update a task that does not exist"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Any ${CASE_SUFFIX}"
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
grep -F '"error":"Task not found"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error"; exit 1; }

echo "STEP: Cleanup — no cleanup required for stateless negative case"
echo "CODEVALID_TEST_ASSERTION_OK:task_not_found"
