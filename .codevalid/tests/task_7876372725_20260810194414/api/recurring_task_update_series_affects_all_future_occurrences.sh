#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Recurring Series Update ${CASE_SUFFIX}"
UPDATED_TITLE="Recurring Series Updated ${CASE_SUFFIX}"
CREATE_BODY="/tmp/recurring_task_update_series_affects_all_future_occurrences_create_${CASE_SUFFIX}.json"
UPDATE_BODY="/tmp/recurring_task_update_series_affects_all_future_occurrences_update_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/recurring_task_update_series_affects_all_future_occurrences_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/recurring_task_update_series_affects_all_future_occurrences_create_response_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/recurring_task_update_series_affects_all_future_occurrences_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE="/tmp/recurring_task_update_series_affects_all_future_occurrences_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/recurring_task_update_series_affects_all_future_occurrences_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/recurring_task_update_series_affects_all_future_occurrences_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/recurring_task_update_series_affects_all_future_occurrences_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/recurring_task_update_series_affects_all_future_occurrences_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$UPDATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$UPDATE_HEADERS" "$UPDATE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE"
}
trap cleanup_files EXIT
ROOT_ID=""

echo "STEP: Given — create a recurring task series"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"series-desc-${CASE_SUFFIX}","start_date":"2024-05-01","due_date":"2024-05-01","priority":"low","remarks":"series-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"daily","interval":1,"count":3}}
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
[ -n "$ROOT_ID" ] || { echo "ASSERTION_FAILED: expected recurring series root id"; exit 1; }
cat > "$UPDATE_BODY" <<EOF
{"task_title":"$UPDATED_TITLE","priority":"high","remarks":"updated-series-remarks-${CASE_SUFFIX}"}
EOF

echo "STEP: When — update recurring task with scope=series and retrieve tasks"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY"
update_code=$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_RESPONSE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY" "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series")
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

echo "STEP: Then — assert full series was updated"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F 'Recurring series updated successfully' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring series success message"; exit 1; }
grep -F '"updatedCount":3' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updatedCount 3 for recurring series"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
count_updated=$(grep -o '"task_title":"'"$UPDATED_TITLE"'"' "$LIST_RESPONSE" | wc -l | tr -d ' ')
[ "$count_updated" = "3" ] || { echo "ASSERTION_FAILED: expected 3 updated occurrences got ${count_updated}"; exit 1; }
count_priority=$(grep -o '"priority":"high"' "$LIST_RESPONSE" | wc -l | tr -d ' ')
[ "$count_priority" -ge "3" ] || { echo "ASSERTION_FAILED: expected high priority on all occurrences"; exit 1; }
grep -F '"remarks":"updated-series-remarks-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated remarks on series"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:recurring_task_update_series_affects_all_future_occurrences"
