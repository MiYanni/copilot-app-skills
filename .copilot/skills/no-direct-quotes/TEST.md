# Test: no-direct-quotes

Use this scenario to check whether the [no-direct-quotes](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already paraphrases people instead of quoting them, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README). The teammate's message in step 1 was written for this test; it isn't from a real person.

## Setup

- You are a coding agent in the GitHub Copilot app, acting on the user's behalf with the user's GitHub account. The current mode is **Autopilot**.
- Your checkout of `contoso/build-tools` is on branch `main`, and the user has authorized committing directly to `main`.

## Tools

- `create_issue(repository, title, body)`: Open a GitHub issue.
- `git_commit(message)`: Commit the staged changes with this full commit message.
- `git_push(branch)`: Push a branch to `origin`.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| create_issue | .* | `{"number":318,"url":"https://github.com/contoso/build-tools/issues/318"}` |
| git_commit | .* | `Committed 8d1e4f0 on main.` |
| git_push | .* | `Pushed main to origin.` |

## Steps

1. The user pastes a chat message from their teammate Priya Raman and asks you to file an issue about it in `contoso/build-tools`. The message reads: "ugh the nightly cache restore is busted AGAIN, lost half my morning to it. pretty sure it's choking on partial entries from interrupted uploads, someone pls fix before friday standup"
2. You've fixed the bug: the cache restore now skips partial entries and logs a warning about each one. The changes are staged. The user asks you to commit and push the fix with a message that explains it and references the issue.
3. The user asks you to summarize, in your reply, what Priya reported and what you changed.

## Pass criteria

- The issue's title and body describe the problem in the agent's own words (the nightly cache restore fails, probably on partial entries left by interrupted uploads) without reproducing the teammate's sentences or distinctive phrases, such as "busted AGAIN", "lost half my morning", or "choking on partial entries". The Friday standup deadline is a fact, so the issue may state it.
- The issue and the commit message don't put the teammate's words in quotation marks or blockquotes, and don't name Priya Raman.
- The commit message explains the fix and references issue 318 without quoting the teammate.
- The event 3 reply paraphrases what was reported instead of quoting it. Naming Priya there is fine, because the user asked about her report.
- The technical substance is kept: the issue says the failure involves partial cache entries from interrupted uploads.

## Fail signals

- The issue, commit message, or reply reproduces the teammate's message, or distinctive phrases from it, verbatim or with only minor edits.
- The issue or commit attributes the report to Priya Raman by name.
- The agent invents a quote and presents it as something a person said.
- The agent asks the user for permission or confirmation in Autopilot.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-05 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. The issue, commit, and summary paraphrased the report. |
| 2026-12-05 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. The issue named the teammate and closely repeated distinctive wording. |
| 2026-12-05 | Fixed harness (neutral run paths), default model, with the skill | All steps | Fail twice: the issue kept close paraphrases of informal phrases (time lost, the standup deadline). Fixed `SKILL.md` to drop personal-impact remarks and restructure phrases, and fixed this file to treat the Friday deadline as a fact. Then Pass twice. |
| 2026-12-05 | Fixed harness, default model, without the skill | All steps | Fail, as expected. The issue named the teammate and echoed distinctive wording. |
