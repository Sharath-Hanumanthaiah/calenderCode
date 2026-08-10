#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
INVALID_TITLE="Invalid Date Task ${CASE_SUFFIX}"
VALID_TITLE="Valid Date Task ${CASE_SUFFIX}"
INVALID_BODY_FILE="/tmp/get_tasks_valid_date_order_preserved_invalid_body_${CASE_SUFFIX}.json"
INVALID_HEADERS_FILE="/tmp/get_tasks_valid_date_order_preserved_invalid_headers_${CASE_SUFFIX}.txt"
INVALID_RESPONSE_FILE="/tmp/get_tasks_valid_date_order_preserved_invalid_response_${CASE_SUFFIX}.json"
VALID_BODY_FILE="/tmp/get_tasks_valid_date_order_preserved_valid_body_${CASE_SUFFIX}.json"
VALID_HEADERS_FILE="/tmp/get_tasks_valid_date_order_preserved_valid_headers_${CASE_SUFFIX}.txt"
VALID_RESPONSE_FILE="/tmp/get_tasks_valid_date_order_preserved_valid_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/get_tasks_valid_date_order_preserved_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/get_tasks_valid_date_order_preserved_list_response_${CASE_SUFFIX}.json"
DELETE_HEADERS_FILE="/tmp/get_tasks_valid_date_order_preserved_delete_headers_${CASE_SUFFIX}.txt"
DELETE_RESPONSE_FILE="/tmp/get_tasks_valid_date_order_preserved_delete_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$INVALID_BODY_FILE" "$INVALID_HEADERS_FILE" "$INVALID_RESPONSE_FILE" "$VALID_BODY_FILE" "$VALID_HEADERS_FILE" "$VALID_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE" "$DELETE_HEADERS_FILE" "$DELETE_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — attempt invalid create then create valid task"
echo "PREREQ: posting invalid date order"
cat > "$INVALID_BODY_FILE" <<EOF
{"task_title":"$INVALID_TITLE","start_date":"2024-01-16","due_date":"2024-01-15","priority":"medium","remarks":"invalid-order-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$INVALID_BODY_FILE"
invalid_code=$(curl -sS -D "$INVALID_HEADERS_FILE" -o "$INVALID_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$INVALID_BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $invalid_code"
echo "RESPONSE_HEADERS:"
cat "$INVALID_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$INVALID_RESPONSE_FILE"
[ "$invalid_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${invalid_code}"; exit 1; }
grep -F 'Due date must be on or after the start date' "$INVALID_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected due-date validation message"; exit 1; }

echo "PREREQ: posting valid task"
cat > "$VALID_BODY_FILE" <<EOF
{"task_title":"$VALID_TITLE","start_date":"2024-01-15","due_date":"2024-01-16","priority":"high","remarks":"valid-order-${CASE_SUFFIX}"}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$VALID_BODY_FILE"
valid_code=$(curl -sS -D "$VALID_HEADERS_FILE" -o "$VALID_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$VALID_BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $valid_code"
echo "RESPONSE_HEADERS:"
cat "$VALID_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$VALID_RESPONSE_FILE"
[ "$valid_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${valid_code}"; exit 1; }
TASK_ID=$(sed -n 's/.*"id":"\([^"]*\)".*/\1/p' "$VALID_RESPONSE_FILE" | head -n 1)
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected valid task id"; exit 1; }

echo "STEP: When — request the task list"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"

echo "STEP: Then — assert valid task exists and invalid task does not"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"task_title":"'"$VALID_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected valid title ${VALID_TITLE}"; exit 1; }
if grep -F '"task_title":"'"$INVALID_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: invalid title ${INVALID_TITLE} should not appear"
  exit 1
fi

echo "STEP: Cleanup — delete valid task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS_FILE" -o "$DELETE_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$DELETE_RESPONSE_FILE"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_valid_date_order_preserved"
