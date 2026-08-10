#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="verify_task_created_date_populated"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"
BEFORE_EPOCH_FILE="/tmp/${TEST_ID}_before_${CASE_SUFFIX}.txt"
AFTER_EPOCH_FILE="/tmp/${TEST_ID}_after_${CASE_SUFFIX}.txt"

cleanup_files() {
  TASK_ID=""
  if [ -f "$TASK_ID_FILE" ]; then
    TASK_ID="$(cat "$TASK_ID_FILE" 2>/dev/null || true)"
  fi
  if [ -n "$TASK_ID" ]; then
    curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
  fi
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE" "$BEFORE_EPOCH_FILE" "$AFTER_EPOCH_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — capture the request timeframe and prepare a creation request"
echo "PREREQ: recording a before timestamp and creating unique request payload"
date -u +%s > "$BEFORE_EPOCH_FILE"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Timestamp test task ${CASE_SUFFIX}"
}
EOF

echo "STEP: When — create the task to observe created_date population"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
date -u +%s > "$AFTER_EPOCH_FILE"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify created_date is present, ISO formatted, and within the request timeframe"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"created_date":"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created_date field in create response"; exit 1; }
CREATED_DATE="$(grep -o '"created_date":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"created_date":"//; s/"$//')"
[ -n "$CREATED_DATE" ] || { echo "ASSERTION_FAILED: expected created_date value"; exit 1; }
printf '%s' "$CREATED_DATE" | grep -E '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' >/dev/null || { echo "ASSERTION_FAILED: expected created_date in ISO timestamp format"; exit 1; }
CREATED_EPOCH="$(date -u -d "$CREATED_DATE" +%s 2>/dev/null || true)"
[ -n "$CREATED_EPOCH" ] || { echo "ASSERTION_FAILED: expected created_date to parse as a valid timestamp"; exit 1; }
BEFORE_EPOCH="$(cat "$BEFORE_EPOCH_FILE")"
AFTER_EPOCH="$(cat "$AFTER_EPOCH_FILE")"
[ "$CREATED_EPOCH" -ge "$BEFORE_EPOCH" ] || { echo "ASSERTION_FAILED: expected created_date epoch ${CREATED_EPOCH} to be >= before epoch ${BEFORE_EPOCH}"; exit 1; }
[ "$CREATED_EPOCH" -le "$AFTER_EPOCH" ] || { echo "ASSERTION_FAILED: expected created_date epoch ${CREATED_EPOCH} to be <= after epoch ${AFTER_EPOCH}"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: Cleanup — delete the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }
rm -f "$TASK_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:verify_task_created_date_populated"
