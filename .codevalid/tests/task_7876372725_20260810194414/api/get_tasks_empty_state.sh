#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE="Empty State Cleanup ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_empty_state_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_empty_state_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_empty_state_create_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_empty_state_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_empty_state_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_empty_state_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_empty_state_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — ensure no matching demo-user task exists for this unique test title"
echo "PREREQ: creating a unique task and then deleting it so the list is empty for this test data"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$TITLE","task_description":"empty-state-desc-${CASE_SUFFIX}","start_date":"2024-03-01","due_date":"2024-03-01","priority":"low","remarks":"empty-state-remarks-${CASE_SUFFIX}"}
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
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected task id in create response"; exit 1; }

echo "PREREQ: deleting the created task to reach empty state"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "STEP: When — retrieve all tasks for the demo user"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert the unique task is absent and the response is an array"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '[' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected JSON array response"; exit 1; }
if grep -F '"task_title":"'"$TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: did not expect deleted unique task title ${TITLE} in response"
  exit 1
fi

echo "STEP: Cleanup — no additional cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_empty_state"
