#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_wrong_user_ownership"
STORE_PATH="/app/server/data/tasks.json"
BACKUP_PATH="/tmp/${TEST_ID}_tasks_backup_${CASE_SUFFIX}.json"
SEED_PAYLOAD="/tmp/${TEST_ID}_seed_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
FOREIGN_ID="11111111-1111-4111-8111-$(printf '%012d' "$$")"

cleanup_files() {
  if [ -f "$BACKUP_PATH" ]; then
    cp "$BACKUP_PATH" "$STORE_PATH"
  fi
  rm -f "$BACKUP_PATH" "$SEED_PAYLOAD" "$GET_HEADERS" "$GET_BODY"
}
trap cleanup_files EXIT

echo "STEP: Given — seed a task that belongs to a different user into the file store"
echo "PREREQ: backing up and modifying the task JSON store with a foreign-user task"
cp "$STORE_PATH" "$BACKUP_PATH"
cat > "$SEED_PAYLOAD" <<EOF
[
  {
    "id": "$FOREIGN_ID",
    "user_id": "foreign-user-${CASE_SUFFIX}",
    "task_title": "Foreign Task ${CASE_SUFFIX}",
    "task_description": "Hidden from demo user",
    "start_date": "2024-03-01",
    "due_date": "2024-03-05",
    "priority": "P2",
    "status": "pending",
    "effort": null,
    "remarks": "foreign ownership",
    "created_date": "2024-03-01T00:00:00.000Z",
    "completed_date": null,
    "is_completed": false,
    "recurrence_group_id": null,
    "recurrence_index": null,
    "recurrence_rule": null,
    "is_recurrence_master": false
  }
]
EOF
cp "$SEED_PAYLOAD" "$STORE_PATH"

echo "STEP: When — request the foreign-user task as the demo user"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$FOREIGN_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify user isolation returns task not found"
[ "$get_code" = "404" ] || { echo "ASSERTION_FAILED: expected HTTP 404 got ${get_code}"; exit 1; }
grep -F '"error":"Task not found"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected Task not found for foreign-owned task"; exit 1; }

echo "STEP: Cleanup — restore the original task store"
cp "$BACKUP_PATH" "$STORE_PATH"
echo "CODEVALID_TEST_ASSERTION_OK:get_task_wrong_user_ownership"
