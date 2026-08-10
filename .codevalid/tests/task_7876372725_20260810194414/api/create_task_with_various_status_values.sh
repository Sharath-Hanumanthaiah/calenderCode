#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_task_with_various_status_values"
PENDING_REQ_BODY="/tmp/${TEST_ID}_pending_req_${CASE_SUFFIX}.json"
CUSTOM_REQ_BODY="/tmp/${TEST_ID}_custom_req_${CASE_SUFFIX}.json"
COMPLETED_REQ_BODY="/tmp/${TEST_ID}_completed_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
PENDING_ID_FILE="/tmp/${TEST_ID}_pending_id_${CASE_SUFFIX}.txt"
CUSTOM_ID_FILE="/tmp/${TEST_ID}_custom_id_${CASE_SUFFIX}.txt"
COMPLETED_ID_FILE="/tmp/${TEST_ID}_completed_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  for id_file in "$PENDING_ID_FILE" "$CUSTOM_ID_FILE" "$COMPLETED_ID_FILE"; do
    TASK_ID=""
    if [ -f "$id_file" ]; then
      TASK_ID="$(cat "$id_file" 2>/dev/null || true)"
    fi
    if [ -n "$TASK_ID" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  done
  rm -f "$PENDING_REQ_BODY" "$CUSTOM_REQ_BODY" "$COMPLETED_REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$PENDING_ID_FILE" "$CUSTOM_ID_FILE" "$COMPLETED_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare task creation requests for default, custom, and completed status values"
echo "PREREQ: creating unique request payloads for three POST /api/v1/tasks calls"
cat > "$PENDING_REQ_BODY" <<EOF
{
  "task_title": "Pending task ${CASE_SUFFIX}"
}
EOF
cat > "$CUSTOM_REQ_BODY" <<EOF
{
  "task_title": "Custom status task ${CASE_SUFFIX}",
  "status": "in_progress"
}
EOF
cat > "$COMPLETED_REQ_BODY" <<EOF
{
  "task_title": "Completed task ${CASE_SUFFIX}",
  "status": "completed"
}
EOF

echo "STEP: When — create tasks with default, explicit custom, and completed statuses"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$PENDING_REQ_BODY"
pending_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$PENDING_REQ_BODY")"
echo "RESPONSE_STATUS: $pending_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$pending_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for pending task got ${pending_code}"; exit 1; }
grep -F '"status":"pending"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected default status pending in create response"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$PENDING_ID_FILE"

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$CUSTOM_REQ_BODY"
custom_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$CUSTOM_REQ_BODY")"
echo "RESPONSE_STATUS: $custom_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$custom_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for custom status task got ${custom_code}"; exit 1; }
grep -F '"status":"in_progress"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected custom status in_progress in create response"; exit 1; }
grep -F '"is_completed":false' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_completed false for custom non-completed status"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$CUSTOM_ID_FILE"

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$COMPLETED_REQ_BODY"
completed_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$COMPLETED_REQ_BODY")"
echo "RESPONSE_STATUS: $completed_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$completed_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for completed status task got ${completed_code}"; exit 1; }
grep -F '"status":"completed"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected completed status in create response"; exit 1; }
grep -F '"is_completed":true' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_completed true for completed status"; exit 1; }
grep -F '"completed_date":"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected completed_date for completed status"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$COMPLETED_ID_FILE"

echo "STEP: Then — verify all three tasks are persisted with the expected status values"
echo "PREREQ: verifying the created tasks appear in GET /api/v1/tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from task list got ${list_code}"; exit 1; }
PENDING_ID="$(cat "$PENDING_ID_FILE")"
CUSTOM_ID="$(cat "$CUSTOM_ID_FILE")"
COMPLETED_ID="$(cat "$COMPLETED_ID_FILE")"
grep -F '"id":"'"$PENDING_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected pending task id in task list"; exit 1; }
grep -F '"id":"'"$CUSTOM_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected custom status task id in task list"; exit 1; }
grep -F '"id":"'"$COMPLETED_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected completed task id in task list"; exit 1; }
grep -F '"task_title":"Pending task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected pending task title in task list"; exit 1; }
grep -F '"task_title":"Custom status task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected custom status task title in task list"; exit 1; }
grep -F '"task_title":"Completed task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected completed task title in task list"; exit 1; }

echo "STEP: Cleanup — delete the created tasks"
for id_file in "$PENDING_ID_FILE" "$CUSTOM_ID_FILE" "$COMPLETED_ID_FILE"; do
  TASK_ID="$(cat "$id_file")"
  echo "REQUEST_HEADERS: Accept: application/json"
  echo "REQUEST_BODY:"
  delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
  echo "RESPONSE_STATUS: $delete_code"
  echo "RESPONSE_HEADERS:"
  cat "$DELETE_HEADERS"
  echo "RESPONSE_BODY:"
  cat "$DELETE_BODY"
  [ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }
done
rm -f "$PENDING_ID_FILE" "$CUSTOM_ID_FILE" "$COMPLETED_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:create_task_with_various_status_values"
