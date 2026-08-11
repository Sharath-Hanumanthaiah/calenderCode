#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="Create Success ${CASE_SUFFIX}"
BODY_FILE="/tmp/task_creation_success_saves_and_displays_task_body_${CASE_SUFFIX}.json"
POST_HEADERS_FILE="/tmp/task_creation_success_saves_and_displays_task_post_headers_${CASE_SUFFIX}.txt"
POST_RESPONSE_FILE="/tmp/task_creation_success_saves_and_displays_task_post_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/task_creation_success_saves_and_displays_task_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/task_creation_success_saves_and_displays_task_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/task_creation_success_saves_and_displays_task_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/task_creation_success_saves_and_displays_task_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_FILE" "$POST_HEADERS_FILE" "$POST_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT
TASK_ID=""

echo "STEP: Given — prepare valid task creation payload"
cat > "$BODY_FILE" <<EOF
{"task_title":"$TASK_TITLE","task_description":"create-success-desc-${CASE_SUFFIX}","start_date":"2024-01-01","due_date":"2024-01-10","priority":"high","remarks":"create-success-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: valid task payload ready"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_FILE"

echo "STEP: When — create the task and then retrieve the task list"
post_code=$(curl -sS -D "$POST_HEADERS_FILE" -o "$POST_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $post_code"
echo "RESPONSE_HEADERS:"
cat "$POST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$POST_RESPONSE_FILE"
TASK_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$POST_RESPONSE_FILE" | head -n 1)

echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert task was created and appears in retrieval output"
[ "$post_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${post_code}"; exit 1; }
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected created task id ${TASK_ID} in task list"; exit 1; }
grep -F '"task_title":"'"$TASK_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected created task title in task list"; exit 1; }
grep -F '"task_description":"create-success-desc-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task_description in task list"; exit 1; }
grep -F '"start_date":"2024-01-01"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected start_date in task list"; exit 1; }
grep -F '"due_date":"2024-01-10"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due_date in task list"; exit 1; }
grep -F '"priority":"high"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected priority in task list"; exit 1; }
grep -F '"remarks":"create-success-remarks-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected remarks in task list"; exit 1; }

echo "STEP: Cleanup — delete created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting ${TASK_ID} got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:task_creation_success_saves_and_displays_task"
