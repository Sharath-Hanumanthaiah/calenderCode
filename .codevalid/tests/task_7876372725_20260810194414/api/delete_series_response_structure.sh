#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-series-structure-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_series_response_structure-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_series_response_structure-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_series_response_structure-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_series_response_structure-delete-body-${CASE_SUFFIX}.json"
TASK_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series whose delete response shape can be asserted"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"series response shape test","start_date":"2026-09-12","due_date":"2026-09-12","priority":"high","remarks":"validate series delete response","recurrence":{"frequency":"daily","interval":1,"count":3}}' "$TASK_TITLE")
echo "PREREQ: creating recurring series via POST /api/v1/tasks"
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
TASK_ID=$(jq -r '.[0].id' "$CREATE_BODY")
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created recurring task id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the series with scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify successful series delete response structure"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '
  .message == "Recurring series deleted successfully"
  and (.deletedCount | type == "number")
  and (.deletedTasks | type == "array")
  and (.deletedTasks | length == .deletedCount)
  and (all(.deletedTasks[]; has("id") and has("task_title") and has("user_id")))
' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected series delete response structure with message, deletedCount, and deletedTasks"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — no cleanup required because series was deleted"

echo "CODEVALID_TEST_ASSERTION_OK:delete_series_response_structure"
