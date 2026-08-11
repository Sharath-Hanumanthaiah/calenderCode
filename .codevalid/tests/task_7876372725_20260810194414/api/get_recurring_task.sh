#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_recurring_task"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
SERIES_IDS="/tmp/${TEST_ID}_series_ids_${CASE_SUFFIX}.txt"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"

cleanup_files() {
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$CREATE_REQ_BODY" "$GET_HEADERS" "$GET_BODY" "$SERIES_IDS" "$DELETE_HEADERS" "$DELETE_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with multiple occurrences"
echo "PREREQ: creating a weekly recurring series so one occurrence can be retrieved individually"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Recurring Task ${CASE_SUFFIX}",
  "task_description": "Recurring description ${CASE_SUFFIX}",
  "start_date": "2024-07-01",
  "due_date": "2024-07-02",
  "priority": "P3",
  "remarks": "Recurring remarks ${CASE_SUFFIX}",
  "recurrence": {
    "enabled": true,
    "frequency": "weekly",
    "interval": 1,
    "endType": "after_count",
    "occurrenceCount": 4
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
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | sed 's/"id":"//; s/"$//' > "$SERIES_IDS"
FIRST_ID="$(sed -n '1p' "$SERIES_IDS")"
OCCURRENCE_ID="$(sed -n '2p' "$SERIES_IDS")"
[ -n "$FIRST_ID" ] || { echo "ASSERTION_FAILED: expected first occurrence id from recurring create response"; exit 1; }
[ -n "$OCCURRENCE_ID" ] || { echo "ASSERTION_FAILED: expected second occurrence id from recurring create response"; exit 1; }

echo "STEP: When — retrieve a single recurring occurrence by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$OCCURRENCE_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the recurring occurrence is returned with recurrence metadata"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$OCCURRENCE_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned id to match selected occurrence"; exit 1; }
grep -F '"task_title":"Recurring Task ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring task_title in GET response"; exit 1; }
grep -F '"start_date":"2024-07-08"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence start_date 2024-07-08"; exit 1; }
grep -F '"due_date":"2024-07-09"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence due_date 2024-07-09"; exit 1; }
grep -F '"recurrence_group_id":' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id field in GET response"; exit 1; }
grep -F '"recurrence_index":1' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 1 for second occurrence"; exit 1; }
grep -F '"is_recurrence_master":false' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected selected occurrence to not be recurrence master"; exit 1; }

echo "STEP: Cleanup — delete the recurring series using the master occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$FIRST_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from series cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_recurring_task"
