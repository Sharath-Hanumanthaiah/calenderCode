#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="recurrence_expansion_generates_correct_indices"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
MASTER_ID_FILE="/tmp/${TEST_ID}_master_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  MASTER_ID=""
  if [ -f "$MASTER_ID_FILE" ]; then
    MASTER_ID="$(cat "$MASTER_ID_FILE" 2>/dev/null || true)"
  fi
  if [ -n "$MASTER_ID" ]; then
    curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$MASTER_ID?scope=series" -H 'Accept: application/json' >/dev/null 2>&1 || true
  fi
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$MASTER_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a daily recurring task creation request"
echo "PREREQ: creating recurrence payload with count 5"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Daily standup ${CASE_SUFFIX}",
  "start_date": "2024-01-15",
  "due_date": "2024-01-15",
  "recurrence": {
    "frequency": "daily",
    "interval": 1,
    "count": 5
  }
}
EOF

echo "STEP: When — create the recurring task series"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify recurrence_index values are sequential and metadata is consistent"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
COUNT_CREATED="$(grep -o '"id":"[^"]*"' "$RESP_BODY" | wc -l | tr -d ' ')"
[ "$COUNT_CREATED" = "5" ] || { echo "ASSERTION_FAILED: expected 5 created occurrences got ${COUNT_CREATED}"; exit 1; }
grep -F '"recurrence_index":0' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 0"; exit 1; }
grep -F '"recurrence_index":1' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 1"; exit 1; }
grep -F '"recurrence_index":2' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 2"; exit 1; }
grep -F '"recurrence_index":3' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 3"; exit 1; }
grep -F '"recurrence_index":4' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 4"; exit 1; }
grep -F '"is_recurrence_master":true' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence master true for first occurrence"; exit 1; }
grep -F '"is_recurrence_master":false' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected non-master occurrences present"; exit 1; }
MASTER_ID="$(printf '%s' "$RESP_BODY" | grep -o '"id":"[^"]*"' | head -n1 | sed 's/"id":"//; s/"$//')"
[ -n "$MASTER_ID" ] || { echo "ASSERTION_FAILED: expected master task id"; exit 1; }
printf '%s' "$MASTER_ID" > "$MASTER_ID_FILE"
GROUP_ID="$(printf '%s' "$RESP_BODY" | grep -o '"recurrence_group_id":"[^"]*"' | head -n1 | sed 's/"recurrence_group_id":"//; s/"$//')"
[ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence_group_id in response"; exit 1; }
GROUP_MATCHES="$(printf '%s' "$RESP_BODY" | grep -o '"recurrence_group_id":"[^"]*"' | sed 's/"recurrence_group_id":"//; s/"$//' | grep -F -x "$GROUP_ID" | wc -l | tr -d ' ')"
[ "$GROUP_MATCHES" = "5" ] || { echo "ASSERTION_FAILED: expected all 5 occurrences to share the same recurrence_group_id"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$MASTER_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup series delete got ${delete_code}"; exit 1; }
grep -F '"deletedCount":5' "$DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount 5 from cleanup"; exit 1; }
rm -f "$MASTER_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:recurrence_expansion_generates_correct_indices"
