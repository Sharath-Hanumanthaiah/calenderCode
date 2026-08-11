#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE_OLD="Sort Old ${CASE_SUFFIX}"
TITLE_MID="Sort Mid ${CASE_SUFFIX}"
TITLE_NEW="Sort New ${CASE_SUFFIX}"
BODY_OLD="/tmp/get_tasks_sorts_by_created_date_descending_body_old_${CASE_SUFFIX}.json"
BODY_MID="/tmp/get_tasks_sorts_by_created_date_descending_body_mid_${CASE_SUFFIX}.json"
BODY_NEW="/tmp/get_tasks_sorts_by_created_date_descending_body_new_${CASE_SUFFIX}.json"
HEADERS_OLD="/tmp/get_tasks_sorts_by_created_date_descending_headers_old_${CASE_SUFFIX}.txt"
HEADERS_MID="/tmp/get_tasks_sorts_by_created_date_descending_headers_mid_${CASE_SUFFIX}.txt"
HEADERS_NEW="/tmp/get_tasks_sorts_by_created_date_descending_headers_new_${CASE_SUFFIX}.txt"
RESP_OLD="/tmp/get_tasks_sorts_by_created_date_descending_resp_old_${CASE_SUFFIX}.json"
RESP_MID="/tmp/get_tasks_sorts_by_created_date_descending_resp_mid_${CASE_SUFFIX}.json"
RESP_NEW="/tmp/get_tasks_sorts_by_created_date_descending_resp_new_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/get_tasks_sorts_by_created_date_descending_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE="/tmp/get_tasks_sorts_by_created_date_descending_list_response_${CASE_SUFFIX}.json"
IDS_FILE="/tmp/get_tasks_sorts_by_created_date_descending_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS="/tmp/get_tasks_sorts_by_created_date_descending_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE="/tmp/get_tasks_sorts_by_created_date_descending_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_OLD" "$BODY_MID" "$BODY_NEW" "$HEADERS_OLD" "$HEADERS_MID" "$HEADERS_NEW" "$RESP_OLD" "$RESP_MID" "$RESP_NEW" "$LIST_HEADERS" "$LIST_RESPONSE" "$IDS_FILE" "$DELETE_HEADERS" "$DELETE_RESPONSE"
}
trap cleanup_files EXIT

echo "STEP: Given — create three tasks in old-to-new order"
cat > "$BODY_OLD" <<EOF
{"task_title":"$TITLE_OLD","start_date":"2024-10-01","due_date":"2024-10-01"}
EOF
echo "PREREQ: creating oldest task"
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
cat > "$BODY_MID" <<EOF
{"task_title":"$TITLE_MID","start_date":"2024-10-02","due_date":"2024-10-02"}
EOF
echo "PREREQ: creating middle task"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_MID"
code_mid=$(curl -sS -D "$HEADERS_MID" -o "$RESP_MID" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_MID" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_mid"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_MID"
echo "RESPONSE_BODY:"
cat "$RESP_MID"
[ "$code_mid" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_mid}"; exit 1; }
cat > "$BODY_NEW" <<EOF
{"task_title":"$TITLE_NEW","start_date":"2024-10-03","due_date":"2024-10-03"}
EOF
echo "PREREQ: creating newest task"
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
ID_MID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_MID" | head -n 1)
ID_NEW=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_NEW" | head -n 1)
printf '%s\n%s\n%s\n' "$ID_OLD" "$ID_MID" "$ID_NEW" > "$IDS_FILE"

echo "STEP: When — retrieve task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE"

echo "STEP: Then — assert descending created_date order newest to oldest"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
pos_new=$(grep -bo '"task_title":"'"$TITLE_NEW"'"' "$LIST_RESPONSE" | head -n 1 | cut -d: -f1)
pos_mid=$(grep -bo '"task_title":"'"$TITLE_MID"'"' "$LIST_RESPONSE" | head -n 1 | cut -d: -f1)
pos_old=$(grep -bo '"task_title":"'"$TITLE_OLD"'"' "$LIST_RESPONSE" | head -n 1 | cut -d: -f1)
[ "$pos_new" -lt "$pos_mid" ] || { echo "ASSERTION_FAILED: expected newest task before middle task"; exit 1; }
[ "$pos_mid" -lt "$pos_old" ] || { echo "ASSERTION_FAILED: expected middle task before oldest task"; exit 1; }

echo "STEP: Cleanup — delete created tasks"
while IFS= read -r task_id; do
  [ -n "$task_id" ] || continue
  echo "REQUEST_HEADERS: Accept: application/json"
  echo "REQUEST_BODY:"
  delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_RESPONSE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$task_id")
  echo "RESPONSE_STATUS: $delete_code"
  echo "RESPONSE_HEADERS:"
  cat "$DELETE_HEADERS"
  echo "RESPONSE_BODY:"
  cat "$DELETE_RESPONSE"
  [ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting ${task_id} got ${delete_code}"; exit 1; }
done < "$IDS_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_sorts_by_created_date_descending"
