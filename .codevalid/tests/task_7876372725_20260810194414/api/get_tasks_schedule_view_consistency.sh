#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE_1="Schedule Task 1 ${CASE_SUFFIX}"
TITLE_2="Schedule Task 2 ${CASE_SUFFIX}"
TITLE_3="Schedule Task 3 ${CASE_SUFFIX}"
BODY_1="/tmp/get_tasks_schedule_view_consistency_body_1_${CASE_SUFFIX}.json"
BODY_2="/tmp/get_tasks_schedule_view_consistency_body_2_${CASE_SUFFIX}.json"
BODY_3="/tmp/get_tasks_schedule_view_consistency_body_3_${CASE_SUFFIX}.json"
HEADERS_1="/tmp/get_tasks_schedule_view_consistency_headers_1_${CASE_SUFFIX}.txt"
HEADERS_2="/tmp/get_tasks_schedule_view_consistency_headers_2_${CASE_SUFFIX}.txt"
HEADERS_3="/tmp/get_tasks_schedule_view_consistency_headers_3_${CASE_SUFFIX}.txt"
RESP_1="/tmp/get_tasks_schedule_view_consistency_resp_1_${CASE_SUFFIX}.json"
RESP_2="/tmp/get_tasks_schedule_view_consistency_resp_2_${CASE_SUFFIX}.json"
RESP_3="/tmp/get_tasks_schedule_view_consistency_resp_3_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_schedule_view_consistency_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_schedule_view_consistency_list_response_${CASE_SUFFIX}.json"
IDS_FILE="/tmp/get_tasks_schedule_view_consistency_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS_FILE="/tmp/get_tasks_schedule_view_consistency_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_schedule_view_consistency_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_1" "$BODY_2" "$BODY_3" "$HEADERS_1" "$HEADERS_2" "$HEADERS_3" "$RESP_1" "$RESP_2" "$RESP_3" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$IDS_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create three scheduled tasks"
echo "PREREQ: creating first scheduled task"
cat > "$BODY_1" <<EOF
{"task_title":"$TITLE_1","start_date":"2024-01-15","due_date":"2024-01-15","priority":"low","remarks":"slot-1-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_1"
code_1=$(curl -sS -D "$HEADERS_1" -o "$RESP_1" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_1" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_1"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_1"
echo "RESPONSE_BODY:"
cat "$RESP_1"
[ "$code_1" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_1}"; exit 1; }

echo "PREREQ: creating second scheduled task"
cat > "$BODY_2" <<EOF
{"task_title":"$TITLE_2","start_date":"2024-01-16","due_date":"2024-01-16","priority":"medium","remarks":"slot-2-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_2"
code_2=$(curl -sS -D "$HEADERS_2" -o "$RESP_2" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_2" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_2"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_2"
echo "RESPONSE_BODY:"
cat "$RESP_2"
[ "$code_2" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_2}"; exit 1; }

echo "PREREQ: creating third scheduled task"
cat > "$BODY_3" <<EOF
{"task_title":"$TITLE_3","start_date":"2024-01-17","due_date":"2024-01-17","priority":"high","remarks":"slot-3-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_3"
code_3=$(curl -sS -D "$HEADERS_3" -o "$RESP_3" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_3" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_3"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_3"
echo "RESPONSE_BODY:"
cat "$RESP_3"
[ "$code_3" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_3}"; exit 1; }
printf '%s\n%s\n%s\n' "$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_1" | head -n 1)" "$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_2" | head -n 1)" "$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_3" | head -n 1)" > "$IDS_FILE"

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert tasks include date fields needed for schedule view"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$TITLE_1"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_1} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_2"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_2} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_3"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_3} in response"; exit 1; }
grep -F '"start_date":"2024-01-15"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected start_date 2024-01-15"; exit 1; }
grep -F '"due_date":"2024-01-15"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due_date 2024-01-15"; exit 1; }
grep -F '"start_date":"2024-01-16"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected start_date 2024-01-16"; exit 1; }
grep -F '"due_date":"2024-01-16"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due_date 2024-01-16"; exit 1; }
grep -F '"start_date":"2024-01-17"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected start_date 2024-01-17"; exit 1; }
grep -F '"due_date":"2024-01-17"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due_date 2024-01-17"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_schedule_view_consistency"
