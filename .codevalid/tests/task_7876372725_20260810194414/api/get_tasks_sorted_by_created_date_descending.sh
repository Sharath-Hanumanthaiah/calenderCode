#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="get_tasks_sorted_by_created_date_descending_$(date +%s)_$$"
TITLE_A="sort-a-${CASE_SUFFIX}"
TITLE_B="sort-b-${CASE_SUFFIX}"
TITLE_C="sort-c-${CASE_SUFFIX}"

cleanup() {
  echo "STEP: Cleanup — delete created sort fixtures"
  if [ -n "${ID_A:-}" ]; then curl -s -X DELETE "$BASE_URL/api/v1/tasks/${ID_A}" >/dev/null || true; fi
  if [ -n "${ID_B:-}" ]; then curl -s -X DELETE "$BASE_URL/api/v1/tasks/${ID_B}" >/dev/null || true; fi
  if [ -n "${ID_C:-}" ]; then curl -s -X DELETE "$BASE_URL/api/v1/tasks/${ID_C}" >/dev/null || true; fi
}
trap cleanup EXIT

create_task() {
  body="$1"
  headers_file="$(mktemp)"
  body_file="$(mktemp)"
  echo "REQUEST_HEADERS: Content-Type: application/json"
  echo "REQUEST_BODY: ${body}"
  code="$(curl -s -D "$headers_file" -o "$body_file" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data "$body")"
  echo "RESPONSE_STATUS: ${code}"
  echo "RESPONSE_HEADERS:"
  cat "$headers_file"
  echo "RESPONSE_BODY:"
  cat "$body_file"
  [ "$code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code}"; exit 1; }
  task_id="$(jq -r '.id' "$body_file")"
  [ "$task_id" != "null" ] || { echo "ASSERTION_FAILED: expected created id"; exit 1; }
  rm -f "$headers_file" "$body_file"
  printf '%s' "$task_id"
}

echo "STEP: Given — create three demo-user tasks in known creation order"
ID_A="$(create_task "{\"task_title\":\"${TITLE_A}\",\"task_description\":\"oldest\",\"start_date\":\"2024-01-01\",\"due_date\":\"2024-01-02\"}")"
sleep 1
ID_B="$(create_task "{\"task_title\":\"${TITLE_B}\",\"task_description\":\"middle\",\"start_date\":\"2024-01-03\",\"due_date\":\"2024-01-04\"}")"
sleep 1
ID_C="$(create_task "{\"task_title\":\"${TITLE_C}\",\"task_description\":\"newest\",\"start_date\":\"2024-01-05\",\"due_date\":\"2024-01-06\"}")"

echo "STEP: When — request the task list after creating three ordered tasks"
WHEN_HEADERS="$(mktemp)"
WHEN_BODY="$(mktemp)"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY: <empty>"
HTTP_CODE="$(curl -s -D "$WHEN_HEADERS" -o "$WHEN_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks")"
echo "RESPONSE_STATUS: ${HTTP_CODE}"
echo "RESPONSE_HEADERS:"
cat "$WHEN_HEADERS"
echo "RESPONSE_BODY:"
cat "$WHEN_BODY"

echo "STEP: Then — verify created_date descending ordering"
[ "$HTTP_CODE" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${HTTP_CODE}"; exit 1; }
jq -e 'type == "array"' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected response array"; exit 1; }
jq -e --arg a "$ID_A" --arg b "$ID_B" --arg c "$ID_C" '
  [map(.id) | index($c), map(.id) | index($b), map(.id) | index($a)] as $idx
  | ($idx[0] != null and $idx[1] != null and $idx[2] != null and ($idx[0] < $idx[1]) and ($idx[1] < $idx[2]))
' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected newest task first, then middle, then oldest"; exit 1; }
jq -e 'if length <= 1 then true else . as $arr | reduce range(0; length - 1) as $i (true; . and ($arr[$i].created_date >= $arr[$i+1].created_date)) end' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: created_date values are not in descending order"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_sorted_by_created_date_descending"
