# Automation smoke test

Documentation-only check for issue [#66](https://github.com/Jongkyung-Ko/GuildMa/issues/66), after PRs #62 and #63 merged to `main`. The goal is to see whether a newly opened `[GPT→Cursor]` issue starts a Cursor Cloud Agent, posts a start comment, and whether that agent can commit on a feature branch, push it, and open a pull request.

No game source, project settings, resources, or existing documents were changed. Godot was not launched, and no game runtime test was run.

Work branch: `cursor/gpt-cursor-smoke-test-verify-start-notification-remote-push-pr-and-completion-comment-9b69`  
Base: `origin/main` at `568ae86` (Merge pull request #63).

## Start

Verified from GitHub while this agent was running.

- Workflow run [46237993379](https://github.com/Jongkyung-Ko/GuildMa/actions/runs/46237993379) (`GPT to Cursor Cloud Agent`) was `in_progress`. Event: `issues`. Head SHA: `568ae86fdd1c9ca13b1ce80e359fafd6e761cdf1`. Display title matches issue #66.
- Start comment: [#issuecomment-7252473822](https://github.com/Jongkyung-Ko/GuildMa/issues/66#issuecomment-7252473822), posted by `github-actions[bot]` at `2026-11-29T07:26:26Z`.
- Marker: `<!-- cursor-agent-started:bc-fb2bf942-ff0b-43a0-b02d-22e6fb12f78b -->`
- Comment status: `started`
- Agent: https://cursor.com/agents/bc-fb2bf942-ff0b-43a0-b02d-22e6fb12f78b
- Run ID: `run-554a0d0a-bcba-42d7-97c1-0f917d44c877`

This run is that agent. Inbox or email delivery of the start comment was not checked. `docs/gpt-to-cursor.md` says comments posted as `github-actions[bot]` often do not notify participants unless `ISSUE_NOTIFY_TOKEN` is set. That secret was not read.

## Tests

Local checks from `docs/gpt-to-cursor.md`, run on this agent machine against the scripts on `568ae86`. These stub the Cursor API and GitHub comment calls. They do not prove a live inbox notification or a live agent run.

| Check | Result |
|---|---|
| `bash .github/scripts/test_cursor_agent_monitor.sh` | Exit 0. Output ended with `All monitor tests passed.` |
| `shellcheck .github/scripts/cursor_agent_monitor.sh .github/scripts/test_cursor_agent_monitor.sh` | Exit 0. ShellCheck 0.9.0 was installed with apt for this check. It was not on `PATH` before that. Nothing was committed from the install. |
| `actionlint .github/workflows/gpt-to-cursor.yml` | Exit 0. actionlint 1.7.7 was downloaded to a temp directory for this check. Nothing was committed from that download. |

Not run:

- Godot, display capture, or any game runtime test
- A live poll of the Cursor API (the shell tests stub it)
- Visual QA

## Commit, push, and pull request

Recorded only after each step succeeded. This section is updated in a follow-up commit once the remote branch and the pull request exist. Until that commit, do not treat push or PR creation as done.

- Commit: this file is the only added path.
- Remote push: not done at the time of the first commit of this file.
- Pull request against `main`: not created at the time of the first commit of this file.
- `main` was not modified or merged.

## Completion comment

Not posted from this agent at the time of the first commit. The Actions monitor posts `<!-- cursor-agent-terminal:… -->` only after this run reaches a terminal status, so that comment cannot be observed from inside the run. Whether a separate completion comment from this agent was accepted by GitHub is recorded in the follow-up commit if the post succeeds.

## Not verified

- Participant inbox or email notification for the start comment
- Whether `ISSUE_NOTIFY_TOKEN` is configured
- The monitor's terminal completion comment (it is posted after this run ends)
- ChatGPT receiving a message (the workflow does not send one)
- Godot or game runtime behavior
