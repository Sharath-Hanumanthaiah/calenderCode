#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_by_id_success"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$GET_HEADERS" "$GET_BODY" "$CREATE_REQ_BODY" "$TASK_ID_FILE" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task with valid title, description, dates, priority, and remarks"
echo "PREREQ: creating a standalone task for the demo user via POST /api/v1/tasks"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Test Task ${CASE_SUFFIX}",
  "task_description": "Test Description ${CASE_SUFFIX}",
  "start_date": "2024-01-10",
  "due_date": "2024-01-15",
  "priority": "P1",
  "remarks": "Test remarks ${CASE_SUFFIX}"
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
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"task_title":"Test Task ' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task_title in response"; exit 1; }
grep -F '"task_description":"Test Description ' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task_description in response"; exit 1; }
grep -F '"start_date":"2024-01-10"' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created start_date in response"; exit 1; }
grep -F '"due_date":"2024-01-15"' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created due_date in response"; exit 1; }
grep -F '"priority":"P1"' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created priority in response"; exit 1; }
grep -F '"remarks":"Test remarks ' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created remarks in response"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — retrieve the created task by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the task is returned with all expected fields and matching values"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned id to match requested id"; exit 1; }
grep -F '"task_title":"Test Task ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_title in GET response"; exit 1; }
grep -F '"task_description":"Test Description ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description in GET response"; exit 1; }
grep -F '"start_date":"2024-01-10"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected start_date in GET response"; exit 1; }
grep -F '"due_date":"2024-01-15"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date in GET response"; exit 1; }
grep -F '"priority":"P1"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority in GET response"; exit 1; }
grep -F '"remarks":"Test remarks ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks in GET response"; exit 1; }
grep -F '"user_id":"demo-user"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected user_id demo-user in GET response"; exit 1; }

echo "STEP: Cleanup — delete the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_task_by_id_success"
