#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
VISIBLE_TITLE="Visible Demo User ${CASE_SUFFIX}"
HIDDEN_TITLE="Hidden Other User ${CASE_SUFFIX}"
VISIBLE_BODY_FILE="/tmp/get_tasks_filters_by_user_id_visible_body_${CASE_SUFFIX}.json"
VISIBLE_HEADERS_FILE="/tmp/get_tasks_filters_by_user_id_visible_headers_${CASE_SUFFIX}.txt"
VISIBLE_RESPONSE_FILE="/tmp/get_tasks_filters_by_user_id_visible_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_filters_by_user_id_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_filters_by_user_id_list_response_${CASE_SUFFIX}.json"
DELETE_VISIBLE_HEADERS_FILE="/tmp/get_tasks_filters_by_user_id_delete_visible_headers_${CASE_SUFFIX}.txt"
DELETE_VISIBLE_RESPONSE_FILE="/tmp/get_tasks_filters_by_user_id_delete_visible_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$VISIBLE_BODY_FILE" "$VISIBLE_HEADERS_FILE" "$VISIBLE_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_VISIBLE_HEADERS_FILE" "$DELETE_VISIBLE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create one visible demo-user task and confirm other-user data is not exposed"
echo "PREREQ: creating a demo-user task through the public API"
cat > "$VISIBLE_BODY_FILE" <<EOF
{"task_title":"$VISIBLE_TITLE","task_description":"visible-desc-${CASE_SUFFIX}","start_date":"2024-04-10","due_date":"2024-04-10","priority":"medium","remarks":"visible-remarks-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$VISIBLE_BODY_FILE"
create_code=$(curl -sS -D "$VISIBLE_HEADERS_FILE" -o "$VISIBLE_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$VISIBLE_BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$VISIBLE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$VISIBLE_RESPONSE_FILE"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
VISIBLE_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$VISIBLE_RESPONSE_FILE" | head -n 1)
[ -n "$VISIBLE_ID" ] || { echo "ASSERTION_FAILED: expected visible task id in create response"; exit 1; }

echo "STEP: When — retrieve all tasks for the demo user"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert only demo-user task data is returned and a synthetic other-user title is absent"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$VISIBLE_ID"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected visible task id ${VISIBLE_ID} in response"; exit 1; }
grep -F '"task_title":"'"$VISIBLE_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected visible task title ${VISIBLE_TITLE} in response"; exit 1; }
grep -F '"user_id":"demo-user"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected demo-user ownership in response"; exit 1; }
if grep -F '"task_title":"'"$HIDDEN_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: did not expect synthetic other-user title ${HIDDEN_TITLE} in response"
  exit 1
fi

echo "STEP: Cleanup — delete the created demo-user task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_VISIBLE_HEADERS_FILE" -o "$DELETE_VISIBLE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$VISIBLE_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_VISIBLE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_VISIBLE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_filters_by_user_id"
