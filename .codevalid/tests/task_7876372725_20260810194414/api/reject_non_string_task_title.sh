#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="reject_non_string_task_title"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare an invalid task creation request with numeric task_title"
echo "PREREQ: creating request payload with non-string task_title"
cat > "$REQ_BODY" <<EOF
{
  "task_title": 12345
}
EOF

echo "STEP: When — submit the invalid create request"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify the non-string title is rejected"
[ "$create_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${create_code}"; exit 1; }
grep -F '"error":"task_title is required"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_title is required error"; exit 1; }

echo "STEP: Cleanup — no cleanup required for rejected request"
echo "CODEVALID_TEST_ASSERTION_OK:reject_non_string_task_title"
