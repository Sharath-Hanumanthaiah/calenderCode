#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Recurring Delete One ${CASE_SUFFIX}"
CREATE_BODY="/tmp/recurring_task_delete_single_occurrence_create_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/recurring_task_delete_single_occurrence_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/recurring_task_delete_single_occurrence_create_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/recurring_task_delete_single_occurrence_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/recurring_task_delete_single_occurrence_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/recurring_task_delete_single_occurrence_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/recurring_task_delete_single_occurrence_list_response_${CASE_SUFFIX}.json"
FINAL_DELETE_HEADERS="/tmp/recurring_task_delete_single_occurrence_final_delete_headers_${CASE_SUFFIX}.txt"
FINAL_DELETE_RESPONSE="/tmp/recurring_task_delete_single_occurrence_final_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE" "$FINAL_DELETE_HEADERS" "$FINAL_DELETE_RESPONSE"
}
trap cleanup_files EXIT
ROOT_ID=""
TARGET_ID=""

echo "STEP: Given — create recurring series with multiple occurrences"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"delete-one-desc-${CASE_SUFFIX}","start_date":"2024-08-01","due_date":"2024-08-01","priority":"low","remarks":"delete-one-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"daily","interval":1,"count":3}}
EOF
echo "PREREQ: creating recurring series"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_BODY"
create_code=$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_RESPONSE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$CREATE_BODY" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_RESPONSE"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
ROOT_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE" | head -n 1)
TARGET_ID=$(grep -o '"id":"[^"]*"' "$CREATE_RESPONSE" | sed -n '2s/"id":"\([^"]*\)"/\1/p')
[ -n "$ROOT_ID" ] || { echo "ASSERTION_FAILED: expected root recurring id"; exit 1; }
[ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }

echo "STEP: When — delete only one occurrence and retrieve tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert only targeted occurrence was removed and series remains"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
grep -F 'Task deleted successfully' "$DELETE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task delete success message"; exit 1; }
grep -F '"id":"'"$TARGET_ID"'"' "$DELETE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected targeted occurrence id in delete response"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"id":"'"$TARGET_ID"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: deleted occurrence id ${TARGET_ID} should not appear in task list"
  exit 1
fi
count_remaining=$(grep -o '"task_title":"'"$SERIES_TITLE"'"' "$LIST_RESPONSE" | wc -l | tr -d ' ')
[ "$count_remaining" = "2" ] || { echo "ASSERTION_FAILED: expected 2 remaining occurrences got ${count_remaining}"; exit 1; }

echo "STEP: Cleanup — delete remaining series occurrences"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
final_delete_code=$(curl -sS -D "$FINAL_DELETE_HEADERS" -o "$FINAL_DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series")
echo "RESPONSE_STATUS: $final_delete_code"
echo "RESPONSE_HEADERS:"
cat "$FINAL_DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$FINAL_DELETE_RESPONSE"
[ "$final_delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting remaining series got ${final_delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:recurring_task_delete_single_occurrence"
