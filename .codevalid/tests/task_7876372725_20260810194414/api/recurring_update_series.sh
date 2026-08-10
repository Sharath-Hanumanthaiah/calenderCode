#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="recurring_update_series"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
GROUP_ID_FILE="/tmp/${TEST_ID}_group_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE" "$GROUP_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with future occurrences"
echo "PREREQ: creating a weekly recurring series to update as a whole"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Series Original ${CASE_SUFFIX}",
  "task_description": "Series desc ${CASE_SUFFIX}",
  "start_date": "2024-06-01",
  "due_date": "2024-06-03",
  "priority": "P2",
  "remarks": "Series remarks ${CASE_SUFFIX}",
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

echo "STEP: When — update the recurring series with scope=series"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Series Update ${CASE_SUFFIX}",
  "start_date": "2024-06-02"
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

echo "STEP: Then — verify the whole series update response and shifted future dates"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"message":"Recurring series updated successfully"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected series update success message"; exit 1; }
grep -F '"updatedCount":3' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updatedCount 3"; exit 1; }
grep -F '"task_title":"Series Update ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title propagated across series"; exit 1; }
grep -F '"start_date":"2024-06-02"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first occurrence shifted to 2024-06-02"; exit 1; }
grep -F '"start_date":"2024-06-09"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence shifted to 2024-06-09"; exit 1; }
grep -F '"start_date":"2024-06-16"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected third occurrence shifted to 2024-06-16"; exit 1; }
grep -F '"due_date":"2024-06-03"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date for first occurrence unchanged when only start_date is provided"; exit 1; }
grep -F '"due_date":"2024-06-10"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date for second occurrence unchanged"; exit 1; }
grep -F '"due_date":"2024-06-17"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date for third occurrence unchanged"; exit 1; }

echo "PREREQ: list tasks to confirm the series remains consistent in task views"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
grep -F "\"recurrence_group_id\":\"$GROUP_ID\"" "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence group in list response"; exit 1; }
grep -F '"task_title":"Series Update ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in list response"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:recurring_update_series"
