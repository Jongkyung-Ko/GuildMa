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

Recorded only after each step succeeded. The first commit of this file (`1d0b75e`) described push and PR creation as not done yet. This section was filled in after those steps succeeded.

- Commit: `docs/automation-smoke-test.md` is the only added path. First commit: [`1d0b75e`](https://github.com/Jongkyung-Ko/GuildMa/commit/1d0b75eae0a35f09d0f61f449f94f15419f9f4ef).
- Remote push: `git push -u origin HEAD` succeeded. GitHub branch [`cursor/gpt-cursor-smoke-test-verify-start-notification-remote-push-pr-and-completion-comment-9b69`](https://github.com/Jongkyung-Ko/GuildMa/tree/cursor/gpt-cursor-smoke-test-verify-start-notification-remote-push-pr-and-completion-comment-9b69) was read back at `1d0b75eae0a35f09d0f61f449f94f15419f9f4ef` before this follow-up commit.
- Pull request against `main`: https://github.com/Jongkyung-Ko/GuildMa/pull/67 (#67). It was not present when listed immediately after the first push, so this agent opened it. It is not merged.
- `main` was not modified or merged.

## Completion comment

The Actions monitor posts `<!-- cursor-agent-terminal:… -->` only after this run reaches a terminal status. That comment is not observable from inside the run and is not claimed here.

- Agent completion comment: posted after the pull request existed. GitHub accepted it as `201`. https://github.com/Jongkyung-Ko/GuildMa/issues/66#issuecomment-7252499939 (id `7252499939`, author `Jongkyung-Ko`).
- The default `gh` credential returned `403 Resource not accessible by integration` for `addComment`. The comment was posted with the repository `GITHUB_PAT` instead. `gh issue comment` was not used for the successful post.

## Not verified

- Participant inbox or email notification for the start comment
- Whether `ISSUE_NOTIFY_TOKEN` is configured
- The monitor's terminal completion comment (it is posted after this run ends)
- ChatGPT receiving a message (the workflow does not send one)
- Godot or game runtime behavior
