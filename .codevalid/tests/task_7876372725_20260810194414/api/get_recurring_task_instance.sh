#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_recurring_task_instance"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
TARGET_ID_FILE="/tmp/${TEST_ID}_target_id_${CASE_SUFFIX}.txt"
GROUP_ID_FILE="/tmp/${TEST_ID}_group_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  if [ -f "$TARGET_ID_FILE" ]; then
    TARGET_ID="$(cat "$TARGET_ID_FILE" 2>/dev/null || true)"
    if [ -n "${TARGET_ID:-}" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=series" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  fi
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$GET_HEADERS" "$GET_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$CREATE_REQ_BODY" "$TARGET_ID_FILE" "$GROUP_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a recurring weekly task series with multiple occurrences"
echo "PREREQ: creating a recurring task series via POST /api/v1/tasks"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Weekly standup ${CASE_SUFFIX}",
  "task_description": "Recurring task instance retrieval ${CASE_SUFFIX}",
  "start_date": "2024-03-01",
  "due_date": "2024-03-01",
  "priority": "medium",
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
[ "$create_code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${create_code}"; exit 1; }
grep -F '"recurrence_group_id":"' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id in recurring create response"; exit 1; }
grep -F '"recurrence_index":1' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected at least a second occurrence in recurring create response"; exit 1; }
python3 - <<'PY' "$CREATE_BODY" "$TARGET_ID_FILE" "$GROUP_ID_FILE"
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as fh:
    data = json.load(fh)
if not isinstance(data, list) or len(data) < 2:
    raise SystemExit('ASSERTION_FAILED: expected recurring create to return multiple occurrences')
target = data[1]
with open(sys.argv[2], 'w', encoding='utf-8') as fh:
    fh.write(target['id'])
with open(sys.argv[3], 'w', encoding='utf-8') as fh:
    fh.write(target['recurrence_group_id'] or '')
PY
TARGET_ID="$(cat "$TARGET_ID_FILE")"
GROUP_ID="$(cat "$GROUP_ID_FILE")"
[ -n "$TARGET_ID" ] || { echo "ASSERTION_FAILED: expected target recurring occurrence id"; exit 1; }
[ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

echo "STEP: When — retrieve a recurring task occurrence by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TARGET_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the recurring occurrence is returned with recurrence metadata"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$TARGET_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned recurring task id to match requested id"; exit 1; }
grep -F '"task_title":"Weekly standup ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring task title in GET response"; exit 1; }
grep -F '"start_date":"2024-03-08"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring occurrence start_date 2024-03-08"; exit 1; }
grep -F '"due_date":"2024-03-08"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurring occurrence due_date 2024-03-08"; exit 1; }
grep -F '"priority":"medium"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected priority medium in GET response"; exit 1; }
grep -F '"recurrence_group_id":"'"$GROUP_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id in GET response"; exit 1; }
grep -F '"recurrence_index":1' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_index 1 for the selected occurrence"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TARGET_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_recurring_task_instance"
