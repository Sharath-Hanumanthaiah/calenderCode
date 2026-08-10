#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_task_happy_path"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create an existing task with initial values"
echo "PREREQ: creating a task to update"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Original Title ${CASE_SUFFIX}",
  "task_description": "Original description ${CASE_SUFFIX}",
  "start_date": "2024-01-01",
  "due_date": "2024-01-10",
  "priority": "P2",
  "remarks": "Original remarks ${CASE_SUFFIX}"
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

echo "STEP: When — update the existing task with all fields"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Updated Title ${CASE_SUFFIX}",
  "task_description": "Updated description ${CASE_SUFFIX}",
  "start_date": "2024-01-05",
  "due_date": "2024-01-15",
  "priority": "P1",
  "remarks": "Updated remarks ${CASE_SUFFIX}"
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

echo "STEP: Then — verify the update response contains all new values"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"id":"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected response to contain id"; exit 1; }
grep -F '"task_title":"Updated Title ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title"; exit 1; }
grep -F '"task_description":"Updated description ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_description"; exit 1; }
grep -F '"start_date":"2024-01-05"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated start_date"; exit 1; }
grep -F '"due_date":"2024-01-15"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date"; exit 1; }
grep -F '"priority":"P1"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated priority P1"; exit 1; }
grep -F '"remarks":"Updated remarks ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated remarks"; exit 1; }
grep -F '"is_completed":false' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_completed to remain false"; exit 1; }
grep -F '"completed_date":null' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected completed_date to remain null"; exit 1; }

echo "STEP: Cleanup — delete the updated task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_task_happy_path"
