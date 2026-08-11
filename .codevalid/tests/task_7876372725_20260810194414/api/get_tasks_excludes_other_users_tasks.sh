#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="Only Demo User ${CASE_SUFFIX}"
CREATE_BODY="/tmp/get_tasks_excludes_other_users_tasks_create_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/get_tasks_excludes_other_users_tasks_create_headers_${CASE_SUFFIX}.txt"
CREATE_RESPONSE="/tmp/get_tasks_excludes_other_users_tasks_create_response_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/get_tasks_excludes_other_users_tasks_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/get_tasks_excludes_other_users_tasks_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/get_tasks_excludes_other_users_tasks_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/get_tasks_excludes_other_users_tasks_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$CREATE_BODY" "$CREATE_HEADERS" "$CREATE_RESPONSE" "$LIST_HEADERS" "$LIST_RESPONSE" "$DELETE_HEADERS" "$DELETE_RESPONSE"
}
trap cleanup_files EXIT
TASK_ID=""

echo "STEP: Given — create a demo-user task and rely on API user filter semantics"
cat > "$CREATE_BODY" <<EOF
{"task_title":"$TASK_TITLE","task_description":"demo-only-desc-${CASE_SUFFIX}","start_date":"2024-09-01","due_date":"2024-09-02","priority":"medium","remarks":"demo-only-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: creating a task that should be visible only for demo-user"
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

echo "STEP: When — retrieve tasks list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert response contains only demo-user-owned tasks"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected created task id ${TASK_ID} in task list"; exit 1; }
grep -F '"user_id":"demo-user"' "$LIST_RESPONSE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected user_id demo-user in task list"; exit 1; }
if grep -F '"user_id":"other-user"' "$LIST_RESPONSE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: task list should not include other-user tasks"
  exit 1
fi

echo "STEP: Cleanup — delete created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting ${TASK_ID} got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_excludes_other_users_tasks"
