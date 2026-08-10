#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE_A="Task A ${CASE_SUFFIX}"
TITLE_B="Task B ${CASE_SUFFIX}"
TITLE_C="Task C ${CASE_SUFFIX}"
BODY_A="/tmp/get_tasks_multiple_tasks_sorted_descending_body_a_${CASE_SUFFIX}.json"
BODY_B="/tmp/get_tasks_multiple_tasks_sorted_descending_body_b_${CASE_SUFFIX}.json"
BODY_C="/tmp/get_tasks_multiple_tasks_sorted_descending_body_c_${CASE_SUFFIX}.json"
HEADERS_A="/tmp/get_tasks_multiple_tasks_sorted_descending_headers_a_${CASE_SUFFIX}.txt"
HEADERS_B="/tmp/get_tasks_multiple_tasks_sorted_descending_headers_b_${CASE_SUFFIX}.txt"
HEADERS_C="/tmp/get_tasks_multiple_tasks_sorted_descending_headers_c_${CASE_SUFFIX}.txt"
RESP_A="/tmp/get_tasks_multiple_tasks_sorted_descending_resp_a_${CASE_SUFFIX}.json"
RESP_B="/tmp/get_tasks_multiple_tasks_sorted_descending_resp_b_${CASE_SUFFIX}.json"
RESP_C="/tmp/get_tasks_multiple_tasks_sorted_descending_resp_c_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_multiple_tasks_sorted_descending_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_multiple_tasks_sorted_descending_list_response_${CASE_SUFFIX}.json"
IDS_FILE="/tmp/get_tasks_multiple_tasks_sorted_descending_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS_FILE="/tmp/get_tasks_multiple_tasks_sorted_descending_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_multiple_tasks_sorted_descending_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_A" "$BODY_B" "$BODY_C" "$HEADERS_A" "$HEADERS_B" "$HEADERS_C" "$RESP_A" "$RESP_B" "$RESP_C" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$IDS_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create three tasks sequentially"
echo "PREREQ: creating Task A"
cat > "$BODY_A" <<EOF
{"task_title":"$TITLE_A","start_date":"2024-01-10","due_date":"2024-01-10","remarks":"order-a-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_A"
code_a=$(curl -sS -D "$HEADERS_A" -o "$RESP_A" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_A" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_a"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_A"
echo "RESPONSE_BODY:"
cat "$RESP_A"
[ "$code_a" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_a}"; exit 1; }

echo "PREREQ: creating Task C"
cat > "$BODY_C" <<EOF
{"task_title":"$TITLE_C","start_date":"2024-01-11","due_date":"2024-01-11","remarks":"order-c-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_C"
code_c=$(curl -sS -D "$HEADERS_C" -o "$RESP_C" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_C" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_c"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_C"
echo "RESPONSE_BODY:"
cat "$RESP_C"
[ "$code_c" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_c}"; exit 1; }

echo "PREREQ: creating Task B last so it is newest"
cat > "$BODY_B" <<EOF
{"task_title":"$TITLE_B","start_date":"2024-01-12","due_date":"2024-01-12","remarks":"order-b-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_B"
code_b=$(curl -sS -D "$HEADERS_B" -o "$RESP_B" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_B" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $code_b"
echo "RESPONSE_HEADERS:"
cat "$HEADERS_B"
echo "RESPONSE_BODY:"
cat "$RESP_B"
[ "$code_b" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code_b}"; exit 1; }
ID_A=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_A" | head -n 1)
ID_B=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_B" | head -n 1)
ID_C=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESP_C" | head -n 1)
printf '%s\n%s\n%s\n' "$ID_A" "$ID_B" "$ID_C" > "$IDS_FILE"

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert tasks appear in descending created order B, C, A"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$TITLE_A"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_A} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_B"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_B} in response"; exit 1; }
grep -F '"task_title":"'"$TITLE_C"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected ${TITLE_C} in response"; exit 1; }
pos_b=$(grep -bo '"task_title":"'"$TITLE_B"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
pos_c=$(grep -bo '"task_title":"'"$TITLE_C"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
pos_a=$(grep -bo '"task_title":"'"$TITLE_A"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
[ "$pos_b" -lt "$pos_c" ] || { echo "ASSERTION_FAILED: expected Task B before Task C"; exit 1; }
[ "$pos_c" -lt "$pos_a" ] || { echo "ASSERTION_FAILED: expected Task C before Task A"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_multiple_tasks_sorted_descending"
