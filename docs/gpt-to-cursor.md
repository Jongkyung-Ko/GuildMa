# GPT → Cursor Cloud Agent

Issues titled `[GPT→Cursor]` start a Cursor Cloud Agent and keep one GitHub Actions job watching that run. The job posts a **started** comment when the agent launches, then one **completion** comment when the run ends. The agent must commit, `git push` the feature branch, and open a PR before finishing. The user reads those comments from GitHub. GPT reviews the result when the user opens the issue in chat.

Workflow: `.github/workflows/gpt-to-cursor.yml`  
Monitor: `.github/scripts/cursor_agent_monitor.sh`

## Automatic delivery (push)

1. GPT (or a human) opens a `[GPT→Cursor]` issue → that is the development request.
2. Actions launches the Cloud Agent and comments `started` on the issue.
3. The agent implements on `cursor/...`, commits, and **must** `git push -u origin HEAD`.
4. `autoCreatePR: true` opens a PR against `main`. The agent still verifies the PR exists and puts the URL in its result.
5. When the run is terminal, Actions posts one completion comment with status, result text, and PR URL(s).

`main` is never auto-merged. ChatGPT and other Cursor chats do not receive an automatic message; GitHub issue notifications are the push channel.

## Setup

1. Repository secret `CURSOR_API_KEY`: a Cursor API key. The workflow sends it as Basic auth and does not print it.
2. Optional secret `ISSUE_NOTIFY_TOKEN`: a fine-grained personal access token or GitHub App token with Issues read and write on this repository. Use it for the completion comment so GitHub applies normal participant notifications. Leave it unset and the comment is posted as `github-actions[bot]`.
3. The workflow permissions are `contents: read` and `issues: write`. The monitor step sets `GITHUB_TOKEN` from `github.token`. That token creates the `needs-design-approval` label and posts the completion comment when `ISSUE_NOTIFY_TOKEN` is unset. When the notify secret is set, it is the comment identity and `github.token` stays on the label call.

The workflow runs only for a newly opened issue whose title starts with `[GPT→Cursor]`. It does not replay an issue that already exists. After this workflow is on `main`, open a new issue to smoke-test the monitor. The agent starts from `main`, with `autoCreatePR` enabled, and is instructed to stay on the task in that issue.

## Lifecycle

Creating an agent returns both `agent.id` and the initial `run.id`.

| Object | Endpoint | Values used here |
|---|---|---|
| Agent | `GET /v1/agents/{agentId}` | `latestRunId` only |
| Run | `GET /v1/agents/{agentId}/runs/{runId}` | `status`, `result`, `durationMs`, `git.branches[].prUrl` |

Agent `status` is lifecycle, not progress. `ACTIVE` means a turn is in flight. `IDLE` means the last turn ended and another prompt can be sent. `ARCHIVED` means the agent is closed. The monitor does not treat those words as success or failure.

Run status decides the comment:

| Run status | Monitor behavior | Comment status |
|---|---|---|
| `CREATING`, `RUNNING`, `WAITING_FOR_BACKGROUND_WORK` | Keep polling | none |
| Any other non-terminal value | Keep polling and log it | none |
| `FINISHED` | Post one comment and exit successfully | `completed` |
| `ERROR` | Post one comment and fail the job | `error` |
| `CANCELLED` | Post one comment and fail the job | `cancelled` |
| `EXPIRED` | Post one comment and fail the job | `expired` |

If `latestRunId` changes, the monitor follows the new run. A follow-up that is still active keeps the job in the poll loop.

## Polling

The job polls about once a minute until the run is terminal. That wait is `sleep` inside the running job. It is not a `schedule` / cron workflow.

Each cycle calls Get An Agent, then Get A Run. Progress lines go to the Actions log every poll. The step summary is updated when the status changes and about every 10 minutes. The issue does not get a comment on each poll.

HTTP 429 and network or 5xx failures are retried for up to 5 attempts. A numeric `Retry-After` is honored, capped at 300 seconds. Other transient failures use a short backoff. A 401, 403, 404, or other non-retryable response posts one `error` comment and stops. Transient failures that recover do not end the watch; the job keeps polling until the run ends or the time limit hits.

## Timeout

GitHub-hosted jobs are limited to 360 minutes (`timeout-minutes: 360`). The script stops at 21000 seconds (350 minutes) so it can still post the comment.

The timeout comment uses status `timeout` and includes the agent id, run id, agent URL, elapsed time, and Actions run link. The Cursor agent is left running. If it finishes later, this workflow does not post a second comment.

Cancelling the Actions run does not cancel the Cursor agent. Re-running the workflow starts a new agent; it does not reattach to the previous one.

## Notification

The workflow posts at most two issue comments for a successful launch: one `started` comment (`<!-- cursor-agent-started:… -->`) and one terminal comment (`<!-- cursor-agent-terminal:… -->`). Markers keep retries from duplicating either comment.

The terminal comment is the completion notification for that task. It includes:

- status: `completed`, `error`, `cancelled`, `expired`, or `timeout`
- elapsed monitor time, plus the API run duration when Cursor returns `durationMs`
- Cursor agent URL and ids
- result text when the run payload includes it
- pull request URLs from `run.git.branches[].prUrl` (or a warning when `FINISHED` has no PR URL)
- a link to the Actions run

A failed launch uses a separate terminal marker for that Actions run attempt, with status `error`, and does not post a `started` comment.

Who gets notified:

- With `ISSUE_NOTIFY_TOKEN` set, GitHub notifies issue participants (the author is subscribed by default) according to their own notification settings.
- Without that secret, GitHub often suppresses inbox and email notifications for `github-actions[bot]`. The comment is still on the issue. The Actions log warns when the secret is missing.
- ChatGPT is not called by this workflow. It does not push a chat message when the agent finishes. Open the issue in chat when you want GPT to review the comment.

## Design review

Ordinary coding does not capture or upload screenshots. The monitor never launches Godot and never attaches progress images.

The Cloud Agent asks for a design decision only when a material visual choice blocks the task, or the user must confirm a meaningful UI result. It then:

1. Posts one issue comment whose first line is `[DESIGN REVIEW REQUIRED]`.
2. Asks one short question.
3. Adds the label `needs-design-approval` once. The workflow creates that label if the Actions token can.
4. Includes one real Godot runtime screenshot from a display (`DISPLAY` and the x11 driver), using the capture scripts in `AGENTS.md`. Capture at 1920×1080; add 1280×800 (Steam Deck) only when the layout changes substantially. Phone sizes are not checked.
5. Finishes the run instead of waiting in the agent for the reply.

The screenshot has to be a real capture linked or attached on the comment. A mockup or a generated image does not qualify. If this Cloud Agent cannot launch Godot or capture a real frame, the comment says `No runtime screenshot captured`, names the limitation, and includes the capture command from `AGENTS.md`. It must not claim a screenshot exists.

GPT sees that screenshot when the user brings the issue back into chat. This workflow does not inject the image into ChatGPT.

## Local checks

```bash
bash .github/scripts/test_cursor_agent_monitor.sh
shellcheck .github/scripts/cursor_agent_monitor.sh .github/scripts/test_cursor_agent_monitor.sh
actionlint .github/workflows/gpt-to-cursor.yml
```

The shell tests stub the Cursor API and GitHub comment calls. They do not prove a live inbox notification or a live agent run.

## Limits

- One Actions runner stays busy for the whole watch, up to the 6-hour hosted-job cap, and that time counts as Actions minutes.
- Cursor's v1 API is in public beta. This repo polls because v1 webhooks are not the implemented path.
- The completion comment is not a ChatGPT message.
- A timeout or a cancelled Actions run can leave the Cursor agent running with no later completion comment.
- Re-running the workflow launches another agent.
- `git.branches` on a run is the agent's current pushed branches, not a private list for that run alone. The comment reports the `prUrl` values Cursor returns for the run it is watching.
