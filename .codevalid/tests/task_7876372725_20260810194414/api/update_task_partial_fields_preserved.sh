#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_task_partial_fields_preserved"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
CLEANUP_HEADERS="/tmp/${TEST_ID}_cleanup_headers_${CASE_SUFFIX}.txt"
CLEANUP_BODY="/tmp/${TEST_ID}_cleanup_body_${CASE_SUFFIX}.json"
TASK_ID=""
KEEP_TITLE="Keep This Title ${CASE_SUFFIX}"
NEW_TITLE="New Title Only ${CASE_SUFFIX}"
KEEP_DESCRIPTION="Keep This Description ${CASE_SUFFIX}"
KEEP_REMARKS="Keep These Remarks ${CASE_SUFFIX}"

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$GET_HEADERS" "$GET_BODY" "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task with fields that must be preserved during partial update"
echo "PREREQ: creating a standalone task via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "$KEEP_TITLE",
  "task_description": "$KEEP_DESCRIPTION",
  "start_date": "2024-04-01",
  "due_date": "2024-04-10",
  "priority": "high",
  "remarks": "$KEEP_REMARKS"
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

echo "STEP: When — update only the task title"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "$NEW_TITLE"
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

echo "STEP: Then — verify only the title changed and unspecified fields were preserved"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }
grep -F '"task_title":"'"$NEW_TITLE"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title in update response"; exit 1; }
grep -F '"task_description":"'"$KEEP_DESCRIPTION"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description to be preserved in update response"; exit 1; }
grep -F '"priority":"high"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority to be preserved in update response"; exit 1; }
grep -F '"remarks":"'"$KEEP_REMARKS"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks to be preserved in update response"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks/{id} preserves unspecified fields"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from get by id got ${get_code}"; exit 1; }
grep -F '"task_title":"'"$NEW_TITLE"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in get by id response"; exit 1; }
grep -F '"task_description":"'"$KEEP_DESCRIPTION"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description to remain unchanged"; exit 1; }
grep -F '"priority":"high"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority to remain unchanged"; exit 1; }
grep -F '"remarks":"'"$KEEP_REMARKS"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks to remain unchanged"; exit 1; }

echo "STEP: Cleanup — delete the created task"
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

echo "CODEVALID_TEST_ASSERTION_OK:update_task_partial_fields_preserved"
