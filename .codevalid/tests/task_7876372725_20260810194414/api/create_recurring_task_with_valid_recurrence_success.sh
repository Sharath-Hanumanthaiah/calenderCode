#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_recurring_task_with_valid_recurrence_success"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
OCC_IDS_FILE="/tmp/${TEST_ID}_ids_${CASE_SUFFIX}.txt"
SERIES_DELETE_HEADERS="/tmp/${TEST_ID}_series_delete_headers_${CASE_SUFFIX}.txt"
SERIES_DELETE_BODY="/tmp/${TEST_ID}_series_delete_body_${CASE_SUFFIX}.json"
MASTER_ID_FILE="/tmp/${TEST_ID}_master_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  MASTER_ID=""
  if [ -f "$MASTER_ID_FILE" ]; then
    MASTER_ID="$(cat "$MASTER_ID_FILE" 2>/dev/null || true)"
  fi
  if [ -n "$MASTER_ID" ]; then
    curl -sS -D "$SERIES_DELETE_HEADERS" -o "$SERIES_DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$MASTER_ID?scope=series" -H 'Accept: application/json' >/dev/null 2>&1 || true
  elif [ -f "$OCC_IDS_FILE" ]; then
    while IFS= read -r TASK_ID; do
      if [ -n "$TASK_ID" ]; then
        curl -sS -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID?scope=occurrence" -H 'Accept: application/json' >/dev/null 2>&1 || true
      fi
    done < "$OCC_IDS_FILE"
  fi
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY" "$OCC_IDS_FILE" "$SERIES_DELETE_HEADERS" "$SERIES_DELETE_BODY" "$MASTER_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a valid recurring task payload"
echo "PREREQ: creating recurrence request payload for POST /api/v1/tasks"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Daily Standup ${CASE_SUFFIX}",
  "start_date": "2024-01-15",
  "due_date": "2024-01-15",
  "recurrence": {
    "frequency": "daily",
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

echo "STEP: Then — verify multiple recurring occurrences are created and listed"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"task_title":"Daily Standup ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring task title in response"; exit 1; }
grep -F '"recurrence_index":0' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected first occurrence recurrence_index 0"; exit 1; }
grep -F '"is_recurrence_master":true' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence master in response"; exit 1; }
ID_COUNT="$(grep -o '"id":"[^"]*"' "$RESP_BODY" | wc -l | tr -d ' ')"
[ "$ID_COUNT" = "5" ] || { echo "ASSERTION_FAILED: expected 5 created occurrences got ${ID_COUNT}"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | sed 's/"id":"//; s/"$//' > "$OCC_IDS_FILE"
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$MASTER_ID_FILE"
MASTER_ID="$(cat "$MASTER_ID_FILE")"
[ -n "$MASTER_ID" ] || { echo "ASSERTION_FAILED: expected recurring series master id"; exit 1; }

echo "PREREQ: verifying recurring occurrences appear in GET /api/v1/tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
LIST_MATCHES="$(grep -o '"task_title":"Daily Standup [^"]*"' "$LIST_BODY" | wc -l | tr -d ' ')"
[ "$LIST_MATCHES" = "5" ] || { echo "ASSERTION_FAILED: expected 5 recurring occurrences in task list got ${LIST_MATCHES}"; exit 1; }

echo "STEP: Cleanup — delete the created recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
series_delete_code="$(curl -sS -D "$SERIES_DELETE_HEADERS" -o "$SERIES_DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$MASTER_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $series_delete_code"
echo "RESPONSE_HEADERS:"
cat "$SERIES_DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$SERIES_DELETE_BODY"
[ "$series_delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${series_delete_code}"; exit 1; }
grep -F '"deletedCount":5' "$SERIES_DELETE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected deletedCount 5 for recurring series cleanup"; exit 1; }
rm -f "$MASTER_ID_FILE" "$OCC_IDS_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:create_recurring_task_with_valid_recurrence_success"
