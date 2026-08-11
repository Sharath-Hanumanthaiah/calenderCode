#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="create_task_with_null_optional_fields_success"
REQ_BODY="/tmp/${TEST_ID}_req_${CASE_SUFFIX}.json"
RESP_HEADERS="/tmp/${TEST_ID}_resp_headers_${CASE_SUFFIX}.txt"
RESP_BODY="/tmp/${TEST_ID}_resp_body_${CASE_SUFFIX}.json"
LIST_HEADERS="/tmp/${TEST_ID}_list_headers_${CASE_SUFFIX}.txt"
LIST_BODY="/tmp/${TEST_ID}_list_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  TASK_ID=""
  if [ -f "$TASK_ID_FILE" ]; then
    TASK_ID="$(cat "$TASK_ID_FILE" 2>/dev/null || true)"
  fi
  if [ -n "$TASK_ID" ]; then
    curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
  fi
  rm -f "$REQ_BODY" "$RESP_HEADERS" "$RESP_BODY" "$LIST_HEADERS" "$LIST_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — prepare a task payload with explicit null values for optional fields"
echo "PREREQ: creating null-optionals request payload for POST /api/v1/tasks"
cat > "$REQ_BODY" <<EOF
{
  "task_title": "Task With Nulls ${CASE_SUFFIX}",
  "task_description": null,
  "priority": null,
  "effort": null,
  "remarks": null
}
EOF

echo "STEP: When — create the task with null optional fields"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$REQ_BODY"
create_code="$(curl -sS -D "$RESP_HEADERS" -o "$RESP_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data @"$REQ_BODY")"
echo "RESPONSE_STATUS: $create_code"
echo "RESPONSE_HEADERS:"
cat "$RESP_HEADERS"
echo "RESPONSE_BODY:"
cat "$RESP_BODY"

echo "STEP: Then — verify null optional fields are preserved and the task appears in list"
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"task_title":"Task With Nulls ' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_title in create response"; exit 1; }
grep -F '"task_description":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task_description null"; exit 1; }
grep -F '"priority":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority null"; exit 1; }
grep -F '"effort":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected effort null"; exit 1; }
grep -F '"remarks":null' "$RESP_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected remarks null"; exit 1; }
if grep -F '"null"' "$RESP_BODY" >/dev/null 2>&1; then
  echo 'ASSERTION_FAILED: expected JSON null values, not string "null"'
  exit 1
fi
grep -o '"id":"[^"]*"' "$RESP_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "PREREQ: verifying task appears in GET /api/v1/tasks"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
list_code="$(curl -sS -D "$LIST_HEADERS" -o "$LIST_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $list_code"
echo "RESPONSE_HEADERS:"
cat "$LIST_HEADERS"
echo "RESPONSE_BODY:"
cat "$LIST_BODY"
[ "$list_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${list_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task id in list"; exit 1; }
grep -F '"task_title":"Task With Nulls ' "$LIST_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected created task title in list"; exit 1; }

echo "STEP: Cleanup — delete the created task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${delete_code}"; exit 1; }
rm -f "$TASK_ID_FILE"

echo "CODEVALID_TEST_ASSERTION_OK:create_task_with_null_optional_fields_success"
