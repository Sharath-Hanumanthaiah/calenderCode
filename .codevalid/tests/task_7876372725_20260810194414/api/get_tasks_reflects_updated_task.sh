#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
OLD_TITLE="Old Title ${CASE_SUFFIX}"
NEW_TITLE="New Title ${CASE_SUFFIX}"
CREATE_BODY_FILE="/tmp/get_tasks_reflects_updated_task_create_body_${CASE_SUFFIX}.json"
CREATE_HEADERS_FILE="/tmp/get_tasks_reflects_updated_task_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE_FILE="/tmp/get_tasks_reflects_updated_task_create_response_${CASE_SUFFIX}.json"
UPDATE_BODY_FILE="/tmp/get_tasks_reflects_updated_task_update_body_${CASE_SUFFIX}.json"
UPDATE_HEADERS_FILE="/tmp/get_tasks_reflects_updated_task_update_headers_${CASE_SUFFIX}.txt"
UPDATE_RESPONSE_FILE="/tmp/get_tasks_reflects_updated_task_update_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_reflects_updated_task_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_reflects_updated_task_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_reflects_updated_task_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_reflects_updated_task_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY_FILE" "$CREATE_HEADERS_FILE" "$CREATE_RESPONSE_FILE" "$UPDATE_BODY_FILE" "$UPDATE_HEADERS_FILE" "$UPDATE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task and update its title"
echo "PREREQ: creating the original task"
cat > "$CREATE_BODY_FILE" <<EOF
{"task_title":"$OLD_TITLE","task_description":"updated-task-old-desc-${CASE_SUFFIX}","start_date":"2024-06-10","due_date":"2024-06-11","priority":"low","remarks":"updated-task-old-remarks-${CASE_SUFFIX}"}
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
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "PREREQ: updating the task title through PUT"
cat > "$UPDATE_BODY_FILE" <<EOF
{"task_title":"$NEW_TITLE","task_description":"updated-task-new-desc-${CASE_SUFFIX}","start_date":"2024-06-12","due_date":"2024-06-13","priority":"high","remarks":"updated-task-new-remarks-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_BODY_FILE"
update_code=$(curl -sS -D "$UPDATE_HEADERS_FILE" -o "$UPDATE_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X PUT --data-binary @"$UPDATE_BODY_FILE" "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$UPDATE_RESPONSE_FILE"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }

echo "STEP: When — retrieve all tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert the updated task values are returned"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected task id ${TASK_ID} in response"; exit 1; }
grep -F '"task_title":"'"$NEW_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated task_title ${NEW_TITLE} in response"; exit 1; }
if grep -F '"task_title":"'"$OLD_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: did not expect old task_title ${OLD_TITLE} in response"
  exit 1
fi
grep -F '"task_description":"updated-task-new-desc-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated task_description in response"; exit 1; }
grep -F '"start_date":"2024-06-12"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated start_date in response"; exit 1; }
grep -F '"due_date":"2024-06-13"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated due_date in response"; exit 1; }
grep -F '"priority":"high"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated priority high in response"; exit 1; }
grep -F '"remarks":"updated-task-new-remarks-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected updated remarks in response"; exit 1; }

echo "STEP: Cleanup — delete the updated task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_reflects_updated_task"
