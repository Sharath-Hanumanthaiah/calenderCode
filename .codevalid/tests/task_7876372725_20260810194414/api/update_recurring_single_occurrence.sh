#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_recurring_single_occurrence"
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

echo "STEP: Given — create a recurring task series and select one occurrence"
echo "PREREQ: creating recurring task series via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "Recurring Single Original ${CASE_SUFFIX}",
  "task_description": "Occurrence description ${CASE_SUFFIX}",
  "start_date": "2024-02-01",
  "due_date": "2024-02-01",
  "priority": "low",
  "remarks": "Occurrence remarks ${CASE_SUFFIX}",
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
TARGET_ID="$(jq -r '.[1].id' "$CREATE_BODY")"
GROUP_ID="$(jq -r '.[1].recurrence_group_id' "$CREATE_BODY")"
[ "$TARGET_ID" != "null" ] && [ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected target recurring occurrence id"; exit 1; }
[ "$GROUP_ID" != "null" ] && [ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id for target occurrence"; exit 1; }

echo "STEP: When — update the recurring task without scope=series"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "Updated Single Task ${CASE_SUFFIX}"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TARGET_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify only the selected occurrence changed while siblings remain unchanged"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from single occurrence update got ${update_code}"; exit 1; }
grep -F '"id":"'"$TARGET_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence id in response"; exit 1; }
grep -F '"task_title":"Updated Single Task '"$CASE_SUFFIX"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title for selected occurrence"; exit 1; }
grep -F '"recurrence_group_id":"'"$GROUP_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence group id to remain on updated occurrence"; exit 1; }

echo "PREREQ: verifying list view shows only one updated occurrence in the recurrence group"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
updated_count="$(jq -r --arg gid "$GROUP_ID" --arg title "Updated Single Task ${CASE_SUFFIX}" '[.[] | select(.recurrence_group_id == $gid and .task_title == $title)] | length' "$LIST_BODY")"
[ "$updated_count" = "1" ] || { echo "ASSERTION_FAILED: expected exactly one updated occurrence got ${updated_count}"; exit 1; }
original_count="$(jq -r --arg gid "$GROUP_ID" --arg title "Recurring Single Original ${CASE_SUFFIX}" '[.[] | select(.recurrence_group_id == $gid and .task_title == $title)] | length' "$LIST_BODY")"
[ "$original_count" = "2" ] || { echo "ASSERTION_FAILED: expected remaining two occurrences to retain original title got ${original_count}"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "PREREQ: removing all occurrences using scope=series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
cleanup_code="$(curl -sS -D "$CLEANUP_HEADERS" -o "$CLEANUP_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $cleanup_code"
echo "RESPONSE_HEADERS:"
cat "$CLEANUP_HEADERS"
echo "RESPONSE_BODY:"
cat "$CLEANUP_BODY"
[ "$cleanup_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from recurring series cleanup got ${cleanup_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_recurring_single_occurrence"
