#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_task_with_invalid_recurrence_input_rejected"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a task payload with invalid recurrence input"
echo "PREREQ: creating invalid recurrence request payload for POST /api/v1/tasks"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Invalid Recurrence ${CASE_SUFFIX}",
  "start_date": "2024-01-15",
  "due_date": "2024-01-20",
  "recurrence": {
    "frequency": "invalid_frequency"
  }
}
EOF

echo "STEP: When — submit the task creation request with invalid recurrence"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify the API rejects the invalid recurrence input and nothing is created"
[ "$create_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${create_code}"; exit 1; }
grep -F '"error":' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence validation error in response body"; exit 1; }
if grep -F '"error":"Recurring tasks require both start_date and due_date"' "$RESP_BODY" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: expected invalid recurrence validation, got missing-dates error instead"
  exit 1
fi

echo "PREREQ: verifying the rejected task is absent from GET /api/v1/tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"task_title":"Invalid Recurrence ' "$LIST_BODY" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: invalid recurrence task unexpectedly present in task list"
  exit 1
fi

echo "STEP: Cleanup — no cleanup required for rejected create request"
echo "CODEVALID_TEST_ASSERTION_OK:create_task_with_invalid_recurrence_input_rejected"
