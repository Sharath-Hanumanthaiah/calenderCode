#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_basic_task_success"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  TASK_ID=""
  if [ -f "$TASK_ID_FILE" ]; then
    TASK_ID="$(cat "$TASK_ID_FILE" 2>/dev/null || true)"
  fi
  if [ -n "$TASK_ID" ]; then
    curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
  fi
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a full task creation request with all supported fields"
echo "PREREQ: creating unique request payload for POST /api/v1/tasks"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Complete project report ${CASE_SUFFIX}",
  "task_description": "Quarterly financial analysis ${CASE_SUFFIX}",
  "start_date": "2024-02-15",
  "due_date": "2024-02-20",
  "priority": "high",
  "remarks": "Include Q4 data ${CASE_SUFFIX}"
}
EOF

echo "STEP: When — create the task with all provided fields"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify the task is created, persisted, and visible in the task list and schedule representation"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"task_title":"Complete project report ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_title in create response"; exit 1; }
grep -F '"task_description":"Quarterly financial analysis ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description in create response"; exit 1; }
grep -F '"start_date":"2024-02-15"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected start_date 2024-02-15"; exit 1; }
grep -F '"due_date":"2024-02-20"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date 2024-02-20"; exit 1; }
grep -F '"priority":"high"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority high"; exit 1; }
grep -F '"remarks":"Include Q4 data ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks in create response"; exit 1; }
grep -F '"status":"pending"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected default status pending"; exit 1; }
grep -F '"is_completed":false' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_completed false"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "PREREQ: verifying the created task appears in GET /api/v1/tasks as the task list and schedule backing representation"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from task list got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task id in task list"; exit 1; }
grep -F '"task_title":"Complete project report ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task title in task list"; exit 1; }
grep -F '"start_date":"2024-02-15"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task start_date in task list"; exit 1; }
grep -F '"due_date":"2024-02-20"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task due_date in task list"; exit 1; }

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
rm -f "$TASK_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:create_basic_task_success"
