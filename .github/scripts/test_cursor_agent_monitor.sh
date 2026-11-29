#!/usr/bin/env bash
# Unit and mock-API tests for the GPT → Cursor monitor. No live API calls.
# Globals below are inputs to the sourced monitor, and some needles are literal shell text.
# shellcheck disable=SC2034,SC2016
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/cursor_agent_monitor.sh"

failures=0

pass() {
  printf 'PASS %s\n' "$1"
}

fail() {
  printf 'FAIL %s\n' "$1" >&2
  failures=$((failures + 1))
}

assert_eq() {
  local name="$1" got="$2" want="$3"
  if [[ "$got" == "$want" ]]; then
    pass "$name"
  else
    printf 'FAIL %s\n  got:  %s\n  want: %s\n' "$name" "$got" "$want" >&2
    failures=$((failures + 1))
  fi
}

assert_contains() {
  local name="$1" haystack="$2" needle="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    pass "$name"
  else
    printf 'FAIL %s: missing %s\n' "$name" "$needle" >&2
    failures=$((failures + 1))
  fi
}

assert_not_contains() {
  local name="$1" haystack="$2" needle="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    printf 'FAIL %s: found forbidden text\n' "$name" >&2
    failures=$((failures + 1))
  else
    pass "$name"
  fi
}

declare -a MOCK_STATUS=()
declare -a MOCK_HEADERS=()
declare -a MOCK_BODIES=()
MOCK_INDEX=0
declare -a REQUEST_METHODS=()
declare -a REQUEST_URLS=()
declare -a REQUEST_DATA=()
declare -a POSTED_COMMENTS=()

install_mocks() {
  cursor_http_request() {
    local method="$1"
    local url="$2"
    local data="${3:-}"
    REQUEST_METHODS+=("$method")
    REQUEST_URLS+=("$url")
    REQUEST_DATA+=("$data")
    if ((MOCK_INDEX >= ${#MOCK_STATUS[@]})); then
      echo "mock cursor API ran out of responses" >&2
      HTTP_STATUS="599"
      HTTP_HEADERS=""
      HTTP_BODY="exhausted"
      return 0
    fi
    HTTP_STATUS="${MOCK_STATUS[$MOCK_INDEX]}"
    HTTP_HEADERS="${MOCK_HEADERS[$MOCK_INDEX]}"
    HTTP_BODY="${MOCK_BODIES[$MOCK_INDEX]}"
    MOCK_INDEX=$((MOCK_INDEX + 1))
  }

  github_list_comment_bodies() {
    local comment
    if ((${#POSTED_COMMENTS[@]} == 0)); then
      return 0
    fi
    for comment in "${POSTED_COMMENTS[@]}"; do
      printf '%s\n' "$comment"
    done
  }

  github_post_comment() {
    POSTED_COMMENTS+=("$1")
  }
}

queue_http() {
  MOCK_STATUS+=("$1")
  MOCK_HEADERS+=("${2:-}")
  MOCK_BODIES+=("$3")
}

setup_env() {
  export CURSOR_API_KEY="super-secret-test-key"
  export GITHUB_REPOSITORY="Jongkyung-Ko/GuildMa"
  export ISSUE_NUMBER="61"
  export ISSUE_TITLE="[GPT→Cursor] Example"
  export ISSUE_BODY="Do the task."
  export ISSUE_URL="https://github.com/Jongkyung-Ko/GuildMa/issues/61"
  export GITHUB_SERVER_URL="https://github.com"
  export GITHUB_RUN_ID="999"
  export GITHUB_RUN_ATTEMPT="1"
  export GITHUB_TOKEN="github-token-should-not-leak"
  export ISSUE_NOTIFY_TOKEN="notify-token-should-not-leak"
  export CURSOR_MONITOR_FAST=1
  export CURSOR_MONITOR_SKIP_LABEL=1
  export CURSOR_MONITOR_MAX_POLLS=6
  export POLL_INTERVAL_SECONDS=60
  export MAX_RUNTIME_SECONDS=21000
  export SUMMARY_INTERVAL_SECONDS=600
  export MAX_TRANSIENT_ATTEMPTS=5
  export MAX_RETRY_AFTER_SECONDS=300
  export RESULT_MAX_CHARS=4000
  export ACTIONS_RUN_URL="https://github.com/Jongkyung-Ko/GuildMa/actions/runs/999"
  GITHUB_STEP_SUMMARY="$(mktemp)"
  export GITHUB_STEP_SUMMARY
  MONITOR_SLEEPS=()
  POSTED_COMMENTS=()
  MOCK_STATUS=()
  MOCK_HEADERS=()
  MOCK_BODIES=()
  MOCK_INDEX=0
  REQUEST_METHODS=()
  REQUEST_URLS=()
  REQUEST_DATA=()
  AGENT_ID=""
  AGENT_URL=""
  RUN_ID=""
  LAST_POLL_ERROR=""
  NOTIFY_MODE="issue-notify-token"
  SECONDS=0
}

run_main() {
  local stdout stderr
  stdout="$(mktemp)"
  stderr="$(mktemp)"
  set +e
  main >"$stdout" 2>"$stderr"
  RUN_RC=$?
  set -e
  RUN_STDOUT="$(cat "$stdout")"
  RUN_STDERR="$(cat "$stderr")"
  rm -f "$stdout" "$stderr"
}

count_occurrences() {
  local haystack="$1" needle="$2" rest="${1//"$2"/}"
  printf '%s\n' $(((${#haystack} - ${#rest}) / ${#needle}))
}

test_status_classes() {
  is_active_status CREATING && is_active_status RUNNING && is_active_status WAITING_FOR_BACKGROUND_WORK
  pass "active run statuses"
  if is_active_status ACTIVE || is_active_status IDLE || is_active_status FINISHED; then
    fail "lifecycle or terminal status was treated as active"
  else
    pass "ACTIVE and IDLE are not active run statuses"
  fi
  is_terminal_status FINISHED && is_terminal_status ERROR && is_terminal_status CANCELLED && is_terminal_status EXPIRED
  pass "terminal run statuses"
  if is_terminal_status ACTIVE || is_terminal_status IDLE || is_terminal_status RUNNING || is_terminal_status WAITING_FOR_BACKGROUND_WORK; then
    fail "non-terminal status was treated as terminal"
  else
    pass "lifecycle and active statuses are not terminal"
  fi
  assert_eq "finished label" "$(status_label FINISHED)" "completed"
  assert_eq "error label" "$(status_label ERROR)" "error"
  assert_eq "cancelled label" "$(status_label CANCELLED)" "cancelled"
  assert_eq "expired label" "$(status_label EXPIRED)" "expired"
  assert_eq "timeout label" "$(status_label TIMEOUT)" "timeout"
}

test_format_duration() {
  assert_eq "0s" "$(format_duration 0)" "0s"
  assert_eq "45s" "$(format_duration 45)" "45s"
  assert_eq "90s human" "$(format_duration 90)" "1m 30s"
  assert_eq "3661s human" "$(format_duration 3661)" "1h 1m 1s"
  assert_eq "bad duration" "$(format_duration no)" "unknown"
}

test_extract_pr_urls() {
  local json urls
  json='{"git":{"branches":[{"prUrl":"https://github.com/Jongkyung-Ko/GuildMa/pull/70"},{"prUrl":"https://github.com/Jongkyung-Ko/GuildMa/pull/70"},{"branch":"no-pr"},{"prUrl":"not a url"},{"prUrl":"https://github.com/Jongkyung-Ko/GuildMa/pull/71"}]}}'
  urls="$(extract_pr_urls "$json")"
  assert_eq "pr urls" "$urls" $'https://github.com/Jongkyung-Ko/GuildMa/pull/70\nhttps://github.com/Jongkyung-Ko/GuildMa/pull/71'
  assert_eq "no git" "$(extract_pr_urls '{"status":"FINISHED"}')" ""
}

test_retry_after_parser() {
  assert_eq "retry-after seconds" "$(parse_retry_after $'HTTP/1.1 429\r\nRetry-After: 12\r\n')" "12"
  local rc=0
  parse_retry_after $'Retry-After: Wed, 21 Oct 2015 07:28:00 GMT\r\n' >/dev/null || rc=$?
  assert_eq "http-date retry-after is not a delay number" "$rc" "1"
  rc=0
  parse_retry_after "" >/dev/null || rc=$?
  assert_eq "missing retry-after" "$rc" "1"
  MAX_RETRY_AFTER_SECONDS=300
  assert_eq "cap delay" "$(cap_delay 9999)" "300"
  assert_eq "keep delay" "$(cap_delay 12)" "12"
}

test_comment_shape() {
  setup_env
  AGENT_ID="bc-1"
  AGENT_URL="https://cursor.com/agents/bc-1"
  RUN_ID="run-2"
  NOTIFY_MODE="issue-notify-token"
  local comment
  comment="$(build_terminal_comment "bc-1" "completed" "Cursor agent completed" "14m 2s" "1m 30s" "Opened the pull request." "" $'https://github.com/Jongkyung-Ko/GuildMa/pull/70')"
  assert_contains "marker" "$comment" "<!-- cursor-agent-terminal:bc-1 -->"
  assert_contains "status" "$comment" "Status: \`completed\`"
  assert_contains "elapsed" "$comment" "Elapsed: 14m 2s"
  assert_contains "run duration" "$comment" "Run duration: 1m 30s"
  assert_contains "agent url" "$comment" "https://cursor.com/agents/bc-1"
  assert_contains "run id" "$comment" "run-2"
  assert_contains "pr" "$comment" "https://github.com/Jongkyung-Ko/GuildMa/pull/70"
  assert_contains "actions" "$comment" "https://github.com/Jongkyung-Ko/GuildMa/actions/runs/999"
  assert_contains "result" "$comment" "Opened the pull request."
  assert_contains "notify boundary" "$comment" "ChatGPT does not send a separate chat message."
  assert_not_contains "pat comment avoids bot caveat" "$comment" "github-actions[bot]"
  NOTIFY_MODE="github-actions-token"
  comment="$(build_terminal_comment "bc-1" "timeout" "Cursor agent monitor timed out" "350m 0s" "" "" "stopped polling" "")"
  assert_contains "timeout status" "$comment" "Status: \`timeout\`"
  assert_contains "no pr" "$comment" "Pull request: none"
  assert_contains "bot caveat" "$comment" "github-actions[bot]"
  assert_not_contains "timeout has no result heading" "$comment" "**Result**"
}

test_redact_and_retry() {
  setup_env
  install_mocks
  local stderr
  stderr="$(mktemp)"
  queue_http 401 $'HTTP/1.1 401\r\n' '{"message":"super-secret-test-key"}'
  local rc=0
  cursor_api_request GET "https://api.cursor.com/v1/agents/bc-1" 2>"$stderr" || rc=$?
  assert_eq "fatal status" "$rc" "2"
  assert_eq "no retry on 401" "$MOCK_INDEX" "1"
  assert_not_contains "stderr redacts key" "$(cat "$stderr")" "super-secret-test-key"
  assert_not_contains "error redacts key" "$CURSOR_API_ERROR" "super-secret-test-key"
  assert_contains "fatal error keeps context" "$CURSOR_API_ERROR" "HTTP 401"
  rm -f "$stderr"

  setup_env
  install_mocks
  queue_http 429 $'HTTP/1.1 429\r\nRetry-After: 12\r\n' "slow"
  queue_http 200 "" '{"ok":true}'
  rc=0
  cursor_api_request GET "https://api.cursor.com/v1/agents/bc-1" || rc=$?
  assert_eq "retry then success" "$rc" "0"
  assert_eq "retry body" "$CURSOR_API_BODY" '{"ok":true}'
  assert_eq "honors retry-after" "${MONITOR_SLEEPS[0]}" "12"

  setup_env
  install_mocks
  queue_http 429 $'HTTP/1.1 429\r\nRetry-After: 9999\r\n' "slow"
  queue_http 200 "" '{"ok":true}'
  cursor_api_request GET "https://api.cursor.com/v1/agents/bc-1"
  assert_eq "caps retry-after" "${MONITOR_SLEEPS[0]}" "300"

  setup_env
  install_mocks
  queue_http 503 "" "unavailable"
  queue_http 503 "" "unavailable"
  queue_http 200 "" '{"ok":true}'
  cursor_api_request GET "https://api.cursor.com/v1/agents/bc-1/runs/run-1"
  assert_eq "backoff first sleep" "${MONITOR_SLEEPS[0]}" "2"
  assert_eq "backoff second sleep" "${MONITOR_SLEEPS[1]}" "4"
  assert_eq "recovers from 503" "$CURSOR_API_BODY" '{"ok":true}'
}

test_defaults() {
  export CURSOR_API_KEY="x"
  export GITHUB_REPOSITORY="o/r"
  export ISSUE_NUMBER="1"
  export ISSUE_TITLE="t"
  unset POLL_INTERVAL_SECONDS MAX_RUNTIME_SECONDS SUMMARY_INTERVAL_SECONDS
  require_env
  assert_eq "default poll" "$POLL_INTERVAL_SECONDS" "60"
  assert_eq "default runtime" "$MAX_RUNTIME_SECONDS" "21000"
  assert_eq "default summary interval" "$SUMMARY_INTERVAL_SECONDS" "600"
}

test_launch_payload_protocol() {
  setup_env
  local payload
  payload="$(build_launch_payload)"
  assert_contains "design marker in prompt" "$payload" "[DESIGN REVIEW REQUIRED]"
  assert_contains "no ordinary snapshots" "$payload" "Ordinary coding does not include screenshots"
  assert_contains "screenshot honesty" "$payload" "No runtime screenshot captured"
  assert_contains "mandatory push" "$payload" 'git push -u origin HEAD'
  assert_contains "mandatory pr" "$payload" "Open or update a pull request against main"
  assert_eq "auto pr" "$(jq -r '.autoCreatePR' <<<"$payload")" "true"
  assert_eq "starting ref" "$(jq -r '.repos[0].startingRef' <<<"$payload")" "main"
  assert_contains "issue url" "$payload" "https://github.com/Jongkyung-Ko/GuildMa/issues/61"
  assert_not_contains "payload has no api key" "$payload" "super-secret-test-key"
}

test_happy_path_ignores_lifecycle_status() {
  setup_env
  install_mocks
  queue_http 201 "" '{"agent":{"id":"bc-1","status":"ACTIVE","url":"https://cursor.com/agents/bc-1","latestRunId":"run-1"},"run":{"id":"run-1","status":"CREATING"}}'
  queue_http 200 "" '{"id":"bc-1","status":"IDLE","latestRunId":"run-1","url":"https://cursor.com/agents/bc-1"}'
  queue_http 200 "" '{"id":"run-1","status":"RUNNING"}'
  queue_http 200 "" '{"id":"bc-1","status":"ACTIVE","latestRunId":"run-2","url":"https://cursor.com/agents/bc-1"}'
  queue_http 200 "" '{"id":"run-2","status":"FINISHED","durationMs":90000,"result":"Opened the pull request.","git":{"branches":[{"prUrl":"https://github.com/Jongkyung-Ko/GuildMa/pull/70"},{"prUrl":"https://github.com/Jongkyung-Ko/GuildMa/pull/70"},{"branch":"other"}]}}'
  run_main
  assert_eq "happy exit" "$RUN_RC" "0"
  assert_eq "started plus completed comments" "${#POSTED_COMMENTS[@]}" "2"
  assert_eq "one poll sleep" "${#MONITOR_SLEEPS[@]}" "1"
  assert_eq "poll interval sleep" "${MONITOR_SLEEPS[0]}" "60"
  local started="${POSTED_COMMENTS[0]}"
  local comment="${POSTED_COMMENTS[1]}"
  assert_contains "started marker" "$started" "<!-- cursor-agent-started:bc-1 -->"
  assert_contains "started status" "$started" "Status: \`started\`"
  assert_contains "completed" "$comment" "Status: \`completed\`"
  assert_contains "followed latest run" "$comment" "run-2"
  assert_contains "result text" "$comment" "Opened the pull request."
  assert_contains "pr link" "$comment" "https://github.com/Jongkyung-Ko/GuildMa/pull/70"
  assert_eq "pr listed once" "$(count_occurrences "$comment" "https://github.com/Jongkyung-Ko/GuildMa/pull/70")" "1"
  assert_contains "delivery note" "$comment" "Remote delivery looks complete"
  assert_contains "run duration from api" "$comment" "Run duration: 1m 30s"
  assert_not_contains "does not report IDLE as status" "$comment" "IDLE"
  assert_not_contains "does not report ACTIVE as status" "$comment" "ACTIVE"
  assert_not_contains "stdout hides key" "$RUN_STDOUT" "super-secret-test-key"
  assert_not_contains "stderr hides key" "$RUN_STDERR" "super-secret-test-key"
  assert_not_contains "comment hides key" "$comment" "super-secret-test-key"
  assert_not_contains "stderr hides notify token" "$RUN_STDERR" "notify-token-should-not-leak"
  assert_contains "summary has agent" "$(cat "$GITHUB_STEP_SUMMARY")" "bc-1"
  assert_not_contains "no bot warning when token set" "$RUN_STDERR" "ISSUE_NOTIFY_TOKEN is unset"
}

test_unknown_status_keeps_polling() {
  setup_env
  install_mocks
  queue_http 200 "" '{"agent":{"id":"bc-9","status":"ACTIVE","url":"https://cursor.com/agents/bc-9"},"run":{"id":"run-9","status":"CREATING"}}'
  queue_http 200 "" '{"id":"bc-9","status":"ARCHIVED","latestRunId":"run-9"}'
  queue_http 200 "" '{"id":"run-9","status":"QUEUED"}'
  queue_http 200 "" '{"id":"bc-9","status":"ARCHIVED","latestRunId":"run-9"}'
  queue_http 200 "" '{"id":"run-9","status":"FINISHED","result":"done after unknown"}'
  run_main
  assert_eq "unknown status still finishes" "$RUN_RC" "0"
  assert_eq "started plus completed for unknown path" "${#POSTED_COMMENTS[@]}" "2"
  assert_contains "finished after unknown" "${POSTED_COMMENTS[1]}" "done after unknown"
  assert_contains "missing pr warning" "${POSTED_COMMENTS[1]}" "finished without a pull request URL"
  assert_contains "logged unrecognized" "$RUN_STDERR" "Unrecognized run status 'QUEUED'"
}

test_error_status() {
  setup_env
  install_mocks
  queue_http 200 "" '{"agent":{"id":"bc-err","url":"https://cursor.com/agents/bc-err"},"run":{"id":"run-err","status":"CREATING"}}'
  queue_http 200 "" '{"id":"bc-err","status":"IDLE","latestRunId":"run-err"}'
  queue_http 200 "" '{"id":"run-err","status":"ERROR","error":"tool failed"}'
  run_main
  assert_eq "error exit" "$RUN_RC" "1"
  assert_eq "started plus error comments" "${#POSTED_COMMENTS[@]}" "2"
  assert_contains "error label" "${POSTED_COMMENTS[1]}" "Status: \`error\`"
  assert_contains "error result" "${POSTED_COMMENTS[1]}" "tool failed"
}

test_timeout_keeps_identifiers() {
  setup_env
  install_mocks
  export MAX_RUNTIME_SECONDS=0
  queue_http 200 "" '{"agent":{"id":"bc-time","url":"https://cursor.com/agents/bc-time","latestRunId":"run-time"},"run":{"id":"run-time","status":"CREATING"}}'
  run_main
  assert_eq "timeout exit" "$RUN_RC" "1"
  assert_eq "create only" "$MOCK_INDEX" "1"
  assert_eq "started plus timeout comments" "${#POSTED_COMMENTS[@]}" "2"
  assert_contains "started before timeout" "${POSTED_COMMENTS[0]}" "Status: \`started\`"
  local comment="${POSTED_COMMENTS[1]}"
  assert_contains "timeout label" "$comment" "Status: \`timeout\`"
  assert_contains "timeout agent id" "$comment" "bc-time"
  assert_contains "timeout run id" "$comment" "run-time"
  assert_contains "not cancelled" "$comment" "The Cursor agent was not cancelled"
  assert_contains "no second comment" "$comment" "will not post another comment"
}

test_launch_failure() {
  setup_env
  install_mocks
  queue_http 401 "" '{"message":"super-secret-test-key"}'
  run_main
  assert_eq "launch failure exit" "$RUN_RC" "1"
  assert_eq "one launch comment" "${#POSTED_COMMENTS[@]}" "1"
  local comment="${POSTED_COMMENTS[0]}"
  assert_contains "launch status" "$comment" "Status: \`error\`"
  assert_contains "launch heading" "$comment" "Cursor agent failed to launch"
  assert_contains "launch marker" "$comment" "<!-- cursor-agent-terminal:launch:999:1 -->"
  assert_not_contains "launch comment redacts key" "$comment" "super-secret-test-key"
  assert_not_contains "launch stderr redacts key" "$RUN_STDERR" "super-secret-test-key"
}

test_duplicate_comment_suppressed() {
  setup_env
  install_mocks
  AGENT_ID="bc-1"
  AGENT_URL="https://cursor.com/agents/bc-1"
  RUN_ID="run-1"
  post_started_update "bc-1"
  post_started_update "bc-1"
  post_terminal_update "bc-1" "completed" "Cursor agent completed" "1s" "" "done" "" ""
  post_terminal_update "bc-1" "completed" "Cursor agent completed" "1s" "" "done" "" ""
  assert_eq "started and terminal each once" "${#POSTED_COMMENTS[@]}" "2"
  assert_contains "started once" "${POSTED_COMMENTS[0]}" "<!-- cursor-agent-started:bc-1 -->"
  assert_contains "terminal once" "${POSTED_COMMENTS[1]}" "<!-- cursor-agent-terminal:bc-1 -->"
}

test_missing_notify_token_warns() {
  setup_env
  unset ISSUE_NOTIFY_TOKEN
  local stderr
  stderr="$(mktemp)"
  configure_tokens 2>"$stderr"
  assert_eq "fallback mode" "$NOTIFY_MODE" "github-actions-token"
  assert_contains "warns once" "$(cat "$stderr")" "ISSUE_NOTIFY_TOKEN is unset"
  assert_not_contains "warning hides github token" "$(cat "$stderr")" "github-token-should-not-leak"
  rm -f "$stderr"
}

test_workflow_contract() {
  local workflow="${ROOT}/../workflows/gpt-to-cursor.yml"
  local text
  text="$(cat "$workflow")"
  assert_contains "issue opened trigger" "$text" "types: [opened]"
  assert_contains "title prefix" "$text" "startsWith(github.event.issue.title, '[GPT→Cursor]')"
  assert_contains "issues write" "$text" "issues: write"
  assert_contains "job timeout" "$text" "timeout-minutes: 360"
  assert_contains "poll interval" "$text" 'POLL_INTERVAL_SECONDS: "60"'
  assert_contains "runtime under job cap" "$text" 'MAX_RUNTIME_SECONDS: "21000"'
  assert_contains "runs monitor" "$text" "bash .github/scripts/cursor_agent_monitor.sh"
  assert_contains "cursor secret" "$text" "secrets.CURSOR_API_KEY"
  assert_contains "optional notify secret" "$text" "secrets.ISSUE_NOTIFY_TOKEN"
  assert_contains "actions token in step env" "$text" "GITHUB_TOKEN: \${{ github.token }}"
  assert_not_contains "not a cron workflow" "$text" "schedule:"
  local script_text
  script_text="$(cat "${ROOT}/cursor_agent_monitor.sh")"
  assert_not_contains "script does not echo the key" "$script_text" 'echo "$CURSOR_API_KEY"'
  assert_not_contains "script does not printf the key" "$script_text" 'printf "%s\n" "$CURSOR_API_KEY"'
}

install_mocks
test_status_classes
test_format_duration
test_extract_pr_urls
test_retry_after_parser
test_comment_shape
test_redact_and_retry
test_defaults
test_launch_payload_protocol
test_happy_path_ignores_lifecycle_status
test_unknown_status_keeps_polling
test_error_status
test_timeout_keeps_identifiers
test_launch_failure
test_duplicate_comment_suppressed
test_missing_notify_token_warns
test_workflow_contract

if ((failures > 0)); then
  printf '%s test failure(s)\n' "$failures" >&2
  exit 1
fi
printf 'All monitor tests passed.\n'
