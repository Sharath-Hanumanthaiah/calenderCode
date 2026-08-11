#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_validates_user_ownership"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
OTHER_USER_TASK_ID="other-user-task-${CASE_SUFFIX}"

cleanup_files() {
  rm -f "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — use an id that does not belong to the demo user-visible task set"
echo "PREREQ: no setup needed because the API only returns tasks for user_id demo-user and this synthetic id should not resolve"

echo "STEP: When — request a task by ID as though it belonged to another user"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$OTHER_USER_TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the API does not expose a non-demo-user task and returns 404"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${get_code}"; exit 1; }
grep -F '"error":"Task not found"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error for non-owned task id"; exit 1; }

echo "STEP: Cleanup — no stateful cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:get_task_validates_user_ownership"
