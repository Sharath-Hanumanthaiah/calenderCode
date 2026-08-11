#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="Recurring Delete Series ${CASE_SUFFIX}"
CREATE_BODY="/tmp/recurring_task_delete_series_removes_all_future_create_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/recurring_task_delete_series_removes_all_future_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/recurring_task_delete_series_removes_all_future_create_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/recurring_task_delete_series_removes_all_future_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/recurring_task_delete_series_removes_all_future_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/recurring_task_delete_series_removes_all_future_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/recurring_task_delete_series_removes_all_future_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE"
}
trap cleanup_files EXIT
ROOT_ID=""

echo "STEP: Given — create recurring series to delete"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$SERIES_TITLE","task_description":"delete-series-desc-${CASE_SUFFIX}","start_date":"2024-07-01","due_date":"2024-07-01","priority":"medium","remarks":"delete-series-remarks-${CASE_SUFFIX}","recurrence":{"frequency":"daily","interval":1,"count":3}}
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

echo "STEP: When — delete recurring series with scope=series and retrieve tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series")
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

echo "STEP: Then — assert all occurrences from the series are removed"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
grep -F 'Recurring series deleted successfully' "$DELETE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring series delete success message"; exit 1; }
grep -F '"deletedCount":3' "$DELETE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected deletedCount 3"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"task_title":"'"$SERIES_TITLE"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: recurring series title ${SERIES_TITLE} should not appear after series deletion"
  exit 1
fi

echo "STEP: Cleanup — no further cleanup required because series was deleted in When"
echo "CODEVALID_TEST_ASSERTION_OK:recurring_task_delete_series_removes_all_future"
