#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="non_recurring_scope_series_ignored"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
OTHER_CREATE_HEADERS="/tmp/${TEST_ID}_other_create_headers_${CASE_SUFFIX}.txt"
OTHER_CREATE_BODY="/tmp/${TEST_ID}_other_create_body_${CASE_SUFFIX}.json"
OTHER_CREATE_REQ_BODY="/tmp/${TEST_ID}_other_create_req_${CASE_SUFFIX}.json"
OTHER_TASK_ID_FILE="/tmp/${TEST_ID}_other_task_id_${CASE_SUFFIX}.txt"
OTHER_DELETE_HEADERS="/tmp/${TEST_ID}_other_delete_headers_${CASE_SUFFIX}.txt"
OTHER_DELETE_BODY="/tmp/${TEST_ID}_other_delete_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE" "$OTHER_CREATE_HEADERS" "$OTHER_CREATE_BODY" "$OTHER_CREATE_REQ_BODY" "$OTHER_TASK_ID_FILE" "$OTHER_DELETE_HEADERS" "$OTHER_DELETE_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a non-recurring task and a separate unrelated task"
echo "PREREQ: creating the non-recurring task that will be updated with scope=series"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Standalone Task ${CASE_SUFFIX}",
  "start_date": "2024-10-20",
  "due_date": "2024-10-21"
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

echo "PREREQ: creating an unrelated task to confirm it is not affected"
cat > "$OTHER_CREATE_REQ_BODY" <<EOF
{
  "task_title": "Unrelated Task ${CASE_SUFFIX}",
  "start_date": "2024-10-22",
  "due_date": "2024-10-23"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$OTHER_CREATE_REQ_BODY"
other_create_code="$(curl -sS -D "$OTHER_CREATE_HEADERS" -o "$OTHER_CREATE_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$OTHER_CREATE_REQ_BODY")"
echo "RESPONSE_STATUS: $other_create_code"
echo "RESPONSE_HEADERS:"
cat "$OTHER_CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$OTHER_CREATE_BODY"
[ "$other_create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from unrelated task create got ${other_create_code}"; exit 1; }
grep -o '"id":"[^"]*"' "$OTHER_CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$OTHER_TASK_ID_FILE"
OTHER_TASK_ID="$(cat "$OTHER_TASK_ID_FILE")"
[ -n "$OTHER_TASK_ID" ] || { echo "ASSERTION_FAILED: expected unrelated task id"; exit 1; }

echo "STEP: When — update the non-recurring task with scope=series"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Non-recurring ${CASE_SUFFIX}"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ_BODY"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series" -H 'Content-Type: application/json' --data @"$UPDATE_REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify only the targeted non-recurring task is updated"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"task_title":"Non-recurring ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated non-recurring title"; exit 1; }
grep -F '"recurrence_group_id":null' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id to remain null"; exit 1; }

echo "PREREQ: list tasks to confirm unrelated task is unchanged"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
grep -F "\"id\":\"$TASK_ID\"" "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated target task in list"; exit 1; }
grep -F "\"id\":\"$OTHER_TASK_ID\"" "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected unrelated task in list"; exit 1; }
grep -F '"task_title":"Unrelated Task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected unrelated task title unchanged"; exit 1; }

echo "STEP: Cleanup — delete both created tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from target cleanup delete got ${delete_code}"; exit 1; }

echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
other_delete_code="$(curl -sS -D "$OTHER_DELETE_HEADERS" -o "$OTHER_DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$OTHER_TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $other_delete_code"
echo "RESPONSE_HEADERS:"
cat "$OTHER_DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$OTHER_DELETE_BODY"
[ "$other_delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from unrelated cleanup delete got ${other_delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:non_recurring_scope_series_ignored"
