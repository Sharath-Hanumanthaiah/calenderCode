#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TASK_TITLE="delete-occurrence-carried-rule-${CASE_SUFFIX}"
CREATE_HEADERS="/tmp/delete_occurrence_recurrence_rule_carried_forward-create-headers-${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/delete_occurrence_recurrence_rule_carried_forward-create-body-${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/delete_occurrence_recurrence_rule_carried_forward-delete-headers-${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/delete_occurrence_recurrence_rule_carried_forward-delete-body-${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/delete_occurrence_recurrence_rule_carried_forward-list-headers-${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/delete_occurrence_recurrence_rule_carried_forward-list-body-${CASE_SUFFIX}.json"
TARGET_ID=""
GROUP_ID=""
cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LIST_HEADERS" "$LIST_BODY"
}
trap cleanup_files EXIT

# Given — bring the system to the required state
echo "STEP: Given — create a recurring series and target the master occurrence that holds recurrence_rule"
CREATE_BODY_JSON=$(printf '{"task_title":"%s","task_description":"carry rule case","start_date":"2026-08-10","due_date":"2026-08-10","priority":"high","remarks":"carry recurrence rule after deleting first occurrence","recurrence":{"frequency":"daily","interval":1,"count":4}}' "$TASK_TITLE")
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
jq -e 'type == "array" and length == 4' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected four recurring tasks to be created"; exit 1; }
TARGET_ID=$(jq -r '.[0].id' "$CREATE_BODY")
GROUP_ID=$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")
[ "$TARGET_ID" != "null" ] && [ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected target occurrence id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id"; exit 1; }
jq -e '.[0].recurrence_rule != null and .[0].is_recurrence_master == true' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first created occurrence to hold recurrence_rule as series master"; exit 1; }

# When — perform the action under test
echo "STEP: When — delete the first occurrence using scope=occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code=$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' \
  -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=occurrence")
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"

# Then — HTTP/body assertions
echo "STEP: Then — verify the first remaining occurrence inherits recurrence_rule and becomes master"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
jq -e '.message == "Task deleted successfully"' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task deleted successfully message"; exit 1; }
jq -e --arg id "$TARGET_ID" '.deletedTask.id == $id' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedTask.id to match deleted occurrence"; exit 1; }
list_code=$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")
echo "PREREQ: fetch task list after occurrence deletion"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | length == 3' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected three remaining tasks in recurrence group"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | sort_by(.start_date) | .[0].recurrence_rule != null and .[0].is_recurrence_master == true and .[0].recurrence_index == 0' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first remaining occurrence to carry recurrence_rule and become master"; exit 1; }
jq -e --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | sort_by(.start_date) | (.[1].recurrence_rule == null) and (.[2].recurrence_rule == null)' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected only the first remaining occurrence to keep recurrence_rule"; exit 1; }

# Cleanup — undo Given side effects
echo "STEP: Cleanup — remove the remaining recurring series"
cleanup_id=$(jq -r --arg gid "$GROUP_ID" 'map(select(.recurrence_group_id == $gid)) | sort_by(.start_date) | .[0].id // empty' "$LIST_BODY")
if [ -n "$cleanup_id" ]; then
  cleanup_code=$(curl -sS -o /dev/null -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$cleanup_id?scope=series") || cleanup_code="000"
  if [ "$cleanup_code" = "200" ] || [ "$cleanup_code" = "404" ]; then
    :
  else
    echo "ASSERTION_FAILED: cleanup delete returned unexpected HTTP ${cleanup_code}"
    exit 1
  fi
fi

echo "CODEVALID_TEST_ASSERTION_OK:delete_occurrence_recurrence_rule_carried_forward"
