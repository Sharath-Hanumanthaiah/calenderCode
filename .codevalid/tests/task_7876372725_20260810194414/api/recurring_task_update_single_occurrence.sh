#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Recurring Single Update ${CASE_SUFFIX}"
UPDATED_TITLE="Recurring Single Updated ${CASE_SUFFIX}"
CREATE_BODY="/tmp/recurring_task_update_single_occurrence_create_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/recurring_task_update_single_occurrence_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/recurring_task_update_single_occurrence_create_response_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/recurring_task_update_single_occurrence_get_headers_${CASE_SUFFIX}.txt"
GET_RESPONSE="/tmp/recurring_task_update_single_occurrence_get_response_${CASE_SUFFIX}.json"
UPDATE_BODY="/tmp/recurring_task_update_single_occurrence_update_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/recurring_task_update_single_occurrence_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE="/tmp/recurring_task_update_single_occurrence_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/recurring_task_update_single_occurrence_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/recurring_task_update_single_occurrence_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/recurring_task_update_single_occurrence_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/recurring_task_update_single_occurrence_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$GET_HEADERS" "$GET_RESPONSE" "$UPDATE_BODY" "$UPDATE_HEADERS" "$UPDATE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE"
}
trap cleanup_files EXIT
ROOT_ID=""
TARGET_ID=""

echo "STEP: Given — create recurring series and pick one occurrence"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"single-update-desc-${CASE_SUFFIX}","start_date":"2024-06-01","due_date":"2024-06-01","priority":"low","remarks":"single-update-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"daily","interval":1,"count":3}}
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
[ -n "$ROOT_ID" ] || { echo "ASSERTION_FAILED: expected recurring root id"; exit 1; }
[ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }
cat > "$UPDATE_BODY" <<EOF
{"task_title":"$UPDATED_TITLE","priority":"high","remarks":"only-one-updated-${CASE_SUFFIX}"}
EOF

echo "STEP: When — update only one occurrence and retrieve tasks"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY"
update_code=$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_RESPONSE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY" "$BASE_URL/api/v1/tasks/$TARGET_ID")
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_RESPONSE"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert only targeted occurrence changed"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"id":"'"$TARGET_ID"'"' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected targeted occurrence id in update response"; exit 1; }
grep -F '"task_title":"'"$UPDATED_TITLE"'"' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated title in update response"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
count_updated=$(grep -o '"task_title":"'"$UPDATED_TITLE"'"' "$LIST_RESPONSE" | wc -l | tr -d ' ')
[ "$count_updated" = "1" ] || { echo "ASSERTION_FAILED: expected exactly 1 updated occurrence got ${count_updated}"; exit 1; }
count_original=$(grep -o '"task_title":"'"$SERIES_TITLE"'"' "$LIST_RESPONSE" | wc -l | tr -d ' ')
[ "$count_original" = "2" ] || { echo "ASSERTION_FAILED: expected 2 untouched occurrences got ${count_original}"; exit 1; }

echo "STEP: Cleanup — delete recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting recurring series got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:recurring_task_update_single_occurrence"
