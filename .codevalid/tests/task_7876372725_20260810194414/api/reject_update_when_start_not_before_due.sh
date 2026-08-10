#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="reject_update_when_start_not_before_due"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$GET_HEADERS" "$GET_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task with valid original dates"
echo "PREREQ: creating task whose invalid date update should be rejected"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Reject Bad Dates ${CASE_SUFFIX}",
  "start_date": "2024-03-01",
  "due_date": "2024-03-10",
  "priority": "P2",
  "remarks": "Original valid dates ${CASE_SUFFIX}"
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
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — attempt to update the task with a start_date after due_date"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "start_date": "2024-03-15",
  "due_date": "2024-03-05"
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

echo "STEP: Then — verify validation rejects the update and the original task remains unchanged"
[ "$update_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${update_code}"; exit 1; }
grep -F '"error":"Due date must be on or after the start date"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due-date validation error message"; exit 1; }

echo "PREREQ: fetch task by id to confirm the original dates were preserved"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from GET got ${get_code}"; exit 1; }
grep -F '"start_date":"2024-03-01"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected original start_date to remain 2024-03-01"; exit 1; }
grep -F '"due_date":"2024-03-10"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected original due_date to remain 2024-03-10"; exit 1; }

echo "STEP: Cleanup — delete the unchanged task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:reject_update_when_start_not_before_due"
