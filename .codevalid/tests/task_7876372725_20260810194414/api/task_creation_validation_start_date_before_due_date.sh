#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="Invalid Date Create ${CASE_SUFFIX}"
BODY_FILE="/tmp/task_creation_validation_start_date_before_due_date_body_${CASE_SUFFIX}.json"
POST_HEADERS_FILE="/tmp/task_creation_validation_start_date_before_due_date_post_headers_${CASE_SUFFIX}.txt"
POST_RESPONSE_FILE="/tmp/task_creation_validation_start_date_before_due_date_post_response_${CASE_SUFFIX}.json"
LIST_HEADERS_FILE="/tmp/task_creation_validation_start_date_before_due_date_list_headers_${CASE_SUFFIX}.txt"
LIST_RESPONSE_FILE="/tmp/task_creation_validation_start_date_before_due_date_list_response_${CASE_SUFFIX}.json"
cleanup_files() {
  rm -f "$BODY_FILE" "$POST_HEADERS_FILE" "$POST_RESPONSE_FILE" "$LIST_HEADERS_FILE" "$LIST_RESPONSE_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare invalid create payload where due_date is before start_date"
cat > "$BODY_FILE" <<EOF
{"task_title":"$TASK_TITLE","task_description":"invalid-date-create-${CASE_SUFFIX}","start_date":"2024-01-10","due_date":"2024-01-05","priority":"medium","remarks":"invalid-remarks-${CASE_SUFFIX}"}
EOF
echo "PREREQ: invalid task payload ready"
echo "REQUEST_HEADERS: Content-Type: application/json | Accept: application/json"
echo "REQUEST_BODY:"
cat "$BODY_FILE"

echo "STEP: When — submit invalid task creation request"
post_code=$(curl -sS -D "$POST_HEADERS_FILE" -o "$POST_RESPONSE_FILE" -w '%{http_code}' -H 'Content-Type: application/json' -H 'Accept: application/json' -X POST --data-binary @"$BODY_FILE" "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $post_code"
echo "RESPONSE_HEADERS:"
cat "$POST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$POST_RESPONSE_FILE"

echo "STEP: Then — assert create is rejected and task was not saved"
[ "$post_code" = "400" ] || { echo "ASSERTION_FAILED: expected HTTP 400 got ${post_code}"; exit 1; }
grep -F 'Due date must be on or after the start date' "$POST_RESPONSE_FILE" >/dev/null 2>&1 || { echo "ASSERTION_FAILED: expected validation error message in create response"; exit 1; }
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code=$(curl -sS -D "$LIST_HEADERS_FILE" -o "$LIST_RESPONSE_FILE" -w '%{http_code}' -H 'Accept: application/json' "$BASE_URL/api/v1/tasks")
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS_FILE"
echo "RESPONSE_BODY:"
cat "$LIST_RESPONSE_FILE"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
if grep -F '"task_title":"'"$TASK_TITLE"'"' "$LIST_RESPONSE_FILE" >/dev/null 2>&1; then
  echo "ASSERTION_FAILED: rejected task title ${TASK_TITLE} should not appear in task list"
  exit 1
fi

echo "STEP: Cleanup — no stateful cleanup required because create was rejected"
echo "CODEVALID_TEST_ASSERTION_OK:task_creation_validation_start_date_before_due_date"
