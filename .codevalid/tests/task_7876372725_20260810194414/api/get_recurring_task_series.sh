#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_recurring_task_series"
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

echo "STEP: Given — create a recurring weekly task series"
echo "PREREQ: creating a series with recurrence metadata via POST /api/v1/tasks"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Recurring Task ${CASE_SUFFIX}",
  "task_description": "Recurring Description ${CASE_SUFFIX}",
  "start_date": "2024-04-01",
  "due_date": "2024-04-02",
  "priority": "P2",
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
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 from recurring create got ${create_code}"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | sed 's/"id":"//; s/"$//' > "$SERIES_IDS"
SERIES_TASK_ID="$(head -n1 "$SERIES_IDS")"
[ -n "$SERIES_TASK_ID" ] || { echo "ASSERTION_FAILED: expected first recurring task id in create response"; exit 1; }

echo "STEP: When — retrieve one task from the recurring series by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$SERIES_TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify recurrence metadata is present for the series occurrence"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$SERIES_TASK_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected retrieved recurring task id to match"; exit 1; }
grep -F '"recurrence_group_id":' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id field"; exit 1; }
grep -F '"recurrence_rule":{' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_rule object on series master"; exit 1; }
grep -F '"frequency":"weekly"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected weekly recurrence frequency"; exit 1; }
grep -F '"occurrenceCount":4' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected occurrenceCount 4 in recurrence_rule"; exit 1; }
grep -F '"is_recurrence_master":true' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_recurrence_master true"; exit 1; }

echo "STEP: Cleanup — delete the full recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$SERIES_TASK_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from series cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_recurring_task_series"
