#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-invalid-scope-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_malformed_scope_treats_as_normal_delete-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_malformed_scope_treats_as_normal_delete-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_malformed_scope_treats_as_normal_delete-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_malformed_scope_treats_as_normal_delete-delete-body-${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/delete_malformed_scope_treats_as_normal_delete-get-headers-${CASE_SUFFIX}.txt"
GET_BODY="/tmp/delete_malformed_scope_treats_as_normal_delete-get-body-${CASE_SUFFIX}.json"
TASK_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a non-recurring task for malformed scope testing"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"invalid scope test","start_date":"2026-08-30","due_date":"2026-08-31","priority":"medium","remarks":"scope invalid should fall through"}' "$TASK_TITLE")
echo "PREREQ: creating standalone task via POST /api/v1/tasks"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY: $CREATE_BODY_JSON"
create_code=$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' \
  -X POST "$BASE_URL/api/v1/tasks" \
  -H 'Content-Type: application/json' \
  --data "$CREATE_BODY_JSON")
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
TASK_ID=$(jq -r '.id' "$CREATE_BODY")
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete with unrecognized scope value"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=invalid")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify normal single-task deletion occurs"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Task deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task deleted successfully message"; exit 1; }
jq -e --arg id "$TASK_ID" '.deletedTask.id == $id' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTask.id to match created task"; exit 1; }
get_code=$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID")
echo "PREREQ: verify task is no longer readable"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 after deletion got ${get_code}"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because task was deleted"

echo "CODEVALID_TEST_ASSERTION_OK:delete_malformed_scope_treats_as_normal_delete"
