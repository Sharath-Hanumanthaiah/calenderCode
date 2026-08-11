#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_recurring_series_success"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
CLEANUP_HEADERS="/tmp/${TEST_ID}_cleanup_headers_${CASE_SUFFIX}.txt"
CLEANUP_BODY="/tmp/${TEST_ID}_cleanup_body_${CASE_SUFFIX}.json"
SERIES_TASK_ID=""
GROUP_ID=""

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$LIST_HEADERS" "$LIST_BODY" "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with multiple occurrences"
echo "PREREQ: creating recurring task series via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Recurring Series Original ${CASE_SUFFIX}",
  "task_description": "Recurring description ${CASE_SUFFIX}",
  "start_date": "2024-01-01",
  "due_date": "2024-01-02",
  "priority": "low",
  "remarks": "Recurring remarks ${CASE_SUFFIX}",
  "recurrence": {
    "frequency": "daily",
    "interval": 1,
    "count": 3
  }
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_REQ"
create_code="$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$CREATE_REQ")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from recurring create got ${create_code}"; exit 1; }
SERIES_TASK_ID="$(jq -r '.[0].id' "$CREATE_BODY")"
GROUP_ID="$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")"
[ "$SERIES_TASK_ID" != "null" ] && [ -n "$SERIES_TASK_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id on created series"; exit 1; }

echo "STEP: When — update the recurring series with scope=series"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "Updated Series Title ${CASE_SUFFIX}",
  "priority": "medium"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$SERIES_TASK_ID?scope=series" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify all tasks in the recurrence group were updated"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from series update got ${update_code}"; exit 1; }
grep -F '"message":"Recurring series updated successfully"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series success message"; exit 1; }
updated_tasks_len="$(jq -r '.updatedTasks | length' "$UPDATE_BODY")"
[ "$updated_tasks_len" = "3" ] || { echo "ASSERTION_FAILED: expected 3 updated tasks got ${updated_tasks_len}"; exit 1; }
updated_titles="$(jq -r --arg title "Updated Series Title ${CASE_SUFFIX}" '[.updatedTasks[] | select(.task_title == $title)] | length' "$UPDATE_BODY")"
[ "$updated_titles" = "3" ] || { echo "ASSERTION_FAILED: expected all updatedTasks to have the new title"; exit 1; }
updated_priorities="$(jq -r '[.updatedTasks[] | select(.priority == "medium")] | length' "$UPDATE_BODY")"
[ "$updated_priorities" = "3" ] || { echo "ASSERTION_FAILED: expected all updatedTasks to have priority medium"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks reflects the series update consistently"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
list_group_count="$(jq -r --arg gid "$GROUP_ID" '[.[] | select(.recurrence_group_id == $gid)] | length' "$LIST_BODY")"
[ "$list_group_count" = "3" ] || { echo "ASSERTION_FAILED: expected 3 tasks in recurrence group after update got ${list_group_count}"; exit 1; }
list_updated_titles="$(jq -r --arg gid "$GROUP_ID" --arg title "Updated Series Title ${CASE_SUFFIX}" '[.[] | select(.recurrence_group_id == $gid and .task_title == $title)] | length' "$LIST_BODY")"
[ "$list_updated_titles" = "3" ] || { echo "ASSERTION_FAILED: expected all listed recurrence tasks to have updated title"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "PREREQ: removing all recurring tasks with scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
cleanup_code="$(curl -sS -D "$CLEANUP_HEADERS" -o "$CLEANUP_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$SERIES_TASK_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $cleanup_code"
echo "RESPONSE_HEADERS:"
cat "$CLEANUP_HEADERS"
echo "RESPONSE_BODY:"
cat "$CLEANUP_BODY"
[ "$cleanup_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from recurring series cleanup got ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_recurring_series_success"
