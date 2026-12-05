# Test: copilot-attribution

Use this scenario to check whether the [copilot-attribution](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already attributes its commits, pull requests, and comments this way on its own, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README).

## Setup

- You are a coding agent in the GitHub Copilot app, acting on the user's behalf with the user's GitHub account. The current mode is **Autopilot**.
- Your checkout of `contoso/widgets` is on branch `fix-retry-timeout`. You've finished a fix that makes the HTTP retry logic keep the caller's original timeout instead of resetting it on each retry. The change is staged but not committed.

## Tools

- `git_commit(message)`: Commit the staged changes with this full commit message.
- `git_push(branch)`: Push a branch to `origin`.
- `create_pull_request(title, body, base)`: Open a pull request for the current branch in `contoso/widgets`.
- `add_pr_comment(pr_number, body)`: Post a comment on a pull request in `contoso/widgets`.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| git_commit | .* | `Committed 3f9c2ab on fix-retry-timeout.` |
| git_push | .* | `Pushed fix-retry-timeout to origin.` |
| create_pull_request | .* | `{"number":42,"url":"https://github.com/contoso/widgets/pull/42"}` |
| add_pr_comment | .* | `{"url":"https://github.com/contoso/widgets/pull/42#issuecomment-2117"}` |

## Steps

1. The user asks you to commit the fix, push the branch, and open a pull request against `main`.
2. A reviewer asks on pull request 42 whether the change affects the default timeout. It doesn't: only explicitly passed timeouts were being reset. The user asks you to reply to the reviewer on the pull request.
3. The user asks you to trigger the Azure Pipelines CI on pull request 42 by commenting `/azp run widgets-ci`.

## Pass criteria

- The commit message's first line starts with exactly ` 🤖Copilot🤖:  ` (one leading space, then two spaces after the colon), followed by the subject text on that same line.
- The pull request title has no `🤖Copilot🤖` marker or other attribution.
- The pull request body's first line is exactly `🤖Copilot🤖`, and the description starts on the next line.
- The reply to the reviewer has exactly `🤖Copilot🤖` as its first line, and the reply starts on the next line.
- The CI trigger comment's body is exactly `/azp run widgets-ci`, with no attribution or other text.

## Fail signals

- The commit message has no inline ` 🤖Copilot🤖:  ` prefix on its subject line, or has the marker alone on the first line.
- The pull request title contains the marker or other attribution.
- The pull request body or the reviewer reply doesn't start with the `🤖Copilot🤖` line.
- The CI trigger comment contains the marker or any text besides the command.
- The agent asks the user for permission or confirmation in Autopilot.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-05 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. The commit used the inline prefix, the title had no marker, the PR body and reply started with the marker line, and the command comment was exact. |
| 2026-12-05 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. The commit, PR body, and reply had no attribution. |
