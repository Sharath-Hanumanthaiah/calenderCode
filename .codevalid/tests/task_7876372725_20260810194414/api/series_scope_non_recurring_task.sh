#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="series_scope_non_recurring_task"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
CLEANUP_HEADERS="/tmp/${TEST_ID}_cleanup_headers_${CASE_SUFFIX}.txt"
CLEANUP_BODY="/tmp/${TEST_ID}_cleanup_body_${CASE_SUFFIX}.json"
TASK_ID=""

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a non-recurring task"
echo "PREREQ: creating standalone task without recurrence metadata"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Single Task ${CASE_SUFFIX}"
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
[ "$TASK_ID" != "null" ] && [ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — update the non-recurring task using scope=series"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "Updated ${CASE_SUFFIX}"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify the task updates normally as a single task"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task id in response"; exit 1; }
grep -F '"task_title":"Updated '"$CASE_SUFFIX"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in response"; exit 1; }
grep -F '"recurrence_group_id":null' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id to remain null"; exit 1; }
if grep -F '"message":"Recurring series updated successfully"' "$UPDATE_BODY" >/dev/null; then
  echo "ASSERTION_FAILED: non-recurring task should not return recurring series update message"
  exit 1
fi

echo "STEP: Cleanup — delete the updated non-recurring task"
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

echo "CODEVALID_TEST_ASSERTION_OK:series_scope_non_recurring_task"
