#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE="Meeting ${CASE_SUFFIX}"
DESCRIPTION="Team sync ${CASE_SUFFIX}"
START_DATE="2024-02-01"
DUE_DATE="2024-02-05"
PRIORITY="high"
REMARKS="Bring notes ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_task_fields_complete_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_task_fields_complete_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_task_fields_complete_create_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_task_fields_complete_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_task_fields_complete_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_task_fields_complete_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_task_fields_complete_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task with all fields needed for task list and schedule display"
echo "PREREQ: creating a fully populated task"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$TITLE","task_description":"$DESCRIPTION","start_date":"$START_DATE","due_date":"$DUE_DATE","priority":"$PRIORITY","remarks":"$REMARKS"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_BODY_FILE"
create_code=$(curl -sS -D "$CREATE_HEADERS_FILE" -o "$CREATE_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$CREATE_BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$CREATE_RESPONSE_FILE"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
TASK_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE_FILE" | head -n 1)
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — retrieve all tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert the returned task contains all required fields"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task id ${TASK_ID} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task_title ${TITLE} in response"; exit 1; }
grep -F '"task_description":"'"$DESCRIPTION"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task_description ${DESCRIPTION} in response"; exit 1; }
grep -F '"start_date":"'"$START_DATE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected start_date ${START_DATE} in response"; exit 1; }
grep -F '"due_date":"'"$DUE_DATE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due_date ${DUE_DATE} in response"; exit 1; }
grep -F '"priority":"'"$PRIORITY"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected priority ${PRIORITY} in response"; exit 1; }
grep -F '"remarks":"'"$REMARKS"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remarks ${REMARKS} in response"; exit 1; }
grep -F '"user_id":"demo-user"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected user_id demo-user in response"; exit 1; }
grep -F '"created_date":"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected created_date in response"; exit 1; }

echo "STEP: Cleanup — delete the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_task_fields_complete"
