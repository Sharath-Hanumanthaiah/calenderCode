#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
OLD_TITLE="Old Meeting Title ${CASE_SUFFIX}"
NEW_TITLE="New Meeting Title ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_after_full_series_update_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_after_full_series_update_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_after_full_series_update_create_response_${CASE_SUFFIX}.json"
UPDATE_BODY_FILE="/tmp/get_tasks_after_full_series_update_update_body_${CASE_SUFFIX}.json"
UPDATE_HEADERS_FILE="/tmp/get_tasks_after_full_series_update_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE_FILE="/tmp/get_tasks_after_full_series_update_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_after_full_series_update_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_after_full_series_update_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_after_full_series_update_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_after_full_series_update_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$UPDATE_BODY_FILE" "$UPDATE_HEADERS_FILE" "$UPDATE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create and update an entire recurring series"
echo "PREREQ: creating recurring series"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$OLD_TITLE","task_description":"series update ${CASE_SUFFIX}","start_date":"2024-01-15","due_date":"2024-01-15","priority":"medium","remarks":"series-before-${CASE_SUFFIX}","recurrence":{"frequency":"weekly","interval":1,"count":3}}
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
SERIES_ID=$(grep -o '"id":"[^"]*"' "$CREATE_RESPONSE_FILE" | sed -n '1s/"id":"//;s/"//p')
[ -n "$SERIES_ID" ] || { echo "ASSERTION_FAILED: expected recurring series id"; exit 1; }

echo "PREREQ: updating full series"
cat > "$UPDATE_BODY_FILE" <<EOF
{"task_title":"$NEW_TITLE","task_description":"updated series description ${CASE_SUFFIX}","priority":"high","remarks":"series-after-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY_FILE"
update_code=$(curl -sS -D "$UPDATE_HEADERS_FILE" -o "$UPDATE_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY_FILE" "$BASE_URL/api/v1/tasks/$SERIES_ID?scope=series")
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$UPDATE_RESPONSE_FILE"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"message":"Recurring series updated successfully"' "$UPDATE_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected recurring update confirmation"; exit 1; }

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert all series tasks reflect updated title"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$NEW_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated title ${NEW_TITLE}"; exit 1; }
grep -F '"priority":"high"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated priority high"; exit 1; }
if grep -F '"task_title":"'"$OLD_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: old series title ${OLD_TITLE} should not appear"
  exit 1
fi

echo "STEP: Cleanup — delete updated recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$SERIES_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_after_full_series_update"
