#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_recurring_series_root"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
ROOT_ID_FILE="/tmp/${TEST_ID}_root_id_${CASE_SUFFIX}.txt"
GROUP_ID_FILE="/tmp/${TEST_ID}_group_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  if [ -f "$ROOT_ID_FILE" ]; then
    ROOT_ID="$(cat "$ROOT_ID_FILE" 2>/dev/null || true)"
    if [ -n "${ROOT_ID:-}" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  fi
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$GET_HEADERS" "$GET_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$CREATE_REQ_BODY" "$ROOT_ID_FILE" "$GROUP_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a daily recurring task series and identify the series root"
echo "PREREQ: creating a recurring series via POST /api/v1/tasks"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Series root task ${CASE_SUFFIX}",
  "task_description": "Daily recurring root ${CASE_SUFFIX}",
  "start_date": "2024-05-28",
  "due_date": "2024-05-29",
  "priority": "medium",
  "remarks": "root remarks ${CASE_SUFFIX}",
  "recurrence": {
    "frequency": "daily",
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
grep -F '"is_recurrence_master":true' "$CREATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence master in create response"; exit 1; }
python3 - <<'PY' "$CREATE_BODY" "$ROOT_ID_FILE" "$GROUP_ID_FILE"
import json, sys
with open(sys.argv[1], 'r', encoding='utf-8') as fh:
    data = json.load(fh)
if not isinstance(data, list) or len(data) < 1:
    raise SystemExit('ASSERTION_FAILED: expected recurring create to return at least one occurrence')
root = data[0]
with open(sys.argv[2], 'w', encoding='utf-8') as fh:
    fh.write(root['id'])
with open(sys.argv[3], 'w', encoding='utf-8') as fh:
    fh.write(root['recurrence_group_id'] or '')
PY
ROOT_ID="$(cat "$ROOT_ID_FILE")"
GROUP_ID="$(cat "$GROUP_ID_FILE")"
[ -n "$ROOT_ID" ] || { echo "ASSERTION_FAILED: expected recurring root id"; exit 1; }
[ -n "$GROUP_ID" ] || { echo "ASSERTION_FAILED: expected recurrence group id"; exit 1; }

echo "STEP: When — retrieve the recurring series root by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$ROOT_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the root record contains recurrence definition metadata"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$ROOT_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned root id to match requested id"; exit 1; }
grep -F '"recurrence_group_id":"'"$GROUP_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_group_id in GET response"; exit 1; }
grep -F '"is_recurrence_master":true' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected is_recurrence_master true for the series root"; exit 1; }
grep -F '"recurrence_rule":{' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected recurrence_rule object in root response"; exit 1; }
grep -F '"frequency":"daily"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected daily recurrence frequency in root response"; exit 1; }

echo "STEP: Cleanup — delete the recurring series"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$ROOT_ID?scope=series" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_recurring_series_root"
