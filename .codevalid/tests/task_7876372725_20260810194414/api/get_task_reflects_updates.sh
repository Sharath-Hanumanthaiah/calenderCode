#!/usr/bin/env sh
set -eu
BASE_URL="${BASE_URL:-http://app:6713}"
CASE_SUFFIX="$(date +%s)-$$"
TEST_ID="get_task_reflects_updates"
CREATE_HEADERS="/tmp/${TEST_ID}_create_headers_${CASE_SUFFIX}.txt"
CREATE_BODY="/tmp/${TEST_ID}_create_body_${CASE_SUFFIX}.json"
UPDATE_HEADERS="/tmp/${TEST_ID}_update_headers_${CASE_SUFFIX}.txt"
UPDATE_BODY="/tmp/${TEST_ID}_update_body_${CASE_SUFFIX}.json"
GET_HEADERS="/tmp/${TEST_ID}_get_headers_${CASE_SUFFIX}.txt"
GET_BODY="/tmp/${TEST_ID}_get_body_${CASE_SUFFIX}.json"
DELETE_HEADERS="/tmp/${TEST_ID}_delete_headers_${CASE_SUFFIX}.txt"
DELETE_BODY="/tmp/${TEST_ID}_delete_body_${CASE_SUFFIX}.json"
CREATE_REQ_BODY="/tmp/${TEST_ID}_create_req_${CASE_SUFFIX}.json"
UPDATE_REQ_BODY="/tmp/${TEST_ID}_update_req_${CASE_SUFFIX}.json"
TASK_ID_FILE="/tmp/${TEST_ID}_task_id_${CASE_SUFFIX}.txt"

cleanup_files() {
  if [ -f "$TASK_ID_FILE" ]; then
    TASK_ID="$(cat "$TASK_ID_FILE" 2>/dev/null || true)"
    if [ -n "${TASK_ID:-}" ]; then
      curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json' >/dev/null 2>&1 || true
    fi
  fi
  rm -f "$CREATE_HEADERS" "$CREATE_BODY" "$UPDATE_HEADERS" "$UPDATE_BODY" "$GET_HEADERS" "$GET_BODY" "$DELETE_HEADERS" "$DELETE_BODY" "$CREATE_REQ_BODY" "$UPDATE_REQ_BODY" "$TASK_ID_FILE"
}
trap cleanup_files EXIT

echo "STEP: Given — create a task and update its details"
echo "PREREQ: creating a task and then applying a PUT update before retrieval"
cat > "$CREATE_REQ_BODY" <<EOF
{
  "task_title": "Old title ${CASE_SUFFIX}",
  "task_description": "Old description ${CASE_SUFFIX}",
  "start_date": "2024-02-01",
  "due_date": "2024-02-10",
  "priority": "low",
  "remarks": null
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
grep -o '"id":"[^"]*"' "$CREATE_BODY" | head -n1 | sed 's/"id":"//; s/"$//' > "$TASK_ID_FILE"
TASK_ID="$(cat "$TASK_ID_FILE")"
[ -n "$TASK_ID" ] || { echo "ASSERTION_FAILED: expected created task id"; exit 1; }

cat > "$UPDATE_REQ_BODY" <<EOF
{
  "task_title": "Updated title ${CASE_SUFFIX}",
  "task_description": "Updated description ${CASE_SUFFIX}",
  "start_date": "2024-02-05",
  "due_date": "2024-02-15",
  "priority": "high",
  "remarks": "Added remarks ${CASE_SUFFIX}"
}
EOF

echo "REQUEST_HEADERS: Content-Type: application/json"
echo "REQUEST_BODY:"
cat "$UPDATE_REQ_BODY"
update_code="$(curl -sS -D "$UPDATE_HEADERS" -o "$UPDATE_BODY" -w '%{http_code}' -X PUT "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Content-Type: application/json' --data @"$UPDATE_REQ_BODY")"
echo "RESPONSE_STATUS: $update_code"
echo "RESPONSE_HEADERS:"
cat "$UPDATE_HEADERS"
echo "RESPONSE_BODY:"
cat "$UPDATE_BODY"
[ "$update_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from update got ${update_code}"; exit 1; }
grep -F '"task_title":"Updated title ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in update response"; exit 1; }
grep -F '"task_description":"Updated description ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated description in update response"; exit 1; }
grep -F '"start_date":"2024-02-05"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated start_date in update response"; exit 1; }
grep -F '"due_date":"2024-02-15"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date in update response"; exit 1; }
grep -F '"priority":"high"' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated priority in update response"; exit 1; }
grep -F '"remarks":"Added remarks ' "$UPDATE_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated remarks in update response"; exit 1; }

echo "STEP: When — retrieve the updated task by ID"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
get_code="$(curl -sS -D "$GET_HEADERS" -o "$GET_BODY" -w '%{http_code}' "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $get_code"
echo "RESPONSE_HEADERS:"
cat "$GET_HEADERS"
echo "RESPONSE_BODY:"
cat "$GET_BODY"

echo "STEP: Then — verify the GET response reflects the latest updates"
[ "$get_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 got ${get_code}"; exit 1; }
grep -F '"id":"'"$TASK_ID"'"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected returned id to match requested id"; exit 1; }
grep -F '"task_title":"Updated title ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated title in GET response"; exit 1; }
grep -F '"task_description":"Updated description ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated description in GET response"; exit 1; }
grep -F '"start_date":"2024-02-05"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated start_date in GET response"; exit 1; }
grep -F '"due_date":"2024-02-15"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated due_date in GET response"; exit 1; }
grep -F '"priority":"high"' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated priority in GET response"; exit 1; }
grep -F '"remarks":"Added remarks ' "$GET_BODY" >/dev/null || { echo "ASSERTION_FAILED: expected updated remarks in GET response"; exit 1; }

echo "STEP: Cleanup — delete the updated task"
echo "REQUEST_HEADERS: Accept: application/json"
echo "REQUEST_BODY:"
delete_code="$(curl -sS -D "$DELETE_HEADERS" -o "$DELETE_BODY" -w '%{http_code}' -X DELETE "$BASE_URL/api/v1/tasks/$TASK_ID" -H 'Accept: application/json')"
echo "RESPONSE_STATUS: $delete_code"
echo "RESPONSE_HEADERS:"
cat "$DELETE_HEADERS"
echo "RESPONSE_BODY:"
cat "$DELETE_BODY"
[ "$delete_code" = "200" ] || { echo "ASSERTION_FAILED: expected HTTP 200 from cleanup delete got ${delete_code}"; exit 1; }

echo "CODEVALID_TEST_ASSERTION_OK:get_task_reflects_updates"
