#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
SERIES_TITLE="delete-to-single-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_occurrence_leaves_single_remaining-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_occurrence_leaves_single_remaining-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_occurrence_leaves_single_remaining-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_occurrence_leaves_single_remaining-delete-body-${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/delete_occurrence_leaves_single_remaining-get-headers-${CASE_SUFFIX}.txt"
GET_BODY="/tmp/delete_occurrence_leaves_single_remaining-get-body-${CASE_SUFFIX}.json"
FIRST_ID=""
SECOND_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series with exactly two occurrences"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"delete one of two occurrences","start_date":"2026-08-10","due_date":"2026-08-11","priority":"low","remarks":"single remaining case","recurrence":{"frequency":"weekly","interval":1,"count":2}}' "$SERIES_TITLE")
echo "PREREQ: create a two-occurrence recurring series"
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
jq -e 'type == "array" and length == 2' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring create to return array of 2 tasks"; exit 1; }
FIRST_ID=$(jq -r '.[0].id' "$CREATE_BODY")
SECOND_ID=$(jq -r '.[1].id' "$CREATE_BODY")
[ "$FIRST_ID" != "null" ] && [ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
[ "$SECOND_ID" != "null" ] && [ -n "$SECOND_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete one occurrence leaving a single remaining task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify the last remaining occurrence has recurrence metadata cleared"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
get_code=$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' \
  "$BASE_URL/api/v1/tasks/$SECOND_ID")
echo "PREREQ: fetch the remaining occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from get got ${get_code}"; exit 1; }
jq -e '.recurrence_group_id == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id to be null on sole remaining occurrence"; exit 1; }
jq -e '.recurrence_index == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index to be null on sole remaining occurrence"; exit 1; }
jq -e '.recurrence_rule == null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_rule to be null on sole remaining occurrence"; exit 1; }
jq -e '.is_recurrence_master == false' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_recurrence_master to be false on sole remaining occurrence"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — delete the remaining standalone task"
cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$SECOND_ID") || cleanup_code="000"
[ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ] || { echo "ASSERTION_FAILED: cleanup delete returned unexpected HTTP ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:delete_occurrence_leaves_single_remaining"
