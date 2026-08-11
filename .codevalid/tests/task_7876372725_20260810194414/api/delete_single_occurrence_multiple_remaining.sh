#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="delete-occurrence-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_single_occurrence_multiple_remaining-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_single_occurrence_multiple_remaining-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_single_occurrence_multiple_remaining-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_single_occurrence_multiple_remaining-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_single_occurrence_multiple_remaining-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_single_occurrence_multiple_remaining-list-body-${CASE_SUFFIX}.json"
DELETE_ID=""
KEEP_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series with more than two occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"delete one occurrence from series","start_date":"2026-08-10","due_date":"2026-08-11","priority":"medium","remarks":"occurrence deletion case","recurrence":{"frequency":"weekly","interval":1,"count":4}}' "$SERIES_TITLE")
echo "PREREQ: create recurring series via POST /api/v1/tasks"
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
jq -e 'type == "array" and length == 4' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring create to return array of 4 tasks"; exit 1; }
DELETE_ID=$(jq -r '.[1].id' "$CREATE_BODY")
KEEP_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$DELETE_ID" != "null" ] && [ -n "$DELETE_ID" ] || { echo "ASSERTION_FAILED: expected occurrence id to delete"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete one occurrence using scope=occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$DELETE_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify only the selected occurrence is removed and recurrence metadata remains"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Task deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task delete success message"; exit 1; }
jq -e --arg id "$DELETE_ID" '.deletedTask.id == $id' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTask.id to match deleted occurrence"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after occurrence deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg id "$DELETE_ID" 'map(select(.id == $id)) | length == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deleted occurrence to be absent"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | length == 3' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected three occurrences to remain in the series"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid and .recurrence_rule != null)) | length >= 1' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected at least one remaining occurrence to preserve recurrence_rule"; exit 1; }
jq -e --arg id "$KEEP_ID" 'map(select(.id == $id)) | length == 1' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected another occurrence in the series to remain"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — delete the remaining recurring series"
if [ -n "$KEEP_ID" ]; then
  cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$KEEP_ID?scope=series") || cleanup_code="000"
  [ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ] || { echo "ASSERTION_FAILED: cleanup series delete returned unexpected HTTP ${cleanup_code}"; exit 1; }
fi

echo "CODEVALID_TEST_ASSERTION_OK:delete_single_occurrence_multiple_remaining"
