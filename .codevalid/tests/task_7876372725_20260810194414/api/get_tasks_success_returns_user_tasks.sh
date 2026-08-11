#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="get_tasks_success_returns_user_tasks_$(date +%s)_$$"
DEMO_TITLE_ONE="demo-success-one-${CASE_SUFFIX}"
DEMO_TITLE_TWO="demo-success-two-${CASE_SUFFIX}"
OTHER_TITLE="other-success-${CASE_SUFFIX}"

cleanup() {
  echo "STEP: Cleanup — remove tasks created during setup"

  if [ -n "${DEMO_ID_ONE:-}" ]; then
    echo "PREREQ: deleting demo task 1 ${DEMO_ID_ONE}"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${DEMO_ID_ONE}" >/dev/null || true
  fi

  if [ -n "${DEMO_ID_TWO:-}" ]; then
    echo "PREREQ: deleting demo task 2 ${DEMO_ID_TWO}"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${DEMO_ID_TWO}" >/dev/null || true
  fi

  if [ -n "${OTHER_ID:-}" ]; then
    echo "PREREQ: attempted cleanup of non-demo task ${OTHER_ID} via public API is expected to be ignored if filtered"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${OTHER_ID}" >/dev/null || true
  fi
}
trap cleanup EXIT

create_task() {
  title="$1"
  body="$2"
  headers_file="$(mktemp)"
  body_file="$(mktemp)"

  echo "REQUEST_HEADERS: Content-Type: application/json"
  echo "REQUEST_BODY: ${body}"
  code="$(curl -s -D "$headers_file" -o "$body_file" -w '%{http_code}' \
    -X POST "$BASE_URL/api/v1/tasks" \
    -H 'Content-Type: application/json' \
    --data "$body")"
  echo "RESPONSE_STATUS: ${code}"
  echo "RESPONSE_HEADERS:"
  cat "$headers_file"
  echo "RESPONSE_BODY:"
  cat "$body_file"
  [ "$code" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${code}"; exit 1; }
  task_id="$(jq -r '.id' "$body_file")"
  [ "$task_id" != "null" ] || { echo "ASSERTION_FAILED: expected created task id for ${title}"; exit 1; }
  rm -f "$headers_file" "$body_file"
  printf '%s' "$task_id"
}

echo "STEP: Given — create demo-user tasks and one other-user task fixture"
DEMO_ID_ONE="$(create_task "$DEMO_TITLE_ONE" "{\"task_title\":\"${DEMO_TITLE_ONE}\",\"task_description\":\"demo task one\",\"start_date\":\"2024-03-01\",\"due_date\":\"2024-03-02\",\"priority\":\"P1\",\"remarks\":\"seed one\"}")"
sleep 1
DEMO_ID_TWO="$(create_task "$DEMO_TITLE_TWO" "{\"task_title\":\"${DEMO_TITLE_TWO}\",\"task_description\":\"demo task two\",\"start_date\":\"2024-03-03\",\"due_date\":\"2024-03-04\",\"priority\":\"P2\",\"remarks\":\"seed two\"}")"

OTHER_ID="other-user-${CASE_SUFFIX}"
TASKS_FILE="/app/dist/server/data/tasks.json"
if [ ! -f "$TASKS_FILE" ]; then
  TASKS_FILE="/app/server/data/tasks.json"
fi
[ -f "$TASKS_FILE" ] || { echo "ASSERTION_FAILED: expected tasks store file at /app/dist/server/data/tasks.json or /app/server/data/tasks.json"; exit 1; }

echo "PREREQ: inject one non-demo task directly into file-backed store to verify server-side filtering"
tmp_json="$(mktemp)"
jq --arg id "$OTHER_ID" --arg title "$OTHER_TITLE" '
  . + [{
    id: $id,
    user_id: "not-demo-user",
    task_title: $title,
    task_description: "other user task",
    start_date: "2024-03-05",
    due_date: "2024-03-06",
    priority: "P3",
    status: "pending",
    effort: null,
    remarks: "other user remark",
    created_date: "2024-03-05T00:00:00.000Z",
    completed_date: null,
    is_completed: false,
    recurrence_group_id: null,
    recurrence_index: null,
    recurrence_rule: null,
    is_recurrence_master: false
  }]
' "$TASKS_FILE" > "$tmp_json"
mv "$tmp_json" "$TASKS_FILE"

echo "STEP: When — request the task list"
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

echo "STEP: Then — assert successful response with demo user tasks only"
[ "$HTTP_CODE" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${HTTP_CODE}"; exit 1; }
jq -e 'type == "array"' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected response body to be a JSON array"; exit 1; }
COUNT="$(jq 'length' "$WHEN_BODY")"
[ "$COUNT" -ge 2 ] || { echo "ASSERTION_FAILED: expected at least 2 demo-user tasks got ${COUNT}"; exit 1; }
jq -e --arg id1 "$DEMO_ID_ONE" --arg id2 "$DEMO_ID_TWO" 'map(.id) | index($id1) != null and index($id2) != null' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected both created demo tasks in response"; exit 1; }
jq -e 'all(.[]; .user_id == "demo-user")' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected all returned tasks to belong to demo-user"; exit 1; }
jq -e --arg other "$OTHER_ID" 'map(.id) | index($other) == null' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected non-demo task to be filtered out"; exit 1; }
jq -e 'if length <= 1 then true else . as $arr | reduce range(0; length - 1) as $i (true; . and ($arr[$i].created_date >= $arr[$i+1].created_date)) end' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected tasks sorted by created_date descending"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_success_returns_user_tasks"
