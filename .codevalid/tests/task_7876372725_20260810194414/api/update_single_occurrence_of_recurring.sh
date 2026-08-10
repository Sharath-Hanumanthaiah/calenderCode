#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_single_occurrence_of_recurring"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
GROUP_ID_FILE="/tmp/${TEST_ID}_group_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$UPDATE_REQ_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE" "$GROUP_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with multiple occurrences"
echo "PREREQ: creating a weekly recurring series to update only one occurrence"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Recurring Single Original ${CASE_SUFFIX}",
  "task_description": "Recurring desc ${CASE_SUFFIX}",
  "start_date": "2024-06-01",
  "due_date": "2024-06-03",
  "priority": "P2",
  "remarks": "Recurring remarks ${CASE_SUFFIX}",
  "recurrence": {
    "frequency": "weekly",
    "interval": 1,
    "count": 3
  }
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$CREATE_REQ_BODY"
create_code="$(curl -sS -D "$CREATE_HEADERS" -o "$CREATE_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$CREATE_REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$CREATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$CREATE_BODY"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from create got ${create_code}"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
grep -o '"recurrence_group_id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"recurrence_group_id":"//; s/"$//' > "$GROUP_ID_FILE"
GROUP_ID="$(cat "$GROUP_ID_FILE")"
[ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

echo "STEP: When — update only the selected occurrence without scope=series"
cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "One-Off Change ${CASE_SUFFIX}",
  "remarks": "Only this one ${CASE_SUFFIX}"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ_BODY"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify only the selected occurrence changed while the remaining series stays unchanged"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${update_code}"; exit 1; }
grep -F '"task_title":"One-Off Change ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence title"; exit 1; }
grep -F '"remarks":"Only this one ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence remarks"; exit 1; }
grep -F "\"recurrence_group_id\":\"$GROUP_ID\"" "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected occurrence to stay in same recurrence group"; exit 1; }

echo "PREREQ: list tasks to confirm other series occurrences were not updated"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from list got ${list_code}"; exit 1; }
grep -F '"task_title":"One-Off Change ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence title in list"; exit 1; }
grep -F '"task_title":"Recurring Single Original ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected unchanged remaining occurrences to keep original title"; exit 1; }
grep -F '"remarks":"Only this one ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence remarks in list"; exit 1; }
grep -F '"remarks":"Recurring remarks ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected unchanged remaining occurrences to keep original remarks"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup series delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_single_occurrence_of_recurring"
