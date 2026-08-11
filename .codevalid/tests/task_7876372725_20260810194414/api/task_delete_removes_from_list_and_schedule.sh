#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="Delete Me ${CASE_SUFFIX}"
CREATE_BODY="/tmp/task_delete_removes_from_list_and_schedule_create_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/task_delete_removes_from_list_and_schedule_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/task_delete_removes_from_list_and_schedule_create_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/task_delete_removes_from_list_and_schedule_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/task_delete_removes_from_list_and_schedule_delete_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/task_delete_removes_from_list_and_schedule_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/task_delete_removes_from_list_and_schedule_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE"
}
trap cleanup_files EXIT
TASK_ID=""

echo "STEP: Given — create a task to delete"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$TASK_TITLE","task_description":"delete-desc-${CASE_SUFFIX}","start_date":"2024-04-01","due_date":"2024-04-02","priority":"medium","remarks":"delete-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: creating task targeted for deletion"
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

echo "STEP: When — delete the task and then retrieve task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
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

echo "STEP: Then — assert task is removed from retrieval"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: deleted task id ${TASK_ID} should not appear in task list"
  exit 1
fi
if grep -F '"task_title":"'"$TASK_TITLE"'"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: deleted task title ${TASK_TITLE} should not appear in task list"
  exit 1
fi

echo "STEP: Cleanup — no further cleanup required because task was deleted in When"
echo "CODEVALID_TEST_ASSERTION_OK:task_delete_removes_from_list_and_schedule"
