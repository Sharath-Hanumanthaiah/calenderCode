#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_task_with_different_priorities"
LOW_REQ_BODY="/tmp/${TEST_ID}_low_req_${CASE_SUFFIX}.json"
HIGH_REQ_BODY="/tmp/${TEST_ID}_high_req_${CASE_SUFFIX}.json"
NONE_REQ_BODY="/tmp/${TEST_ID}_none_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
LOW_ID_FILE="/tmp/${TEST_ID}_low_id_${CASE_SUFFIX}.txt"
HIGH_ID_FILE="/tmp/${TEST_ID}_high_id_${CASE_SUFFIX}.txt"
NONE_ID_FILE="/tmp/${TEST_ID}_none_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  for id_file in "$LOW_ID_FILE" "$HIGH_ID_FILE" "$NONE_ID_FILE"; do
    TASK_ID=""
    if [ -f "$id_file" ]; then
      TASK_ID="$(cat "$id_file" 2>/dev/null || true)"
    fi
    if [ -n "$TASK_ID" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  done
  rm -f "$LOW_REQ_BODY" "$HIGH_REQ_BODY" "$NONE_REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$LOW_ID_FILE" "$HIGH_ID_FILE" "$NONE_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare task creation requests for low, high, and null priority values"
echo "PREREQ: creating unique request payloads for three POST /api/v1/tasks calls"
cat > "$LOW_REQ_BODY" <<EOF
{
  "task_title": "Low priority task ${CASE_SUFFIX}",
  "priority": "low"
}
EOF
cat > "$HIGH_REQ_BODY" <<EOF
{
  "task_title": "High priority task ${CASE_SUFFIX}",
  "priority": "high"
}
EOF
cat > "$NONE_REQ_BODY" <<EOF
{
  "task_title": "No priority task ${CASE_SUFFIX}"
}
EOF

echo "STEP: When — create the three tasks with different priority inputs"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$LOW_REQ_BODY"
low_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$LOW_REQ_BODY")"
echo "RESPONSE_STATUS: $low_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$low_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for low priority task got ${low_code}"; exit 1; }
grep -F '"priority":"low"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority low in create response"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$LOW_ID_FILE"

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$HIGH_REQ_BODY"
high_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$HIGH_REQ_BODY")"
echo "RESPONSE_STATUS: $high_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$high_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for high priority task got ${high_code}"; exit 1; }
grep -F '"priority":"high"' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority high in create response"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$HIGH_ID_FILE"

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$NONE_REQ_BODY"
none_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$NONE_REQ_BODY")"
echo "RESPONSE_STATUS: $none_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"
[ "$none_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 for no-priority task got ${none_code}"; exit 1; }
grep -F '"priority":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority null in create response"; exit 1; }
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$NONE_ID_FILE"

echo "STEP: Then — verify all three tasks are persisted with the correct priority values"
echo "PREREQ: verifying the created tasks appear in GET /api/v1/tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from task list got ${list_code}"; exit 1; }
LOW_ID="$(cat "$LOW_ID_FILE")"
HIGH_ID="$(cat "$HIGH_ID_FILE")"
NONE_ID="$(cat "$NONE_ID_FILE")"
grep -F '"id":"'"$LOW_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected low priority task id in task list"; exit 1; }
grep -F '"id":"'"$HIGH_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected high priority task id in task list"; exit 1; }
grep -F '"id":"'"$NONE_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected no-priority task id in task list"; exit 1; }
grep -F '"task_title":"Low priority task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected low priority task title in task list"; exit 1; }
grep -F '"task_title":"High priority task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected high priority task title in task list"; exit 1; }
grep -F '"task_title":"No priority task ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected no-priority task title in task list"; exit 1; }

echo "STEP: Cleanup — delete the created tasks"
for id_file in "$LOW_ID_FILE" "$HIGH_ID_FILE" "$NONE_ID_FILE"; do
  TASK_ID="$(cat "$id_file")"
  echo "REQUEST_HEADERS: Accept: application/json"
  echo "REQUEST_BODY:"
  delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
  echo "RESPONSE_STATUS: $delete_code"
  echo "RESPONSE_HEADERS:"
  cat "$DELETE_HEADERS"
  echo "RESPONSE_BODY:"
  cat "$DELETE_BODY"
  [ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }
done
rm -f "$LOW_ID_FILE" "$HIGH_ID_FILE" "$NONE_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:create_task_with_different_priorities"
