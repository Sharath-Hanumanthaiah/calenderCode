#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="Recurring Delete One ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_after_single_occurrence_deletion_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_after_single_occurrence_deletion_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_after_single_occurrence_deletion_create_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_after_single_occurrence_deletion_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_after_single_occurrence_deletion_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_after_single_occurrence_deletion_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_after_single_occurrence_deletion_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create recurring series and delete one occurrence"
echo "PREREQ: creating recurring series"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$TASK_TITLE","task_description":"delete one occurrence ${CASE_SUFFIX}","start_date":"2024-01-15","due_date":"2024-01-15","priority":"medium","remarks":"delete-occurrence-${CASE_SUFFIX}","recurrence":{"frequency":"weekly","interval":1,"count":3}}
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
FIRST_ID=$(grep -o '"id":"[^"]*"' "$CREATE_RESPONSE_FILE" | sed -n '1s/"id":"//;s/"//p')
SECOND_ID=$(grep -o '"id":"[^"]*"' "$CREATE_RESPONSE_FILE" | sed -n '2s/"id":"//;s/"//p')
[ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
[ -n "$SECOND_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }

echo "PREREQ: deleting only the second occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$SECOND_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert remaining occurrences stay visible while deleted one is absent"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$TASK_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring title ${TASK_TITLE}"; exit 1; }
grep -F '"start_date":"2024-01-15"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remaining occurrence 2024-01-15"; exit 1; }
grep -F '"start_date":"2024-01-29"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remaining occurrence 2024-01-29"; exit 1; }
if grep -F '"id":"'"$SECOND_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: deleted occurrence id ${SECOND_ID} should not appear"
  exit 1
fi
if grep -F '"start_date":"2024-01-22"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: deleted occurrence date 2024-01-22 should not appear"
  exit 1
fi

echo "STEP: Cleanup — delete remaining series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
cleanup_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=series")
echo "RESPONSE_STATUS: $cleanup_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$cleanup_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_after_single_occurrence_deletion"
