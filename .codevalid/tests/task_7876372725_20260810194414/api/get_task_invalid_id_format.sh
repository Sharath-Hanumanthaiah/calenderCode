#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_invalid_id_format"
MALFORMED_ID="!!invalid-id!!-${CASE_SUFFIX}"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — use a malformed id value that is not present in the store"
echo "PREREQ: no setup needed because the API uses the path parameter as a raw string"

echo "STEP: When — request a task with the malformed id"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$MALFORMED_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify malformed ids still return task not found rather than a server error"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${get_code}"; exit 1; }
grep -F '"error":"Task not found"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found error body for malformed id"; exit 1; }

echo "STEP: Cleanup — no stateful cleanup required"
echo "CODEVALID_TEST_ASSERTION_OK:get_task_invalid_id_format"
