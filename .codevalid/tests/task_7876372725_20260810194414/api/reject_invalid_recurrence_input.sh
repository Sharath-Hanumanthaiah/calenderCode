#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="reject_invalid_recurrence_input"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a task creation request with invalid recurrence input"
echo "PREREQ: creating recurrence payload with unsupported frequency and negative interval"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Bad recurrence ${CASE_SUFFIX}",
  "start_date": "2024-01-15",
  "due_date": "2024-01-15",
  "recurrence": {
    "frequency": "invalid_freq",
    "interval": -1
  }
}
EOF

echo "STEP: When — submit the invalid recurrence create request"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify validateRecurrenceInput rejects the payload"
[ "$create_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${create_code}"; exit 1; }
grep -F '"error":"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence validation error in response"; exit 1; }
if grep -F 'Recurring tasks require both start_date and due_date' "$RESP_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: expected recurrence validation failure before missing-date validation"
  exit 1
fi

echo "STEP: Cleanup — no cleanup required for rejected request"
echo "CODEVALID_TEST_ASSERTION_OK:reject_invalid_recurrence_input"
