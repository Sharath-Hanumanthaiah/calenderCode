#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_without_recurrent_field"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  if [ -f "$TASK_ID_FILE" ]; then
    TASK_ID="$(cat "$TASK_ID_FILE" 2>/dev/null || true)"
    if [ -n "${TASK_ID:-}" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  fi
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$GET_HEADERS" "$GET_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$CREATE_REQ_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a one-off task without any recurrence payload"
echo "PREREQ: creating a standalone task through POST /api/v1/tasks"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Standalone task ${CASE_SUFFIX}",
  "task_description": "One-off task with no recurrence",
  "start_date": "2024-06-01",
  "due_date": "2024-06-02",
  "priority": "low",
  "remarks": "no recurrence"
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
grep -F '"recurrence_group_id":null' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected null recurrence_group_id in create response"; exit 1; }
grep -F '"recurrence_rule":null' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected null recurrence_rule in create response"; exit 1; }
grep -o '"id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — retrieve the standalone task by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the task remains non-recurring in the GET response"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned id to match requested id"; exit 1; }
grep -F '"recurrence_group_id":null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected null recurrence_group_id in GET response"; exit 1; }
grep -F '"recurrence_rule":null' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected null recurrence_rule in GET response"; exit 1; }
grep -F '"is_recurrence_master":false' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_recurrence_master false for non-recurring task"; exit 1; }

echo "STEP: Cleanup — delete the created standalone task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_task_without_recurrent_field"
