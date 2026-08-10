#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE_OLD="Happy Path Older ${CASE_SUFFIX}"
TITLE_NEW="Happy Path Newer ${CASE_SUFFIX}"
BODY_OLD="/tmp/get_tasks_happy_path_body_old_${CASE_SUFFIX}.json"
BODY_NEW="/tmp/get_tasks_happy_path_body_new_${CASE_SUFFIX}.json"
HEADERS_OLD="/tmp/get_tasks_happy_path_headers_old_${CASE_SUFFIX}.txt"
HEADERS_NEW="/tmp/get_tasks_happy_path_headers_new_${CASE_SUFFIX}.txt"
RESP_OLD="/tmp/get_tasks_happy_path_resp_old_${CASE_SUFFIX}.json"
RESP_NEW="/tmp/get_tasks_happy_path_resp_new_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_happy_path_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_happy_path_list_response_${CASE_SUFFIX}.json"
IDS_FILE="/tmp/get_tasks_happy_path_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS_FILE="/tmp/get_tasks_happy_path_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_happy_path_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_OLD" "$BODY_NEW" "$HEADERS_OLD" "$HEADERS_NEW" "$RESP_OLD" "$RESP_NEW" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$IDS_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create two demo-user tasks with distinct creation order"
echo "PREREQ: creating the older task first"
cat > "$BODY_OLD" <<EOF
{"task_title":"$TITLE_OLD","task_description":"older-desc-${CASE_SUFFIX}","start_date":"2024-01-10","due_date":"2024-01-10","priority":"low","remarks":"older-remarks-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_OLD"
code_old=$(curl -sS -D "$HEADERS_OLD" -o "$RESP_OLD" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_OLD" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_old"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_OLD"
echo "RESPONSE_BODY:"
cat "$RESP_OLD"
[ "$code_old" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_old}"; exit 1; }

echo "PREREQ: creating the newer task second"
cat > "$BODY_NEW" <<EOF
{"task_title":"$TITLE_NEW","task_description":"newer-desc-${CASE_SUFFIX}","start_date":"2024-01-15","due_date":"2024-01-15","priority":"high","remarks":"newer-remarks-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_NEW"
code_new=$(curl -sS -D "$HEADERS_NEW" -o "$RESP_NEW" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_NEW" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_new"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_NEW"
echo "RESPONSE_BODY:"
cat "$RESP_NEW"
[ "$code_new" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_new}"; exit 1; }
ID_OLD=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_OLD" | head -n 1)
ID_NEW=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_NEW" | head -n 1)
[ -n "$ID_OLD" ] || { echo "ASSERTION_FAILED: expected created id for older task"; exit 1; }
[ -n "$ID_NEW" ] || { echo "ASSERTION_FAILED: expected created id for newer task"; exit 1; }
printf '%s\n%s\n' "$ID_OLD" "$ID_NEW" > "$IDS_FILE"

echo "STEP: When — retrieve all tasks for the demo user"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert both tasks are returned newest first with expected fields"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$ID_OLD"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected older task id ${ID_OLD} in response"; exit 1; }
grep -F '"id":"'"$ID_NEW"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected newer task id ${ID_NEW} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_OLD"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected older task title ${TITLE_OLD} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_NEW"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected newer task title ${TITLE_NEW} in response"; exit 1; }
pos_new=$(grep -bo '"task_title":"'"$TITLE_NEW"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
pos_old=$(grep -bo '"task_title":"'"$TITLE_OLD"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
[ -n "$pos_new" ] || { echo "ASSERTION_FAILED: expected to find newer task position in response"; exit 1; }
[ -n "$pos_old" ] || { echo "ASSERTION_FAILED: expected to find older task position in response"; exit 1; }
[ "$pos_new" -lt "$pos_old" ] || { echo "ASSERTION_FAILED: expected newer task before older task in descending created_date order"; exit 1; }
grep -F '"task_description":"older-desc-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected older task_description in response"; exit 1; }
grep -F '"task_description":"newer-desc-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected newer task_description in response"; exit 1; }
grep -F '"priority":"low"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected low priority in response"; exit 1; }
grep -F '"priority":"high"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected high priority in response"; exit 1; }
grep -F '"remarks":"older-remarks-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected older remarks in response"; exit 1; }
grep -F '"remarks":"newer-remarks-'"$CASE_SUFFIX"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected newer remarks in response"; exit 1; }
grep -F '"user_id":"demo-user"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected demo-user ownership in response"; exit 1; }
grep -F '"created_date":"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected created_date fields in response"; exit 1; }

echo "STEP: Cleanup — delete created tasks"
while IFS= read -r task_id; do
  [ -n "$task_id" ] || continue
  echo "REQUEST_HEADERS: Accept: application/json"
  echo "REQUEST_BODY:"
  delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$task_id")
  echo "RESPONSE_STATUS: $delete_code"
  echo "RESPONSE_HEADERS:"
  cat "$DELETE_HEADERS_FILE"
  echo "RESPONSE_BODY:"
  cat "$DELETE_RESPONSE_FILE"
  [ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting ${task_id} got ${delete_code}"; exit 1; }
done < "$IDS_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_happy_path"
