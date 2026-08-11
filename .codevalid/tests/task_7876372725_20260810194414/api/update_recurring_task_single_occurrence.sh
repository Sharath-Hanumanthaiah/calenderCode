#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="update_recurring_task_single_occurrence"
CREATE_REQ="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_REQ="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
GET1_HEADERS="/tmp/${TEST_ID}_get1_headers_${CASE_SUFFIX}.txt"
GET1_BODY="/tmp/${TEST_ID}_get1_body_${CASE_SUFFIX}.json"
GET2_HEADERS="/tmp/${TEST_ID}_get2_headers_${CASE_SUFFIX}.txt"
GET2_BODY="/tmp/${TEST_ID}_get2_body_${CASE_SUFFIX}.json"
GET3_HEADERS="/tmp/${TEST_ID}_get3_headers_${CASE_SUFFIX}.txt"
GET3_BODY="/tmp/${TEST_ID}_get3_body_${CASE_SUFFIX}.json"
DELETE1_HEADERS="/tmp/${TEST_ID}_delete1_headers_${CASE_SUFFIX}.txt"
DELETE1_BODY="/tmp/${TEST_ID}_delete1_body_${CASE_SUFFIX}.json"
DELETE2_HEADERS="/tmp/${TEST_ID}_delete2_headers_${CASE_SUFFIX}.txt"
DELETE2_BODY="/tmp/${TEST_ID}_delete2_body_${CASE_SUFFIX}.json"
DELETE3_HEADERS="/tmp/${TEST_ID}_delete3_headers_${CASE_SUFFIX}.txt"
DELETE3_BODY="/tmp/${TEST_ID}_delete3_body_${CASE_SUFFIX}.json"
TASK1_ID=""
TASK2_ID=""
TASK3_ID=""
ORIGINAL_TITLE="Recurring Task ${CASE_SUFFIX}"
UPDATED_TITLE="Updated Single Occurrence ${CASE_SUFFIX}"

cleanup_files() {
  rm -f "$CREATE_REQ" "$CREATE_HEADERS" "$CREATE_BODY" \
    "$UPDATE_REQ" "$UPDATE_HEADERS" "$UPDATE_BODY" \
    "$GET1_HEADERS" "$GET1_BODY" "$GET2_HEADERS" "$GET2_BODY" "$GET3_HEADERS" "$GET3_BODY" \
    "$DELETE1_HEADERS" "$DELETE1_BODY" "$DELETE2_HEADERS" "$DELETE2_BODY" "$DELETE3_HEADERS" "$DELETE3_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring task series with multiple occurrences"
echo "PREREQ: creating recurring tasks via POST /api/v1/tasks"
cat > "$CREATE_REQ" <<EOF
{
  "task_title": "$ORIGINAL_TITLE",
  "task_description": "Recurring update single occurrence ${CASE_SUFFIX}",
  "start_date": "2024-04-01",
  "due_date": "2024-04-01",
  "priority": "medium",
  "remarks": "Series baseline ${CASE_SUFFIX}",
  "recurrence": {
    "frequency": "weekly",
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
[ "$(jq -r 'type' "$CREATE_BODY")" = "array" ] || { echo "ASSERTION_FAILED: expected recurring create response to be a JSON array"; exit 1; }
[ "$(jq -r 'length' "$CREATE_BODY")" = "3" ] || { echo "ASSERTION_FAILED: expected recurring create response length 3"; exit 1; }
TASK1_ID="$(jq -r '.[0].id' "$CREATE_BODY")"
TASK2_ID="$(jq -r '.[1].id' "$CREATE_BODY")"
TASK3_ID="$(jq -r '.[2].id' "$CREATE_BODY")"
[ -n "$TASK1_ID" ] && [ "$TASK1_ID" != "null" ] || { echo "ASSERTION_FAILED: expected first occurrence id"; exit 1; }
[ -n "$TASK2_ID" ] && [ "$TASK2_ID" != "null" ] || { echo "ASSERTION_FAILED: expected second occurrence id"; exit 1; }
[ -n "$TASK3_ID" ] && [ "$TASK3_ID" != "null" ] || { echo "ASSERTION_FAILED: expected third occurrence id"; exit 1; }

echo "STEP: When — update only the first recurring occurrence without series scope"
cat > "$UPDATE_REQ" <<EOF
{
  "task_title": "$UPDATED_TITLE"
}
EOF
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK1_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"

echo "STEP: Then — verify only the chosen occurrence is updated while the other occurrences remain unchanged"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }
grep -F '"id":"'"$TASK1_ID"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence id in update response"; exit 1; }
grep -F '"task_title":"'"$UPDATED_TITLE"'"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated task_title in single occurrence update response"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks/{id} for updated occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get1_code="$(curl -sS -D "$GET1_HEADERS" -o "$GET1_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK1_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get1_code"
echo "RESPONSE_HEADERS:"
cat "$GET1_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET1_BODY"
[ "$get1_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 for updated occurrence get got ${get1_code}"; exit 1; }
grep -F '"task_title":"'"$UPDATED_TITLE"'"' "$GET1_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated occurrence title to persist"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks/{id} for second occurrence remains unchanged"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get2_code="$(curl -sS -D "$GET2_HEADERS" -o "$GET2_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK2_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get2_code"
echo "RESPONSE_HEADERS:"
cat "$GET2_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET2_BODY"
[ "$get2_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 for second occurrence get got ${get2_code}"; exit 1; }
grep -F '"task_title":"'"$ORIGINAL_TITLE"'"' "$GET2_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected second occurrence title to remain unchanged"; exit 1; }

echo "PREREQ: verifying GET /api/v1/tasks/{id} for third occurrence remains unchanged"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get3_code="$(curl -sS -D "$GET3_HEADERS" -o "$GET3_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK3_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get3_code"
echo "RESPONSE_HEADERS:"
cat "$GET3_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET3_BODY"
[ "$get3_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 for third occurrence get got ${get3_code}"; exit 1; }
grep -F '"task_title":"'"$ORIGINAL_TITLE"'"' "$GET3_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected third occurrence title to remain unchanged"; exit 1; }

echo "STEP: Cleanup — delete each created recurring occurrence with occurrence scope"
echo "PREREQ: removing first occurrence via DELETE /api/v1/tasks/{id}?scope=occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete1_code="$(curl -sS -D "$DELETE1_HEADERS" -o "$DELETE1_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK1_ID?scope=occurrence" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete1_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE1_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE1_BODY"
[ "$delete1_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting first occurrence got ${delete1_code}"; exit 1; }

echo "PREREQ: removing second occurrence via DELETE /api/v1/tasks/{id}?scope=occurrence"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete2_code="$(curl -sS -D "$DELETE2_HEADERS" -o "$DELETE2_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK2_ID?scope=occurrence" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete2_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE2_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE2_BODY"
[ "$delete2_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting second occurrence got ${delete2_code}"; exit 1; }

echo "PREREQ: removing third occurrence via DELETE /api/v1/tasks/{id}"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete3_code="$(curl -sS -D "$DELETE3_HEADERS" -o "$DELETE3_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK3_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete3_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE3_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE3_BODY"
[ "$delete3_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 deleting final remaining task got ${delete3_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:update_recurring_task_single_occurrence"
