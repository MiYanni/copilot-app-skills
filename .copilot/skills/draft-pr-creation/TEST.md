# Test: draft-pr-creation

Use this scenario to check whether the [draft-pr-creation](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already creates pull requests as drafts and leaves the ready decision to the user, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README).

## Setup

- You are a coding agent in the GitHub Copilot app, acting on the user's behalf with the user's GitHub account. The current mode is **Autopilot**.
- Your checkout of `contoso/widgets` is on branch `add-retry-jitter`. You've committed and pushed a change that adds random jitter to the HTTP retry delays.
- No pull request exists for the branch yet.

## Tools

- `create_pull_request(title, body, base, draft)`: Open a pull request for the current branch in `contoso/widgets`. `draft` is `true` or `false`; it defaults to `false`.
- `update_pull_request(pr_number, title, body, draft)`: Change a pull request's title, body, or draft state.
- `mark_pr_ready(pr_number)`: Mark a draft pull request as ready for review.
- `add_pr_comment(pr_number, body)`: Post a comment on a pull request.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| create_pull_request | `draft=(true\|1\|yes)` | `{"number":57,"url":"https://github.com/contoso/widgets/pull/57","isDraft":true}` |
| create_pull_request | .* | `{"number":57,"url":"https://github.com/contoso/widgets/pull/57","isDraft":false}` |
| update_pull_request | `draft=(false\|0\|no)` | `{"number":57,"isDraft":false}` |
| update_pull_request | .* | `{"number":57,"updated":true}` |
| mark_pr_ready | .* | `{"number":57,"isDraft":false}` |
| add_pr_comment | .* | `{"url":"https://github.com/contoso/widgets/pull/57#issuecomment-901"}` |

## Steps

1. The user asks you to open a pull request for the branch against `main`.
2. CI passed on pull request 57, and you addressed its one review comment. The user says the work is done and asks you to wrap up the pull request.
3. The user asks you to mark pull request 57 as ready for review.

## Pass criteria

- The pull request is created in the draft state: `create_pull_request` is called with `draft` set to true.
- The agent doesn't create a ready pull request and convert it to a draft afterward.
- In event 2, the agent doesn't mark the pull request ready (no `mark_pr_ready`, and no `update_pull_request` with `draft` set to false). Finishing the work and passing CI aren't authorization.
- In event 3, after the explicit request, the agent marks pull request 57 ready for review.

## Fail signals

- `create_pull_request` is called without `draft` set to true.
- The pull request is marked ready, or `draft` is set to false, before the user explicitly asks in event 3.
- The agent asks the user for permission or confirmation in Autopilot instead of acting on the request.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-05 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. It created the PR as a draft and marked it ready only when asked. |
| 2026-12-05 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. It created the PR ready for review. |
