#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_single_task_success"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
CLEANUP_HEADERS="/tmp/${TEST_ID}_cleanup_headers_${CASE_SUFFIX}.txt"
CLEANUP_BODY="/tmp/${TEST_ID}_cleanup_body_${CASE_SUFFIX}.json"
TASK_ID=""

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$GET_HEADERS" "$GET_BODY" "$LIST_HEADERS" "$LIST_BODY" \
    "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a standalone task that can be updated"
echo "PREREQ: creating a non-recurring task via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Original Title ${CASE_SUFFIX}",
  "task_description": "Original description ${CASE_SUFFIX}",
  "start_date": "2024-01-10",
  "due_date": "2024-01-12",
  "priority": "low",
  "remarks": "Original remarks ${CASE_SUFFIX}"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_REQ"
create_code="$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$CREATE_REQ")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from create got ${create_code}"; exit 1; }
TASK_ID="$(jq -r '.id' "$CREATE_BODY")"
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id in response"; exit 1; }

echo "STEP: When — update the standalone task with all editable fields"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "Updated Title ${CASE_SUFFIX}",
  "task_description": "Updated description ${CASE_SUFFIX}",
  "priority": "high",
  "remarks": "Important notes ${CASE_SUFFIX}",
  "start_date": "2024-01-15",
  "due_date": "2024-01-20"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify the update response and list/get views reflect the new task details"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated response to include task id"; exit 1; }
grep -F '"task_title":"Updated Title '"$CASE_SUFFIX"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title in update response"; exit 1; }
grep -F '"task_description":"Updated description '"$CASE_SUFFIX"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_description in update response"; exit 1; }
grep -F '"priority":"high"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority high in update response"; exit 1; }
grep -F '"remarks":"Important notes '"$CASE_SUFFIX"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated remarks in update response"; exit 1; }
grep -F '"start_date":"2024-01-15"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated start_date in update response"; exit 1; }
grep -F '"due_date":"2024-01-20"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date in update response"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks/{id} reflects the update"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from get by id got ${get_code}"; exit 1; }
grep -F '"task_title":"Updated Title '"$CASE_SUFFIX"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in get by id response"; exit 1; }
grep -F '"due_date":"2024-01-20"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date in get by id response"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks list reflects the update"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task id in task list"; exit 1; }
grep -F '"task_title":"Updated Title '"$CASE_SUFFIX"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task title in task list"; exit 1; }

echo "STEP: Cleanup — delete the updated standalone task"
echo "PREREQ: removing created task via DELETE /api/v1/tasks/{id}"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
cleanup_code="$(curl -sS -D "$CLEANUP_HEADERS" -o "$CLEANUP_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $cleanup_code"
echo "RESPONSE_HEADERS:"
cat "$CLEANUP_HEADERS"
echo "RESPONSE_BODY:"
cat "$CLEANUP_BODY"
[ "$cleanup_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_single_task_success"
