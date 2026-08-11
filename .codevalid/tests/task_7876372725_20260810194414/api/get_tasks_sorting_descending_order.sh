#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TITLE_A="Sorting Task A ${CASE_SUFFIX}"
TITLE_B="Sorting Task B ${CASE_SUFFIX}"
TITLE_C="Sorting Task C ${CASE_SUFFIX}"
BODY_A_FILE="/tmp/get_tasks_sorting_descending_order_body_a_${CASE_SUFFIX}.json"
BODY_B_FILE="/tmp/get_tasks_sorting_descending_order_body_b_${CASE_SUFFIX}.json"
BODY_C_FILE="/tmp/get_tasks_sorting_descending_order_body_c_${CASE_SUFFIX}.json"
HEADERS_A_FILE="/tmp/get_tasks_sorting_descending_order_headers_a_${CASE_SUFFIX}.txt"
HEADERS_B_FILE="/tmp/get_tasks_sorting_descending_order_headers_b_${CASE_SUFFIX}.txt"
HEADERS_C_FILE="/tmp/get_tasks_sorting_descending_order_headers_c_${CASE_SUFFIX}.txt"
RESPONSE_A_FILE="/tmp/get_tasks_sorting_descending_order_response_a_${CASE_SUFFIX}.json"
RESPONSE_B_FILE="/tmp/get_tasks_sorting_descending_order_response_b_${CASE_SUFFIX}.json"
RESPONSE_C_FILE="/tmp/get_tasks_sorting_descending_order_response_c_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_sorting_descending_order_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_sorting_descending_order_list_response_${CASE_SUFFIX}.json"
IDS_FILE="/tmp/get_tasks_sorting_descending_order_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS_FILE="/tmp/get_tasks_sorting_descending_order_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_sorting_descending_order_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_A_FILE" "$BODY_B_FILE" "$BODY_C_FILE" "$HEADERS_A_FILE" "$HEADERS_B_FILE" "$HEADERS_C_FILE" "$RESPONSE_A_FILE" "$RESPONSE_B_FILE" "$RESPONSE_C_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$IDS_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create three tasks in sequence to establish descending created_date order"
for suffix in A B C; do
  eval title=\$TITLE_${suffix}
  eval body_file=\$BODY_${suffix}_FILE
  eval headers_file=\$HEADERS_${suffix}_FILE
  eval response_file=\$RESPONSE_${suffix}_FILE
  echo "PREREQ: creating task ${suffix}"
  cat > "$body_file" <<EOF
{"task_title":"$title","task_description":"sorting-${suffix}-desc-${CASE_SUFFIX}","start_date":"2024-01-1${suffix#?}","due_date":"2024-01-1${suffix#?}","priority":"medium","remarks":"sorting-${suffix}-remarks-${CASE_SUFFIX}"}
EOF
  case "$suffix" in
    A)
      cat > "$body_file" <<EOF
{"task_title":"$TITLE_A","task_description":"sorting-a-desc-${CASE_SUFFIX}","start_date":"2024-01-10","due_date":"2024-01-10","priority":"low","remarks":"sorting-a-remarks-${CASE_SUFFIX}"}
EOF
      ;;
    B)
      cat > "$body_file" <<EOF
{"task_title":"$TITLE_B","task_description":"sorting-b-desc-${CASE_SUFFIX}","start_date":"2024-01-15","due_date":"2024-01-15","priority":"high","remarks":"sorting-b-remarks-${CASE_SUFFIX}"}
EOF
      ;;
    C)
      cat > "$body_file" <<EOF
{"task_title":"$TITLE_C","task_description":"sorting-c-desc-${CASE_SUFFIX}","start_date":"2024-01-12","due_date":"2024-01-12","priority":"medium","remarks":"sorting-c-remarks-${CASE_SUFFIX}"}
EOF
      ;;
  esac
  echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
  echo "REQUEST_BODY:"
  cat "$body_file"
  code=$(curl -sS -D "$headers_file" -o "$response_file" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$body_file" "$BASE_URL/api/v1/tasks")
  echo "RESPONSE_STATUS: $code"
  echo "RESPONSE_HEADERS:"
  cat "$headers_file"
  echo "RESPONSE_BODY:"
  cat "$response_file"
  [ "$code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code}"; exit 1; }
done
ID_A=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESPONSE_A_FILE" | head -n 1)
ID_B=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESPONSE_B_FILE" | head -n 1)
ID_C=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$RESPONSE_C_FILE" | head -n 1)
[ -n "$ID_A" ] || { echo "ASSERTION_FAILED: expected task A id"; exit 1; }
[ -n "$ID_B" ] || { echo "ASSERTION_FAILED: expected task B id"; exit 1; }
[ -n "$ID_C" ] || { echo "ASSERTION_FAILED: expected task C id"; exit 1; }
printf '%s\n%s\n%s\n' "$ID_A" "$ID_B" "$ID_C" > "$IDS_FILE"

echo "STEP: When — retrieve all tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert newest created task appears first followed by the older tasks"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
pos_b=$(grep -bo '"task_title":"'"$TITLE_B"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
pos_c=$(grep -bo '"task_title":"'"$TITLE_C"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
pos_a=$(grep -bo '"task_title":"'"$TITLE_A"'"' "$LIST_RESPONSE_FILE" | head -n 1 | cut -d: -f1)
[ -n "$pos_b" ] || { echo "ASSERTION_FAILED: expected task B position in response"; exit 1; }
[ -n "$pos_c" ] || { echo "ASSERTION_FAILED: expected task C position in response"; exit 1; }
[ -n "$pos_a" ] || { echo "ASSERTION_FAILED: expected task A position in response"; exit 1; }
[ "$pos_b" -lt "$pos_c" ] || { echo "ASSERTION_FAILED: expected task B before task C in descending order"; exit 1; }
[ "$pos_c" -lt "$pos_a" ] || { echo "ASSERTION_FAILED: expected task C before task A in descending order"; exit 1; }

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

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_sorting_descending_order"
