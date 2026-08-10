#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="recurring_update_series_with_only_due_date"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
GROUP_ID_FILE="/tmp/${TEST_ID}_group_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE" "$GROUP_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring series with future due dates"
echo "PREREQ: creating a weekly recurring series to shift due_date across the series"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Due Shift ${CASE_SUFFIX}",
  "start_date": "2024-10-01",
  "due_date": "2024-10-03",
  "recurrence": {
    "frequency": "weekly",
    "interval": 1,
    "count": 3
  }
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_REQ_BODY"
create_code="$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$CREATE_REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from create got ${create_code}"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
grep -o '"recurrence_group_id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"recurrence_group_id":"//; s/"$//' > "$GROUP_ID_FILE"
GROUP_ID="$(cat "$GROUP_ID_FILE")"
[ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

echo "STEP: When — update the recurring series with only due_date provided"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "due_date": "2024-10-05"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ_BODY"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series" -H 'Content-Type: application/json' --data @"$UPDATE_REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify due_date shifts for all future occurrences while start_date stays unchanged"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"message":"Recurring series updated successfully"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected series update success message"; exit 1; }
grep -F '"updatedCount":3' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updatedCount 3"; exit 1; }
grep -F '"start_date":"2024-10-01"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first occurrence start_date unchanged"; exit 1; }
grep -F '"start_date":"2024-10-08"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence start_date unchanged"; exit 1; }
grep -F '"start_date":"2024-10-15"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected third occurrence start_date unchanged"; exit 1; }
grep -F '"due_date":"2024-10-05"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first occurrence due_date shifted to 2024-10-05"; exit 1; }
grep -F '"due_date":"2024-10-12"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence due_date shifted to 2024-10-12"; exit 1; }
grep -F '"due_date":"2024-10-19"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected third occurrence due_date shifted to 2024-10-19"; exit 1; }
grep -F "\"recurrence_group_id\":\"$GROUP_ID\"" "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence group id preserved"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup series delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:recurring_update_series_with_only_due_date"
