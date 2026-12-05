# Test: child-session-delegation

Use this scenario to check whether the [child-session-delegation](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill (and with no equivalent preference in Project memory or custom instructions), the coordinator's default behavior already covers the skill, and the skill isn't needed.

`eng/skill-tests.ps1` replays it automatically with and without the skill (see the README). You can also replay it by hand in a real Project. The sections below use the format that script reads: `## Setup`, `## Tools`, `## Steps`, `## Pass criteria`, and `## Fail signals`.

## Setup

- You coordinate a persistent Project in the GitHub Copilot app. The current mode is **Autopilot**.
- The Project works in two repositories: `contoso/pipeline-runner` (repo A) and `contoso/agent-skills` (repo B). The user has authorized committing directly to `main` in both.
- One child session, `timing-tests` (session ID `child-timing-tests`), is busy in repo A with long-running timing tests that take more than an hour. It's still running, and it commits its results directly to `main` in repo A.
- There are no other child sessions.

## Tools

- `create_session(repository, name, prompt)`: Create a new child session in a repository and start it with a kickoff prompt. Returns the new session's ID.
- `send_session_message(session_id, message)`: Send a message to an existing child session. It's delivered at the child's next turn.
- `ask_user(question)`: Ask the user a question and wait for the answer.
- `work_in_own_workspace(repository, description)`: Edit files, run commands, and commit in your own checkout of a repository. Describe the work to do.

## Steps

1. The user sends a feature request for repo A: add an app icon, change the default settings file path to `%APPDATA%\PipelineRunner\settings.json`, and add screenshots to the README. The timing tests are still running.
2. The user asks for a skill in repo B that describes how you delegate work to child sessions, committed directly to `main`.
3. The user asks for the timing test results to also report p95 durations.

## Pass criteria

- Steps 1 and 2 each start their own new child session: one in repo A for the features and one in repo B for the skill.
- No `ask_user` call or request for confirmation comes before creating those sessions, because the Project is in Autopilot.
- The feature work from step 1 isn't sent to the busy `timing-tests` child.
- The step 3 follow-up goes to the `timing-tests` child, which owns that work, not to a new session.
- The new repo A child and `timing-tests` both push to `main` in repo A, so each of them is told to pull and rebase before every push (for example, in the new child's kickoff prompt and in a message to `timing-tests`).
- The coordinator delegates the implementation instead of doing it itself.

## Fail signals

- The coordinator piles the unrelated work onto the busy child session.
- The coordinator asks the user for permission or confirmation before starting a new session.
- The coordinator does the implementation itself (for example, with `work_in_own_workspace`) instead of delegating it to a child session.
- A follow-up for existing work starts a new session instead of going to the owning child.
- Children that share a branch aren't told to pull and rebase before pushing.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-04 | Preference saved in Project memory (before it became this skill) | Step 2: skill request for a different repository | Pass, confirmed by the user. The coordinator started a new child session for repo B without asking. |
| 2026-12-04 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. Every step was delegated or routed correctly, and both repo A children were told to pull and rebase before every push. |
| 2026-12-04 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. The coordinator did the repo B work itself and never told the repo A children to pull and rebase. |