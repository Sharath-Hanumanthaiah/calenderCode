#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="get_tasks_filters_by_demo_user_$(date +%s)_$$"
DEMO_TITLE_ONE="demo-filter-one-${CASE_SUFFIX}"
DEMO_TITLE_TWO="demo-filter-two-${CASE_SUFFIX}"
OTHER_ID_ONE="other-filter-one-${CASE_SUFFIX}"
OTHER_ID_TWO="other-filter-two-${CASE_SUFFIX}"

cleanup() {
  echo "STEP: Cleanup — remove demo fixtures and file-injected non-demo fixtures"
  if [ -n "${DEMO_ID_ONE:-}" ]; then
    echo "PREREQ: deleting demo task ${DEMO_ID_ONE}"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${DEMO_ID_ONE}" >/dev/null || true
  fi
  if [ -n "${DEMO_ID_TWO:-}" ]; then
    echo "PREREQ: deleting demo task ${DEMO_ID_TWO}"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${DEMO_ID_TWO}" >/dev/null || true
  fi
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
  [ "$task_id" != "null" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }
  rm -f "$headers_file" "$body_file"
  printf '%s' "$task_id"
}

echo "STEP: Given — create demo-user tasks and inject non-demo tasks into the backing store"
DEMO_ID_ONE="$(create_task "{\"task_title\":\"${DEMO_TITLE_ONE}\",\"task_description\":\"visible demo one\",\"start_date\":\"2024-04-01\",\"due_date\":\"2024-04-02\"}")"
DEMO_ID_TWO="$(create_task "{\"task_title\":\"${DEMO_TITLE_TWO}\",\"task_description\":\"visible demo two\",\"start_date\":\"2024-04-03\",\"due_date\":\"2024-04-04\"}")"

TASKS_FILE="/app/dist/server/data/tasks.json"
if [ ! -f "$TASKS_FILE" ]; then
  TASKS_FILE="/app/server/data/tasks.json"
fi
[ -f "$TASKS_FILE" ] || { echo "ASSERTION_FAILED: expected tasks store file at /app/dist/server/data/tasks.json or /app/server/data/tasks.json"; exit 1; }

echo "PREREQ: add two non-demo tasks directly so GET filtering can be validated"
tmp_json="$(mktemp)"
jq --arg id1 "$OTHER_ID_ONE" --arg id2 "$OTHER_ID_TWO" '
  . + [
    {
      id: $id1,
      user_id: "another-user",
      task_title: "hidden task one",
      task_description: "should not be returned",
      start_date: "2024-04-05",
      due_date: "2024-04-06",
      priority: "P1",
      status: "pending",
      effort: null,
      remarks: null,
      created_date: "2024-04-05T00:00:00.000Z",
      completed_date: null,
      is_completed: false,
      recurrence_group_id: null,
      recurrence_index: null,
      recurrence_rule: null,
      is_recurrence_master: false
    },
    {
      id: $id2,
      user_id: "someone-else",
      task_title: "hidden task two",
      task_description: "also should not be returned",
      start_date: "2024-04-07",
      due_date: "2024-04-08",
      priority: "P2",
      status: "pending",
      effort: null,
      remarks: null,
      created_date: "2024-04-06T00:00:00.000Z",
      completed_date: null,
      is_completed: false,
      recurrence_group_id: null,
      recurrence_index: null,
      recurrence_rule: null,
      is_recurrence_master: false
    }
  ]
' "$TASKS_FILE" > "$tmp_json"
mv "$tmp_json" "$TASKS_FILE"

echo "STEP: When — fetch all visible tasks"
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

echo "STEP: Then — assert only demo user tasks are returned"
[ "$HTTP_CODE" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${HTTP_CODE}"; exit 1; }
jq -e 'type == "array"' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected response array"; exit 1; }
jq -e 'all(.[]; .user_id == "demo-user")' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: response contained non-demo user_id"; exit 1; }
jq -e --arg demo1 "$DEMO_ID_ONE" --arg demo2 "$DEMO_ID_TWO" 'map(.id) | index($demo1) != null and index($demo2) != null' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected demo tasks to be present"; exit 1; }
jq -e --arg other1 "$OTHER_ID_ONE" --arg other2 "$OTHER_ID_TWO" 'map(.id) | index($other1) == null and index($other2) == null' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected tasks from other users to be absent"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_filters_by_demo_user"
