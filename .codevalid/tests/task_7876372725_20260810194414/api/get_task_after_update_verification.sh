#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_after_update_verification"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$GET_HEADERS" "$GET_BODY" "$TASK_ID_FILE" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task and then update its details"
echo "PREREQ: creating a task with original values"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Original Title ${CASE_SUFFIX}",
  "task_description": "Original Desc ${CASE_SUFFIX}",
  "start_date": "2024-05-01",
  "due_date": "2024-05-03",
  "priority": "P3",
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
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected task id from create response"; exit 1; }

echo "PREREQ: updating the created task with new values"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Updated Title ${CASE_SUFFIX}",
  "task_description": "Updated Desc ${CASE_SUFFIX}",
  "start_date": "2024-05-10",
  "due_date": "2024-05-14",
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
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }

echo "STEP: When — retrieve the updated task by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify all updated values are present and original values are gone"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"task_title":"Updated Title ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title"; exit 1; }
grep -F '"task_description":"Updated Desc ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_description"; exit 1; }
grep -F '"start_date":"2024-05-10"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated start_date"; exit 1; }
grep -F '"due_date":"2024-05-14"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date"; exit 1; }
grep -F '"priority":"P1"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated priority"; exit 1; }
grep -F '"remarks":"Updated remarks ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated remarks"; exit 1; }
if grep -F '"task_title":"Original Title ' "$GET_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: original task_title should not remain after update"
  exit 1
fi
if grep -F '"task_description":"Original Desc ' "$GET_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: original task_description should not remain after update"
  exit 1
fi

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

echo "CODEVALID_TEST_ASSERTION_OK:get_task_after_update_verification"
