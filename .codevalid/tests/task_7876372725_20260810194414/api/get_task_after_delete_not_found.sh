#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_after_delete_not_found"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$GET_HEADERS" "$GET_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create and delete a task"
echo "PREREQ: creating a task that will be deleted before retrieval"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Delete Me ${CASE_SUFFIX}",
  "task_description": "Delete scenario ${CASE_SUFFIX}",
  "start_date": "2024-06-01",
  "due_date": "2024-06-03",
  "priority": "P2",
  "remarks": "delete remarks ${CASE_SUFFIX}"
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

echo "PREREQ: deleting the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from delete got ${delete_code}"; exit 1; }

echo "STEP: When — retrieve the deleted task by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the deleted task is no longer found"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${get_code}"; exit 1; }
grep -F '"error":"Task not found"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found after delete"; exit 1; }

echo "STEP: Cleanup — no additional cleanup required after deletion"
echo "CODEVALID_TEST_ASSERTION_OK:get_task_after_delete_not_found"
