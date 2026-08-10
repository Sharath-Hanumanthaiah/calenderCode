#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="reject_task_with_invalid_recurrence_input"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a task creation request with invalid recurrence configuration"
echo "PREREQ: creating request payload with unsupported recurrence frequency"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Bad recurrence task ${CASE_SUFFIX}",
  "start_date": "2024-02-01",
  "due_date": "2024-02-05",
  "recurrence": {
    "frequency": "invalid_freq"
  }
}
EOF

echo "STEP: When — submit the invalid recurrence request"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify recurrence input validation rejects the request"
[ "$create_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${create_code}"; exit 1; }
grep -F '"error":' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected validation error field in response"; exit 1; }
if grep -F '"error":"Recurring tasks require both start_date and due_date"' "$RESP_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: expected invalid recurrence validation error, not missing dates error"
  exit 1
fi

echo "PREREQ: verifying no task with the unique title was created"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from task list got ${list_code}"; exit 1; }
if grep -F '"task_title":"Bad recurrence task '"$CASE_SUFFIX" "$LIST_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: invalid recurrence task should not be present in task list"
  exit 1
fi

echo "STEP: Cleanup — no cleanup required for rejected request"
echo "CODEVALID_TEST_ASSERTION_OK:reject_task_with_invalid_recurrence_input"
