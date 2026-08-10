#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Recurring Series ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_recurring_task_occurrences_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_recurring_task_occurrences_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_recurring_task_occurrences_create_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_recurring_task_occurrences_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_recurring_task_occurrences_list_response_${CASE_SUFFIX}.json"
GROUP_DELETE_HEADERS_FILE="/tmp/get_tasks_recurring_task_occurrences_delete_headers_${CASE_SUFFIX}.txt"
GROUP_DELETE_RESPONSE_FILE="/tmp/get_tasks_recurring_task_occurrences_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$GROUP_DELETE_HEADERS_FILE" "$GROUP_DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with multiple occurrences"
echo "PREREQ: creating a recurring series so the list endpoint can return each occurrence"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"recurring-desc-${CASE_SUFFIX}","start_date":"2024-06-01","due_date":"2024-06-01","priority":"medium","remarks":"recurring-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"weekly","interval":1,"count":3}}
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
FIRST_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE_FILE" | head -n 1)
[ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id"; exit 1; }

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert all recurring occurrences are returned"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$SERIES_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring series title ${SERIES_TITLE} in list response"; exit 1; }
grep -F '"start_date":"2024-06-01"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected first occurrence start_date in list response"; exit 1; }
grep -F '"start_date":"2024-06-08"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected second occurrence start_date in list response"; exit 1; }
grep -F '"start_date":"2024-06-15"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected third occurrence start_date in list response"; exit 1; }
grep -F '"recurrence_group_id":"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurrence_group_id in list response"; exit 1; }
grep -F '"recurrence_index":0' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurrence_index 0 in list response"; exit 1; }
grep -F '"recurrence_index":1' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurrence_index 1 in list response"; exit 1; }
grep -F '"recurrence_index":2' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurrence_index 2 in list response"; exit 1; }

echo "STEP: Cleanup — delete the recurring series using series scope"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$GROUP_DELETE_HEADERS_FILE" -o "$GROUP_DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$GROUP_DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$GROUP_DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_recurring_task_occurrences"
