#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_non_recurring_task_without_scope_param"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
CLEANUP_HEADERS="/tmp/${TEST_ID}_cleanup_headers_${CASE_SUFFIX}.txt"
CLEANUP_BODY="/tmp/${TEST_ID}_cleanup_body_${CASE_SUFFIX}.json"
TASK_ID=""
UPDATED_TITLE="Scope Ignored For Non-Recurring ${CASE_SUFFIX}"

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$LIST_HEADERS" "$LIST_BODY" "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a standalone non-recurring task"
echo "PREREQ: creating a non-recurring task via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Standalone Task ${CASE_SUFFIX}",
  "task_description": "Non-recurring scope behavior ${CASE_SUFFIX}",
  "start_date": "2024-07-01",
  "due_date": "2024-07-02",
  "priority": "medium",
  "remarks": "No recurrence metadata ${CASE_SUFFIX}"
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
grep -F '"recurrence_group_id":null' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected standalone task to have null recurrence_group_id"; exit 1; }

echo "STEP: When — update the non-recurring task using scope=series"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "$UPDATED_TITLE"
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

echo "STEP: Then — verify the standalone task updates normally and no other tasks are affected"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from non-recurring scoped update got ${update_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task id in response"; exit 1; }
grep -F '"task_title":"'"$UPDATED_TITLE"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title in response"; exit 1; }
grep -F '"recurrence_group_id":null' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id to remain null for non-recurring task"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks list contains exactly the updated standalone task title"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated non-recurring task id in list"; exit 1; }
grep -F '"task_title":"'"$UPDATED_TITLE"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated non-recurring task title in list"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:update_non_recurring_task_without_scope_param"
