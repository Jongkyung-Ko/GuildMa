#!/usr/bin/env bash
# Launch a Cursor Cloud Agent for a [GPT→Cursor] issue and poll its run
# until a terminal status, timeout, or a fatal API error.
#
# Polling is a loop inside this GitHub-hosted job (sleep between polls).
# It is not a cron schedule. Run status comes from Get A Run. Agent
# lifecycle values ACTIVE / IDLE / ARCHIVED are not run status.
set -euo pipefail

CURSOR_API_BASE="${CURSOR_API_BASE:-https://api.cursor.com}"
POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-60}"
MAX_RUNTIME_SECONDS="${MAX_RUNTIME_SECONDS:-21000}"
SUMMARY_INTERVAL_SECONDS="${SUMMARY_INTERVAL_SECONDS:-600}"
MAX_TRANSIENT_ATTEMPTS="${MAX_TRANSIENT_ATTEMPTS:-5}"
MAX_RETRY_AFTER_SECONDS="${MAX_RETRY_AFTER_SECONDS:-300}"
RESULT_MAX_CHARS="${RESULT_MAX_CHARS:-4000}"
CURL_MAX_TIME="${CURL_MAX_TIME:-30}"

AGENT_ID=""
AGENT_URL=""
RUN_ID=""
NOTIFY_MODE="github-actions-token"
LAST_POLL_ERROR=""
MONITOR_DEADLINE=0
LAST_SUMMARY_STATUS=""
LAST_SUMMARY_AT=0
CURSOR_API_BODY=""
CURSOR_API_ERROR=""
HTTP_STATUS=""
HTTP_BODY=""
HTTP_HEADERS=""
MONITOR_SLEEPS=()

log_info() {
  printf '%s\n' "$*" >&2
}

redact_text() {
  local text="$1"
  if [[ -z "${CURSOR_API_KEY:-}" ]]; then
    printf '%s\n' "$text"
    return 0
  fi
  CURSOR_REDACT_TEXT="$text" python3 - <<'PY'
import os
text = os.environ.get("CURSOR_REDACT_TEXT", "")
key = os.environ.get("CURSOR_API_KEY", "")
if key:
    text = text.replace(key, "***redacted***")
print(text, end="")
PY
}

append_summary() {
  local line="$1"
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    printf '%s\n' "$line" >>"$GITHUB_STEP_SUMMARY"
  fi
}

require_commands() {
  local cmd
  for cmd in curl jq gh python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      echo "::error::Required command '$cmd' is not installed." >&2
      return 1
    fi
  done
}

require_positive_integer() {
  local name="$1"
  local value="$2"
  if [[ ! "$value" =~ ^[0-9]+$ ]]; then
    echo "::error::${name} must be a non-negative integer." >&2
    return 1
  fi
}

require_env() {
  local missing=0
  if [[ -z "${CURSOR_API_KEY:-}" ]]; then
    echo "::error::Repository secret CURSOR_API_KEY is missing." >&2
    missing=1
  fi
  if [[ -z "${GITHUB_REPOSITORY:-}" ]]; then
    echo "::error::GITHUB_REPOSITORY is missing." >&2
    missing=1
  fi
  if [[ -z "${ISSUE_NUMBER:-}" ]]; then
    echo "::error::ISSUE_NUMBER is missing." >&2
    missing=1
  fi
  if [[ -z "${ISSUE_TITLE:-}" ]]; then
    echo "::error::ISSUE_TITLE is missing." >&2
    missing=1
  fi
  ISSUE_BODY="${ISSUE_BODY:-}"
  ISSUE_URL="${ISSUE_URL:-}"
  GITHUB_SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
  GITHUB_RUN_ID="${GITHUB_RUN_ID:-local}"
  GITHUB_RUN_ATTEMPT="${GITHUB_RUN_ATTEMPT:-1}"
  ACTIONS_RUN_URL="${ACTIONS_RUN_URL:-${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}}"
  POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-60}"
  MAX_RUNTIME_SECONDS="${MAX_RUNTIME_SECONDS:-21000}"
  SUMMARY_INTERVAL_SECONDS="${SUMMARY_INTERVAL_SECONDS:-600}"
  MAX_TRANSIENT_ATTEMPTS="${MAX_TRANSIENT_ATTEMPTS:-5}"
  MAX_RETRY_AFTER_SECONDS="${MAX_RETRY_AFTER_SECONDS:-300}"
  RESULT_MAX_CHARS="${RESULT_MAX_CHARS:-4000}"
  CURL_MAX_TIME="${CURL_MAX_TIME:-30}"
  CURSOR_API_BASE="${CURSOR_API_BASE:-https://api.cursor.com}"
  require_positive_integer POLL_INTERVAL_SECONDS "$POLL_INTERVAL_SECONDS"
  require_positive_integer MAX_RUNTIME_SECONDS "$MAX_RUNTIME_SECONDS"
  require_positive_integer SUMMARY_INTERVAL_SECONDS "$SUMMARY_INTERVAL_SECONDS"
  require_positive_integer MAX_TRANSIENT_ATTEMPTS "$MAX_TRANSIENT_ATTEMPTS"
  require_positive_integer MAX_RETRY_AFTER_SECONDS "$MAX_RETRY_AFTER_SECONDS"
  require_positive_integer RESULT_MAX_CHARS "$RESULT_MAX_CHARS"
  if (( MAX_TRANSIENT_ATTEMPTS < 1 )); then
    echo "::error::MAX_TRANSIENT_ATTEMPTS must be at least 1." >&2
    return 1
  fi
  if (( missing != 0 )); then
    return 1
  fi
}

configure_tokens() {
  if [[ -n "${ISSUE_NOTIFY_TOKEN:-}" ]]; then
    GH_TOKEN="$ISSUE_NOTIFY_TOKEN"
    NOTIFY_MODE="issue-notify-token"
    log_info "Issue comments will use ISSUE_NOTIFY_TOKEN so GitHub can notify participants."
  else
    GH_TOKEN="${GITHUB_TOKEN:-}"
    NOTIFY_MODE="github-actions-token"
    echo "::warning::ISSUE_NOTIFY_TOKEN is unset. The completion comment is posted as github-actions[bot], and GitHub may suppress inbox and email notifications for that token." >&2
  fi
  export GH_TOKEN
  if [[ -z "${GH_TOKEN}" ]]; then
    echo "::error::No GitHub token available to comment on the issue." >&2
    return 1
  fi
}

design_review_protocol_text() {
  cat <<'EOF'
Design-review protocol (only when a material visual or design choice blocks the task, or the user must confirm a meaningful UI result):
- Stay inside the task issue. Ordinary coding does not include screenshots or progress snapshots.
- Post at most one GitHub issue comment for that decision. The first line must be exactly `[DESIGN REVIEW REQUIRED]`.
- Ask one short question and add the label `needs-design-approval` once.
- Include one real Godot runtime screenshot captured with a display (`DISPLAY` and the x11 driver) using the capture scripts in AGENTS.md. Capture at 1920×1080; add 1280×800 (Steam Deck) only when the layout changes substantially. Phone sizes are not checked.
- Link or attach that screenshot file. A mockup, a generated image, or a description presented as a screenshot does not qualify.
- If Godot or a real display capture is unavailable, write `No runtime screenshot captured`, state the exact limitation, and include the recommended capture command from AGENTS.md. Finish without claiming a screenshot exists.
- After posting the request, finish the run. Do not idle-wait for the reply inside the agent.
- GPT reviews the screenshot when the user opens this issue in chat. ChatGPT does not receive the image automatically and does not push a chat message.
EOF
}

build_launch_payload() {
  local instructions protocol prompt name repo_url
  instructions=$(cat <<'EOF'
You are the implementation agent for GuildMaster.

Follow AGENTS.md and all applicable .cursor/rules. Never merge to main. Do not claim visual PASS without independent visual QA.

Delivery is mandatory before you finish:
1. Work on a feature branch named cursor/...
2. Commit the completed work with a clear message.
3. Always `git push -u origin HEAD` so the remote has the branch. Local-only work is a failure.
4. Open or update a pull request against main (autoCreatePR is enabled; still verify the PR exists).
5. Put the PR URL in your final result summary.
6. Run relevant tests before that push/PR step.

Read docs/gpt-to-cursor.md and follow the design-review protocol below.
EOF
)
  protocol=$(design_review_protocol_text)
  prompt=$(jq -rn \
    --arg instructions "$instructions" \
    --arg protocol "$protocol" \
    --arg url "$ISSUE_URL" \
    --arg title "$ISSUE_TITLE" \
    --arg body "$ISSUE_BODY" \
    '$instructions + "\n\n" + $protocol + "\n\nTask issue: " + $url + "\nTitle: " + $title + "\n\n" + $body')
  name="${ISSUE_TITLE:0:100}"
  repo_url="https://github.com/${GITHUB_REPOSITORY}"
  jq -n \
    --arg prompt "$prompt" \
    --arg repo "$repo_url" \
    --arg name "$name" \
    '{prompt:{text:$prompt}, name:$name, repos:[{url:$repo, startingRef:"main"}], autoCreatePR:true}'
}

is_active_status() {
  case "$1" in
    CREATING | RUNNING | WAITING_FOR_BACKGROUND_WORK) return 0 ;;
    *) return 1 ;;
  esac
}

is_terminal_status() {
  case "$1" in
    FINISHED | ERROR | CANCELLED | EXPIRED) return 0 ;;
    *) return 1 ;;
  esac
}

status_label() {
  case "$1" in
    FINISHED) printf 'completed\n' ;;
    ERROR) printf 'error\n' ;;
    CANCELLED) printf 'cancelled\n' ;;
    EXPIRED) printf 'expired\n' ;;
    TIMEOUT) printf 'timeout\n' ;;
    *) printf 'error\n' ;;
  esac
}

heading_for_label() {
  case "$1" in
    completed) printf 'Cursor agent completed\n' ;;
    cancelled) printf 'Cursor agent cancelled\n' ;;
    expired) printf 'Cursor agent expired\n' ;;
    timeout) printf 'Cursor agent monitor timed out\n' ;;
    *) printf 'Cursor agent failed\n' ;;
  esac
}

format_duration() {
  local total="$1"
  local hours minutes seconds
  if [[ ! "$total" =~ ^[0-9]+$ ]]; then
    printf 'unknown\n'
    return 0
  fi
  hours=$((total / 3600))
  minutes=$(((total % 3600) / 60))
  seconds=$((total % 60))
  if ((hours > 0)); then
    printf '%dh %dm %ds\n' "$hours" "$minutes" "$seconds"
  elif ((minutes > 0)); then
    printf '%dm %ds\n' "$minutes" "$seconds"
  else
    printf '%ds\n' "$seconds"
  fi
}

truncate_text() {
  local text="$1"
  local max="$2"
  if ((${#text} <= max)); then
    printf '%s' "$text"
    return 0
  fi
  printf '%s\n(truncated)' "${text:0:max}"
}

extract_pr_urls() {
  local json="$1"
  jq -r '
    [ .git.branches[]?.prUrl // empty
      | select(type == "string" and test("^https?://"))
    ] | unique | .[]
  ' <<<"$json"
}

parse_retry_after() {
  local headers="$1"
  local line value
  # mawk does not honor IGNORECASE, so match the header with grep -i.
  line=$(printf '%s\n' "$headers" | tr -d '\r' | grep -i -m 1 '^[[:space:]]*retry-after:' || true)
  if [[ -z "$line" ]]; then
    return 1
  fi
  value="${line#*:}"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  if [[ "$value" =~ ^[0-9]+$ ]]; then
    printf '%s\n' "$value"
    return 0
  fi
  return 1
}

cap_delay() {
  local value="$1"
  if ((value < 0)); then
    value=0
  fi
  if ((value > MAX_RETRY_AFTER_SECONDS)); then
    value=$MAX_RETRY_AFTER_SECONDS
  fi
  printf '%s\n' "$value"
}

monitor_sleep() {
  local seconds="$1"
  MONITOR_SLEEPS+=("$seconds")
  if [[ "${CURSOR_MONITOR_FAST:-}" == "1" ]]; then
    return 0
  fi
  sleep "$seconds"
}

is_transient_status() {
  case "$1" in
    000 | 408 | 425 | 429 | 500 | 502 | 503 | 504) return 0 ;;
    *) return 1 ;;
  esac
}

cursor_http_request() {
  local method="$1"
  local url="$2"
  local data="${3:-}"
  local hdr body code
  hdr=$(mktemp)
  body=$(mktemp)
  local -a args=(
    --silent
    --show-error
    --max-time "${CURL_MAX_TIME}"
    --output "$body"
    --dump-header "$hdr"
    --write-out '%{http_code}'
    --user "${CURSOR_API_KEY}:"
    --header "Accept: application/json"
    --request "$method"
    --url "$url"
  )
  if [[ -n "$data" ]]; then
    args+=(--header "Content-Type: application/json" --data "$data")
  fi
  code=$(curl "${args[@]}" || true)
  HTTP_STATUS="${code:-000}"
  if [[ -z "$HTTP_STATUS" ]]; then
    HTTP_STATUS="000"
  fi
  HTTP_BODY=$(cat "$body" 2>/dev/null || true)
  HTTP_HEADERS=$(cat "$hdr" 2>/dev/null || true)
  rm -f "$hdr" "$body"
}

request_path() {
  local url="$1"
  printf '%s\n' "${url#"$CURSOR_API_BASE"}"
}

cursor_api_request() {
  local method="$1"
  local url="$2"
  local data="${3:-}"
  local attempt=1
  local delay=2
  local snippet="" delay_for path
  CURSOR_API_BODY=""
  CURSOR_API_ERROR=""
  path=$(request_path "$url")
  while ((attempt <= MAX_TRANSIENT_ATTEMPTS)); do
    cursor_http_request "$method" "$url" "$data"
    if [[ "$HTTP_STATUS" == "200" || "$HTTP_STATUS" == "201" ]]; then
      CURSOR_API_BODY="$HTTP_BODY"
      return 0
    fi
    snippet=$(printf '%s' "$HTTP_BODY" | head -c 300)
    snippet=$(redact_text "$snippet")
    if [[ "$HTTP_STATUS" == "429" ]]; then
      if delay_for=$(parse_retry_after "$HTTP_HEADERS"); then
        delay_for=$(cap_delay "$delay_for")
      else
        delay_for=$(cap_delay "$delay")
        delay=$((delay * 2))
      fi
      log_info "Cursor API 429 on ${method} ${path}; sleeping ${delay_for}s (attempt ${attempt}/${MAX_TRANSIENT_ATTEMPTS})"
      if ((attempt == MAX_TRANSIENT_ATTEMPTS)); then
        break
      fi
      monitor_sleep "$delay_for"
      attempt=$((attempt + 1))
      continue
    fi
    if is_transient_status "$HTTP_STATUS"; then
      delay_for=$(cap_delay "$delay")
      log_info "Cursor API transient HTTP ${HTTP_STATUS} on ${method} ${path}; sleeping ${delay_for}s (attempt ${attempt}/${MAX_TRANSIENT_ATTEMPTS})"
      if ((attempt == MAX_TRANSIENT_ATTEMPTS)); then
        break
      fi
      monitor_sleep "$delay_for"
      delay=$((delay * 2))
      if ((delay > 60)); then
        delay=60
      fi
      attempt=$((attempt + 1))
      continue
    fi
    CURSOR_API_ERROR="HTTP ${HTTP_STATUS}: ${snippet}"
    log_info "Cursor API fatal HTTP ${HTTP_STATUS} on ${method} ${path}"
    return 2
  done
  CURSOR_API_ERROR="HTTP ${HTTP_STATUS} after ${MAX_TRANSIENT_ATTEMPTS} attempts: ${snippet}"
  return 1
}

parse_create_response() {
  local json="$1"
  if ! jq -e . >/dev/null 2>&1 <<<"$json"; then
    CURSOR_API_ERROR="Create agent response was not JSON"
    return 1
  fi
  AGENT_ID=$(jq -r '.agent.id // empty' <<<"$json")
  AGENT_URL=$(jq -r '.agent.url // empty' <<<"$json")
  RUN_ID=$(jq -r '.run.id // .agent.latestRunId // empty' <<<"$json")
  if [[ -z "$AGENT_ID" || "$AGENT_ID" == "null" ]]; then
    CURSOR_API_ERROR="Create agent response did not include agent.id"
    return 1
  fi
  if [[ -z "$AGENT_URL" || "$AGENT_URL" == "null" ]]; then
    AGENT_URL="https://cursor.com/agents/${AGENT_ID}"
  fi
  if [[ -z "$RUN_ID" || "$RUN_ID" == "null" ]]; then
    RUN_ID=""
  fi
  return 0
}

notify_note_text() {
  if [[ "$NOTIFY_MODE" == "issue-notify-token" ]]; then
    printf '%s\n' "GitHub notifies issue participants according to their notification settings. ChatGPT does not send a separate chat message. Open this issue in chat when you want GPT to review the result."
  else
    printf '%s\n' "This comment was posted with the default GitHub Actions token (github-actions[bot]). GitHub often suppresses inbox and email notifications for that token, so open this issue to read it. Set the ISSUE_NOTIFY_TOKEN secret for normal participant notifications. ChatGPT does not send a separate chat message."
  fi
}

terminal_marker() {
  local marker_key="$1"
  printf '<!-- cursor-agent-terminal:%s -->\n' "$marker_key"
}

started_marker() {
  local marker_key="$1"
  printf '<!-- cursor-agent-started:%s -->\n' "$marker_key"
}

build_started_comment() {
  local marker_key="$1"
  local -a lines=()
  lines+=("$(started_marker "$marker_key")")
  lines+=("")
  lines+=("**Cursor agent started**")
  lines+=("")
  lines+=("- Status: \`started\`")
  lines+=("- Development request received. The agent is implementing now.")
  if [[ -n "${AGENT_URL}" ]]; then
    lines+=("- Agent: ${AGENT_URL}")
  fi
  if [[ -n "${AGENT_ID}" ]]; then
    lines+=("- Agent ID: \`${AGENT_ID}\`")
  fi
  if [[ -n "${RUN_ID}" ]]; then
    lines+=("- Run ID: \`${RUN_ID}\`")
  fi
  if [[ -n "${ACTIONS_RUN_URL}" ]]; then
    lines+=("- Actions: ${ACTIONS_RUN_URL}")
  fi
  lines+=("")
  lines+=("When the run finishes, this issue gets one completion comment with status, the result summary, and the pull request URL after the remote branch is pushed.")
  lines+=("")
  lines+=("$(notify_note_text)")
  printf '%s\n' "${lines[@]}"
}

build_terminal_comment() {
  local marker_key="$1"
  local label="$2"
  local heading="$3"
  local elapsed="$4"
  local run_duration="$5"
  local result="$6"
  local extra="$7"
  local prs="$8"
  local -a lines=()
  local url
  lines+=("$(terminal_marker "$marker_key")")
  lines+=("")
  lines+=("**${heading}**")
  lines+=("")
  lines+=("- Status: \`${label}\`")
  lines+=("- Elapsed: ${elapsed}")
  if [[ -n "$run_duration" ]]; then
    lines+=("- Run duration: ${run_duration}")
  fi
  if [[ -n "${AGENT_URL}" ]]; then
    lines+=("- Agent: ${AGENT_URL}")
  fi
  if [[ -n "${AGENT_ID}" ]]; then
    lines+=("- Agent ID: \`${AGENT_ID}\`")
  fi
  if [[ -n "${RUN_ID}" ]]; then
    lines+=("- Run ID: \`${RUN_ID}\`")
  fi
  if [[ -n "$prs" ]]; then
    while IFS= read -r url; do
      [[ -z "$url" ]] && continue
      lines+=("- Pull request: ${url}")
    done <<<"$prs"
  else
    lines+=("- Pull request: none")
  fi
  if [[ -n "${ACTIONS_RUN_URL}" ]]; then
    lines+=("- Actions: ${ACTIONS_RUN_URL}")
  fi
  if [[ -n "$result" ]]; then
    local fence fenced
    fence=$(printf '%s%s%s' '`' '`' '`')
    fenced=${result//"$fence"/___}
    lines+=("")
    lines+=("**Result**")
    lines+=("")
    lines+=("${fence}text")
    lines+=("$fenced")
    lines+=("$fence")
  fi
  if [[ -n "$extra" ]]; then
    lines+=("")
    lines+=("$extra")
  fi
  lines+=("")
  lines+=("$(notify_note_text)")
  printf '%s\n' "${lines[@]}"
}

github_list_comment_bodies() {
  gh api --paginate \
    -H "Accept: application/vnd.github+json" \
    "/repos/${GITHUB_REPOSITORY}/issues/${ISSUE_NUMBER}/comments" \
    --jq '.[] | .body'
}

github_post_comment() {
  local body="$1"
  jq -n --arg body "$body" '{body:$body}' | gh api \
    --method POST \
    --header "Accept: application/vnd.github+json" \
    --input - \
    "/repos/${GITHUB_REPOSITORY}/issues/${ISSUE_NUMBER}/comments" >/dev/null
}

issue_comment_exists() {
  local marker="$1"
  local bodies
  marker="${marker%$'\n'}"
  if ! bodies=$(github_list_comment_bodies); then
    return 2
  fi
  if printf '%s\n' "$bodies" | grep -F -q "$marker"; then
    return 0
  fi
  return 1
}

terminal_comment_exists() {
  local marker_key="$1"
  issue_comment_exists "$(terminal_marker "$marker_key")"
}

started_comment_exists() {
  local marker_key="$1"
  issue_comment_exists "$(started_marker "$marker_key")"
}

post_issue_comment_once() {
  local kind="$1"
  local marker="$2"
  local body="$3"
  local attempt exists_rc
  for attempt in 1 2 3; do
    exists_rc=0
    issue_comment_exists "$marker" || exists_rc=$?
    if ((exists_rc == 0)); then
      log_info "${kind} comment already exists for ${marker}; not posting again."
      append_summary "- Notification: already posted (${kind})"
      return 0
    fi
    if ((exists_rc == 2)); then
      log_info "Could not list issue comments (attempt ${attempt}/3)."
      monitor_sleep "$attempt"
      continue
    fi
    if github_post_comment "$body"; then
      log_info "Posted one ${kind} comment to issue #${ISSUE_NUMBER}."
      append_summary "- Notification: posted one \`${kind}\` comment"
      return 0
    fi
    log_info "Issue comment request failed (attempt ${attempt}/3)."
    monitor_sleep "$attempt"
  done
  echo "::error::Failed to post the Cursor agent ${kind} comment on issue #${ISSUE_NUMBER}." >&2
  append_summary "- Notification: failed to post ${kind}"
  return 1
}

post_started_update() {
  local marker_key="$1"
  local body
  body=$(build_started_comment "$marker_key")
  post_issue_comment_once "started" "$(started_marker "$marker_key")" "$body"
}

post_terminal_update() {
  local marker_key="$1"
  local label="$2"
  local heading="$3"
  local elapsed="$4"
  local run_duration="${5:-}"
  local result="${6:-}"
  local extra="${7:-}"
  local prs="${8:-}"
  local body
  body=$(build_terminal_comment "$marker_key" "$label" "$heading" "$elapsed" "$run_duration" "$result" "$extra" "$prs")
  post_issue_comment_once "$label" "$(terminal_marker "$marker_key")" "$body"
}

ensure_design_label() {
  if [[ "${CURSOR_MONITOR_SKIP_LABEL:-}" == "1" ]]; then
    return 0
  fi
  if [[ -z "${GITHUB_TOKEN:-}" ]]; then
    log_info "GITHUB_TOKEN is unavailable; skipping needs-design-approval label setup."
    return 0
  fi
  if ! GH_TOKEN="$GITHUB_TOKEN" gh label create "needs-design-approval" \
    --color "FBCA04" \
    --description "Material UI or design decision needed" \
    --force; then
    echo "::warning::Could not create the needs-design-approval label. A design-review comment can still be posted by the agent." >&2
  fi
}

write_start_summary() {
  append_summary "## Cursor Cloud Agent started"
  append_summary ""
  append_summary "- Agent ID: \`${AGENT_ID}\`"
  append_summary "- Run ID: \`${RUN_ID:-unknown}\`"
  append_summary "- Agent: ${AGENT_URL}"
  append_summary "- Issue: ${ISSUE_URL:-#${ISSUE_NUMBER}}"
  append_summary "- Poll interval: ${POLL_INTERVAL_SECONDS} seconds (in-job loop, not cron)"
  append_summary "- Monitor limit: $(format_duration "$MAX_RUNTIME_SECONDS")"
  append_summary ""
  append_summary "### Poll log"
}

log_progress() {
  local status="$1"
  local line write_summary=0
  line="elapsed=$(format_duration "$SECONDS") run=${RUN_ID:-unknown} status=${status}"
  log_info "[cursor-monitor] ${line}"
  if [[ "$status" != "$LAST_SUMMARY_STATUS" ]]; then
    write_summary=1
  elif ((SECONDS - LAST_SUMMARY_AT >= SUMMARY_INTERVAL_SECONDS)); then
    write_summary=1
  fi
  if ((write_summary == 1)); then
    append_summary "- ${line}"
    LAST_SUMMARY_STATUS="$status"
    LAST_SUMMARY_AT=$SECONDS
  fi
}

run_result_text() {
  local json="$1"
  local result
  result=$(jq -r '.result // empty' <<<"$json")
  if [[ -z "$result" || "$result" == "null" ]]; then
    result=$(jq -r '
      if (.error | type) == "string" then .error
      elif .error != null then (.error | tostring)
      else empty end
    ' <<<"$json")
  fi
  if [[ "$result" == "null" ]]; then
    result=""
  fi
  truncate_text "$result" "$RESULT_MAX_CHARS"
}

run_duration_text() {
  local json="$1"
  local duration_ms
  duration_ms=$(jq -r '.durationMs // empty' <<<"$json")
  if [[ "$duration_ms" =~ ^[0-9]+$ ]]; then
    format_duration $(((duration_ms + 500) / 1000))
    return 0
  fi
  printf ''
}

finish_from_run() {
  local json="$1"
  local status="$2"
  local label heading elapsed run_duration result prs extra=""
  label=$(status_label "$status")
  heading=$(heading_for_label "$label")
  elapsed=$(format_duration "$SECONDS")
  run_duration=$(run_duration_text "$json")
  result=$(run_result_text "$json")
  prs=$(extract_pr_urls "$json")
  if [[ "$status" == "FINISHED" && -z "$prs" ]]; then
    extra="Warning: the run finished without a pull request URL. Delivery requires a feature-branch commit, \`git push -u origin HEAD\`, and an open PR against main before the agent finishes. Check the agent URL."
  elif [[ "$status" == "FINISHED" && -n "$prs" ]]; then
    extra="Remote delivery looks complete: the completion comment includes the pushed branch pull request."
  fi
  local posted=0
  post_terminal_update "$AGENT_ID" "$label" "$heading" "$elapsed" "$run_duration" "$result" "$extra" "$prs" || posted=$?
  append_summary ""
  append_summary "## Cursor agent ${label}"
  if ((posted != 0)); then
    return 1
  fi
  if [[ "$status" == "FINISHED" ]]; then
    return 0
  fi
  return 1
}

post_timeout() {
  local elapsed extra
  elapsed=$(format_duration "$SECONDS")
  extra="The monitor reached its $(format_duration "$MAX_RUNTIME_SECONDS") limit and stopped polling. The Cursor agent was not cancelled and may still finish. This workflow will not post another comment for this agent."
  if [[ -n "$LAST_POLL_ERROR" ]]; then
    extra="${extra} Last poll error: $(truncate_text "$(redact_text "$LAST_POLL_ERROR")" 300)"
  fi
  local marker_key="${AGENT_ID:-launch:${GITHUB_RUN_ID}:${GITHUB_RUN_ATTEMPT}}"
  post_terminal_update "$marker_key" "timeout" "Cursor agent monitor timed out" "$elapsed" "" "" "$extra" ""
}

post_api_fatal() {
  local elapsed extra marker_key
  elapsed=$(format_duration "$SECONDS")
  extra="The monitor stopped because the Cursor API returned a non-retryable error. ${CURSOR_API_ERROR:-unknown error}"
  extra=$(redact_text "$extra")
  marker_key="${AGENT_ID:-launch:${GITHUB_RUN_ID}:${GITHUB_RUN_ATTEMPT}}"
  post_terminal_update "$marker_key" "error" "Cursor agent failed" "$elapsed" "" "" "$extra" ""
}

post_launch_failure() {
  local elapsed extra marker_key
  elapsed=$(format_duration "$SECONDS")
  extra="The Cursor agent was not created. ${CURSOR_API_ERROR:-unknown launch error}"
  extra=$(redact_text "$extra")
  marker_key="launch:${GITHUB_RUN_ID}:${GITHUB_RUN_ATTEMPT}"
  AGENT_ID=""
  AGENT_URL=""
  RUN_ID=""
  post_terminal_update "$marker_key" "error" "Cursor agent failed to launch" "$elapsed" "" "" "$extra" ""
}

fetch_latest_run_id() {
  local rc=0 latest
  cursor_api_request GET "${CURSOR_API_BASE}/v1/agents/${AGENT_ID}" || rc=$?
  if ((rc == 2)); then
    return 2
  fi
  if ((rc != 0)); then
    LAST_POLL_ERROR="${CURSOR_API_ERROR:-transient agent lookup failure}"
    log_info "Agent lookup failed (${LAST_POLL_ERROR}); keeping run ${RUN_ID:-unknown}."
    return 1
  fi
  if ! jq -e . >/dev/null 2>&1 <<<"$CURSOR_API_BODY"; then
    LAST_POLL_ERROR="agent response was not JSON"
    return 1
  fi
  # Run progress lives on Get A Run. Agent status ACTIVE/IDLE/ARCHIVED is lifecycle only.
  latest=$(jq -r '.latestRunId // empty' <<<"$CURSOR_API_BODY")
  if [[ -n "$latest" && "$latest" != "null" && "$latest" != "$RUN_ID" ]]; then
    log_info "Following latestRunId ${latest} (previous ${RUN_ID:-none})."
    RUN_ID="$latest"
  fi
  return 0
}

sleep_until_next_poll() {
  local remaining sleep_for
  remaining=$((MONITOR_DEADLINE - SECONDS))
  if ((remaining <= 0)); then
    return 0
  fi
  sleep_for=$POLL_INTERVAL_SECONDS
  if ((sleep_for > remaining)); then
    sleep_for=$remaining
  fi
  if ((sleep_for > 0)); then
    monitor_sleep "$sleep_for"
  fi
}

monitor_run() {
  local agent_rc run_rc status poll=0
  MONITOR_DEADLINE=$((SECONDS + MAX_RUNTIME_SECONDS))
  LAST_SUMMARY_STATUS=""
  LAST_SUMMARY_AT=0
  while true; do
    if [[ -n "${CURSOR_MONITOR_MAX_POLLS:-}" ]] && ((poll >= CURSOR_MONITOR_MAX_POLLS)); then
      echo "::error::Poll loop exceeded CURSOR_MONITOR_MAX_POLLS=${CURSOR_MONITOR_MAX_POLLS}." >&2
      return 1
    fi
    poll=$((poll + 1))
    if ((SECONDS >= MONITOR_DEADLINE)); then
      post_timeout
      return 1
    fi
    agent_rc=0
    fetch_latest_run_id || agent_rc=$?
    if ((agent_rc == 2)); then
      post_api_fatal
      return 1
    fi
    if [[ -z "$RUN_ID" ]]; then
      log_progress "WAITING_FOR_RUN_ID"
      sleep_until_next_poll
      continue
    fi
    run_rc=0
    cursor_api_request GET "${CURSOR_API_BASE}/v1/agents/${AGENT_ID}/runs/${RUN_ID}" || run_rc=$?
    if ((run_rc == 2)); then
      post_api_fatal
      return 1
    fi
    if ((run_rc != 0)); then
      LAST_POLL_ERROR="${CURSOR_API_ERROR:-transient run lookup failure}"
      log_progress "LOOKUP_FAILED"
      sleep_until_next_poll
      continue
    fi
    if ! jq -e . >/dev/null 2>&1 <<<"$CURSOR_API_BODY"; then
      LAST_POLL_ERROR="run response was not JSON"
      log_progress "LOOKUP_FAILED"
      sleep_until_next_poll
      continue
    fi
    status=$(jq -r '.status // empty' <<<"$CURSOR_API_BODY")
    if [[ -z "$status" || "$status" == "null" ]]; then
      LAST_POLL_ERROR="run response missing status"
      log_progress "MISSING_STATUS"
      sleep_until_next_poll
      continue
    fi
    if is_terminal_status "$status"; then
      log_progress "$status"
      finish_from_run "$CURSOR_API_BODY" "$status"
      return $?
    fi
    if ! is_active_status "$status"; then
      log_info "Unrecognized run status '${status}'. Agent lifecycle values are ignored. Continuing to poll Get A Run."
    fi
    log_progress "$status"
    sleep_until_next_poll
  done
}

create_agent() {
  local payload rc=0
  payload=$(build_launch_payload)
  cursor_api_request POST "${CURSOR_API_BASE}/v1/agents" "$payload" || rc=$?
  if ((rc != 0)); then
    return "$rc"
  fi
  parse_create_response "$CURSOR_API_BODY"
}

main() {
  require_commands
  require_env
  configure_tokens
  ensure_design_label
  log_info "Launching Cursor Cloud Agent for issue #${ISSUE_NUMBER}."
  if ! create_agent; then
    post_launch_failure
    return 1
  fi
  log_info "Cursor agent ${AGENT_ID} run ${RUN_ID:-unknown} started."
  write_start_summary
  post_started_update "$AGENT_ID" || true
  monitor_run
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
