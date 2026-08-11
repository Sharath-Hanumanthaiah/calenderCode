#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="start_date_update_shifts_series_occurrences"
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
TARGET_ID=""
GROUP_ID=""

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$LIST_HEADERS" "$LIST_BODY" "$CLEANUP_HEADERS" "$CLEANUP_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring series with known start and due dates"
echo "PREREQ: creating a daily recurring series of three occurrences"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Series Shift ${CASE_SUFFIX}",
  "start_date": "2024-01-10",
  "due_date": "2024-01-11",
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
TARGET_ID="$(jq -r '.[0].id' "$CREATE_BODY")"
GROUP_ID="$(jq -r '.[0].recurrence_group_id' "$CREATE_BODY")"
[ "$TARGET_ID" != "null" ] && [ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected recurring task id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

orig_start_0="$(jq -r '.[0].start_date' "$CREATE_BODY")"
orig_due_0="$(jq -r '.[0].due_date' "$CREATE_BODY")"
orig_start_1="$(jq -r '.[1].start_date' "$CREATE_BODY")"
orig_due_1="$(jq -r '.[1].due_date' "$CREATE_BODY")"
orig_start_2="$(jq -r '.[2].start_date' "$CREATE_BODY")"
orig_due_2="$(jq -r '.[2].due_date' "$CREATE_BODY")"
[ "$orig_start_0" = "2024-01-10" ] || { echo "ASSERTION_FAILED: expected first original start_date 2024-01-10 got ${orig_start_0}"; exit 1; }
[ "$orig_due_0" = "2024-01-11" ] || { echo "ASSERTION_FAILED: expected first original due_date 2024-01-11 got ${orig_due_0}"; exit 1; }
[ "$orig_start_1" = "2024-01-11" ] || { echo "ASSERTION_FAILED: expected second original start_date 2024-01-11 got ${orig_start_1}"; exit 1; }
[ "$orig_due_1" = "2024-01-12" ] || { echo "ASSERTION_FAILED: expected second original due_date 2024-01-12 got ${orig_due_1}"; exit 1; }
[ "$orig_start_2" = "2024-01-12" ] || { echo "ASSERTION_FAILED: expected third original start_date 2024-01-12 got ${orig_start_2}"; exit 1; }
[ "$orig_due_2" = "2024-01-13" ] || { echo "ASSERTION_FAILED: expected third original due_date 2024-01-13 got ${orig_due_2}"; exit 1; }

echo "STEP: When — update the recurring series start_date and due_date by the same delta"
cat > "$UPDATE_REQ" <<EOF
{
  "start_date": "2024-01-15",
  "due_date": "2024-01-16"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=series" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify all occurrence dates shift proportionally by five days"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from series date shift update got ${update_code}"; exit 1; }
grep -F '"message":"Recurring series updated successfully"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring series success message"; exit 1; }
shifted_start_0="$(jq -r '.updatedTasks[] | select(.recurrence_index == 0) | .start_date' "$UPDATE_BODY")"
shifted_due_0="$(jq -r '.updatedTasks[] | select(.recurrence_index == 0) | .due_date' "$UPDATE_BODY")"
shifted_start_1="$(jq -r '.updatedTasks[] | select(.recurrence_index == 1) | .start_date' "$UPDATE_BODY")"
shifted_due_1="$(jq -r '.updatedTasks[] | select(.recurrence_index == 1) | .due_date' "$UPDATE_BODY")"
shifted_start_2="$(jq -r '.updatedTasks[] | select(.recurrence_index == 2) | .start_date' "$UPDATE_BODY")"
shifted_due_2="$(jq -r '.updatedTasks[] | select(.recurrence_index == 2) | .due_date' "$UPDATE_BODY")"
[ "$shifted_start_0" = "2024-01-15" ] || { echo "ASSERTION_FAILED: expected first shifted start_date 2024-01-15 got ${shifted_start_0}"; exit 1; }
[ "$shifted_due_0" = "2024-01-16" ] || { echo "ASSERTION_FAILED: expected first shifted due_date 2024-01-16 got ${shifted_due_0}"; exit 1; }
[ "$shifted_start_1" = "2024-01-16" ] || { echo "ASSERTION_FAILED: expected second shifted start_date 2024-01-16 got ${shifted_start_1}"; exit 1; }
[ "$shifted_due_1" = "2024-01-17" ] || { echo "ASSERTION_FAILED: expected second shifted due_date 2024-01-17 got ${shifted_due_1}"; exit 1; }
[ "$shifted_start_2" = "2024-01-17" ] || { echo "ASSERTION_FAILED: expected third shifted start_date 2024-01-17 got ${shifted_start_2}"; exit 1; }
[ "$shifted_due_2" = "2024-01-18" ] || { echo "ASSERTION_FAILED: expected third shifted due_date 2024-01-18 got ${shifted_due_2}"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks reflects shifted dates across the series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
list_shifted_count="$(jq -r --arg gid "$GROUP_ID" '[.[] | select(.recurrence_group_id == $gid and ((.recurrence_index == 0 and .start_date == "2024-01-15" and .due_date == "2024-01-16") or (.recurrence_index == 1 and .start_date == "2024-01-16" and .due_date == "2024-01-17") or (.recurrence_index == 2 and .start_date == "2024-01-17" and .due_date == "2024-01-18"))] | length' "$LIST_BODY")"
[ "$list_shifted_count" = "3" ] || { echo "ASSERTION_FAILED: expected all three listed occurrences to reflect shifted dates got ${list_shifted_count}"; exit 1; }

echo "STEP: Cleanup — delete the shifted recurring series"
echo "PREREQ: removing recurring series using scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
cleanup_code="$(curl -sS -D "$CLEANUP_HEADERS" -o "$CLEANUP_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $cleanup_code"
echo "RESPONSE_HEADERS:"
cat "$CLEANUP_HEADERS"
echo "RESPONSE_BODY:"
cat "$CLEANUP_BODY"
[ "$cleanup_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from recurring series cleanup got ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:start_date_update_shifts_series_occurrences"
