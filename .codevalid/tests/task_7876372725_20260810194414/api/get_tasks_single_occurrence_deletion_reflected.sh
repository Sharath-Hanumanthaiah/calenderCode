#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Occurrence Delete ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_create_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_delete_response_${CASE_SUFFIX}.json"
SERIES_DELETE_HEADERS_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_series_delete_headers_${CASE_SUFFIX}.txt"
SERIES_DELETE_RESPONSE_FILE="/tmp/get_tasks_single_occurrence_deletion_reflected_series_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE" "$SERIES_DELETE_HEADERS_FILE" "$SERIES_DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring series and delete one occurrence"
echo "PREREQ: creating a three-occurrence recurring series"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"occurrence-delete-desc-${CASE_SUFFIX}","start_date":"2024-07-01","due_date":"2024-07-01","priority":"medium","remarks":"occurrence-delete-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"weekly","interval":1,"count":3}}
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
FIRST_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE_FILE" | sed -n '1p')
SECOND_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE_FILE" | sed -n '2p')
[ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
[ -n "$SECOND_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }

echo "PREREQ: deleting only the current occurrence via scope=occurrence"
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

echo "STEP: Then — assert the deleted occurrence is absent while the series remains"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$SERIES_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring series title ${SERIES_TITLE} in list response"; exit 1; }
grep -F '"id":"'"$FIRST_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected first occurrence id ${FIRST_ID} in list response"; exit 1; }
if grep -F '"id":"'"$SECOND_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: did not expect deleted occurrence id ${SECOND_ID} in list response"
  exit 1
fi
grep -F '"start_date":"2024-07-01"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remaining first occurrence date in list response"; exit 1; }
grep -F '"start_date":"2024-07-15"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remaining third occurrence date in list response"; exit 1; }

echo "STEP: Cleanup — delete the remaining recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
series_delete_code=$(curl -sS -D "$SERIES_DELETE_HEADERS_FILE" -o "$SERIES_DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=series")
echo "RESPONSE_STATUS: $series_delete_code"
echo "RESPONSE_HEADERS:"
cat "$SERIES_DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$SERIES_DELETE_RESPONSE_FILE"
[ "$series_delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${series_delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_single_occurrence_deletion_reflected"
