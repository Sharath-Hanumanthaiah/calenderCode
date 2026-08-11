#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
CREATE_TITLE="Update Invalid Dates Original ${CASE_SUFFIX}"
CREATE_BODY="/tmp/task_update_validation_fails_for_invalid_dates_create_${CASE_SUFFIX}.json"
UPDATE_BODY="/tmp/task_update_validation_fails_for_invalid_dates_update_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/task_update_validation_fails_for_invalid_dates_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/task_update_validation_fails_for_invalid_dates_create_response_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/task_update_validation_fails_for_invalid_dates_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE="/tmp/task_update_validation_fails_for_invalid_dates_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/task_update_validation_fails_for_invalid_dates_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/task_update_validation_fails_for_invalid_dates_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/task_update_validation_fails_for_invalid_dates_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/task_update_validation_fails_for_invalid_dates_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$UPDATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$UPDATE_HEADERS" "$UPDATE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE"
}
trap cleanup_files EXIT
TASK_ID=""

echo "STEP: Given — create a valid existing task"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$CREATE_TITLE","task_description":"valid-before-update-${CASE_SUFFIX}","start_date":"2024-03-01","due_date":"2024-03-05","priority":"medium","remarks":"before-update-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: creating source task"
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
TASK_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$CREATE_RESPONSE" | head -n 1)
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }
cat > "$UPDATE_BODY" <<EOF
{"task_title":"Invalid Updated ${CASE_SUFFIX}","start_date":"2024-03-10","due_date":"2024-03-02","priority":"high","remarks":"invalid-update-remarks-${CASE_SUFFIX}"}
EOF

echo "STEP: When — submit invalid update and then retrieve task list"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY"
update_code=$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_RESPONSE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY" "$BASE_URL/api/v1/tasks/$TASK_ID")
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

echo "STEP: Then — assert update is rejected and original task values remain unchanged"
[ "$update_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${update_code}"; exit 1; }
grep -F 'Due date must be on or after the start date' "$UPDATE_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected validation error message in update response"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected original task id in task list"; exit 1; }
grep -F '"task_title":"'"$CREATE_TITLE"'"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected original title to remain unchanged"; exit 1; }
grep -F '"task_description":"valid-before-update-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected original description to remain unchanged"; exit 1; }
grep -F '"start_date":"2024-03-01"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected original start_date to remain unchanged"; exit 1; }
grep -F '"due_date":"2024-03-05"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected original due_date to remain unchanged"; exit 1; }
if grep -F '"task_title":"Invalid Updated '"$CASE_SUFFIX"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: invalid updated title should not appear in task list"
  exit 1
fi

echo "STEP: Cleanup — delete original task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting ${TASK_ID} got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:task_update_validation_fails_for_invalid_dates"
