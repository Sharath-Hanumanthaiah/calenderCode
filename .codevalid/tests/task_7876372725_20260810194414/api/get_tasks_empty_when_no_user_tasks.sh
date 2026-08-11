#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="get_tasks_empty_when_no_user_tasks_$(date +%s)_$$"
OTHER_ID_ONE="empty-other-one-${CASE_SUFFIX}"
OTHER_ID_TWO="empty-other-two-${CASE_SUFFIX}"

cleanup() {
  echo "STEP: Cleanup — no demo-user tasks were created; nothing to remove via API"
}
trap cleanup EXIT

TASKS_FILE="/app/dist/server/data/tasks.json"
if [ ! -f "$TASKS_FILE" ]; then
  TASKS_FILE="/app/server/data/tasks.json"
fi
[ -f "$TASKS_FILE" ] || { echo "ASSERTION_FAILED: expected tasks store file at /app/dist/server/data/tasks.json or /app/server/data/tasks.json"; exit 1; }

echo "STEP: Given — ensure no demo-user tasks exist while other users may have tasks"
echo "PREREQ: overwrite file-backed store with only non-demo records"
tmp_json="$(mktemp)"
cat > "$tmp_json" <<EOF
[
  {
    "id": "${OTHER_ID_ONE}",
    "user_id": "other-user-a",
    "task_title": "other task one",
    "task_description": "not visible to demo user",
    "start_date": "2024-05-01",
    "due_date": "2024-05-02",
    "priority": "P1",
    "status": "pending",
    "effort": null,
    "remarks": null,
    "created_date": "2024-05-01T00:00:00.000Z",
    "completed_date": null,
    "is_completed": false,
    "recurrence_group_id": null,
    "recurrence_index": null,
    "recurrence_rule": null,
    "is_recurrence_master": false
  },
  {
    "id": "${OTHER_ID_TWO}",
    "user_id": "other-user-b",
    "task_title": "other task two",
    "task_description": "also not visible to demo user",
    "start_date": "2024-05-03",
    "due_date": "2024-05-04",
    "priority": "P2",
    "status": "pending",
    "effort": null,
    "remarks": null,
    "created_date": "2024-05-02T00:00:00.000Z",
    "completed_date": null,
    "is_completed": false,
    "recurrence_group_id": null,
    "recurrence_index": null,
    "recurrence_rule": null,
    "is_recurrence_master": false
  }
]
EOF
mv "$tmp_json" "$TASKS_FILE"

echo "STEP: When — fetch tasks for the demo user"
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

echo "STEP: Then — assert empty array is returned"
[ "$HTTP_CODE" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${HTTP_CODE}"; exit 1; }
CONTENT_TYPE="$(grep -i '^Content-Type:' "$WHEN_HEADERS" | tr -d '\r' || true)"
printf '%s' "$CONTENT_TYPE" | grep -iq 'application/json' || { echo "ASSERTION_FAILED: expected application/json content type"; exit 1; }
jq -e 'type == "array" and length == 0' "$WHEN_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected empty JSON array []"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_tasks_empty_when_no_user_tasks"
