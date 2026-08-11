#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="get_tasks_returns_task_fields_$(date +%s)_$$"
TASK_TITLE="fields-${CASE_SUFFIX}"

cleanup() {
  echo "STEP: Cleanup — delete created task fixture"
  if [ -n "${TASK_ID:-}" ]; then
    echo "PREREQ: deleting task ${TASK_ID}"
    curl -s -X DELETE "$BASE_URL/api/v1/tasks/${TASK_ID}" >/dev/null || true
  fi
}
trap cleanup EXIT

echo "STEP: Given — create a task with fields needed for list and schedule views"
GIVEN_HEADERS="$(mktemp)"
GIVEN_BODY="$(mktemp)"
GIVEN_REQUEST_BODY="{\"task_title\":\"${TASK_TITLE}\",\"task_description\":\"field coverage description\",\"start_date\":\"2024-06-10\",\"due_date\":\"2024-06-11\",\"priority\":\"P1\",\"remarks\":\"field coverage remarks\"}"
echo "PREREQ: create a task populated with key display fields"
echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY: ${GIVEN_REQUEST_BODY}"
GIVEN_CODE="$(curl -s -D "$GIVEN_HEADERS" -o "$GIVEN_BODY" -w '%{http_code}' -X POST "$BASE_URL/api/v1/tasks" -H 'Content-Type: application/json' --data "$GIVEN_REQUEST_BODY")"
echo "RESPONSE_STATUS: ${GIVEN_CODE}"
echo "RESPONSE_HEADERS:"
cat "$GIVEN_HEADERS"
echo "RESPONSE_BODY:"
cat "$GIVEN_BODY"
[ "$GIVEN_CODE" = "201" ] || { echo "ASSERTION_FAILED: expected HTTP 201 got ${GIVEN_CODE}"; exit 1; }
TASK_ID="$(jq -r '.id' "$GIVEN_BODY")"
[ "$TASK_ID" != "null" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

echo "STEP: When — request the full task list"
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

echo "STEP: Then — assert returned task object contains expected fields and types"
[ "$HTTP_CODE" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${HTTP_CODE}"; exit 1; }
jq -e --arg id "$TASK_ID" '
  map(select(.id == $id)) | length == 1
' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected exactly one matching created task in list"; exit 1; }
jq -e --arg id "$TASK_ID" '
  map(select(.id == $id)) | .[0] as $t |
  ($t.id | type == "string") and
  ($t.user_id == "demo-user") and
  ($t.task_title | type == "string") and
  ($t.task_description | type == "string") and
  ($t.start_date | type == "string") and
  ($t.due_date | type == "string") and
  ($t.priority == "P1") and
  ($t.remarks | type == "string") and
  ($t.created_date | type == "string") and
  ($t.start_date | test("^\\d{4}-\\d{2}-\\d{2}$")) and
  ($t.due_date | test("^\\d{4}-\\d{2}-\\d{2}$")) and
  ($t.created_date | test("^\\d{4}-\\d{2}-\\d{2}T"))
' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected task object to include required fields with correct types/formats"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_returns_task_fields"
