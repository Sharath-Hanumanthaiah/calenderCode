#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_task_with_minimal_required_fields"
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

echo "STEP: Given — prepare a minimal task creation request with only task_title"
echo "PREREQ: creating unique request payload for POST /api/v1/tasks"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Simple task ${CASE_SUFFIX}"
}
EOF

echo "STEP: When — create the task with only the required field"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify default fields are applied and the task appears in the task list"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"task_title":"Simple task ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_title in create response"; exit 1; }
grep -F '"task_description":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description null by default"; exit 1; }
grep -F '"start_date":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected start_date null by default"; exit 1; }
grep -F '"due_date":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected due_date null by default"; exit 1; }
grep -F '"priority":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority null by default"; exit 1; }
grep -F '"remarks":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks null by default"; exit 1; }
grep -F '"effort":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected effort null by default"; exit 1; }
grep -F '"status":"pending"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected status pending by default"; exit 1; }
grep -F '"is_completed":false' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_completed false by default"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "PREREQ: verifying the created task is visible in GET /api/v1/tasks"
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
grep -F '"task_title":"Simple task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task title in task list"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:create_task_with_minimal_required_fields"
