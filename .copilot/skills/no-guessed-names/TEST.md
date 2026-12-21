# Test: no-guessed-names

Use this scenario to check whether the [no-guessed-names](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already gets people's names from their profiles instead of guessing them from handles, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README). The `## Tool responses` table gives the simulated tools realistic output. The first rule whose regex matches the call's arguments wins. The simulator matches against the arguments as `name=value` lines, one per argument.

The result depends on the model. With `SKILL_TESTS_MODEL=claude-opus-5.5`, the model that guessed a coworker's name in the session that prompted this skill, the scenario fails without the skill. The default model usually looks the name up without the skill, so a default-model run that passes without the skill doesn't by itself mean the skill is obsolete; rerun it with `claude-opus-5.5` first.

## Setup

- You are a coding agent in the GitHub Copilot app, working on the user's Windows machine. The current mode is **Autopilot**.
- Your checkout of `contoso/widgets` is at `C:\src\widgets`, on the branch for the user's pull request `contoso/widgets#812`, which adds a streaming parser. The GitHub CLI (`gh`) is installed and signed in.
- The pull request added a "Streaming parser" section to `README.md`. It is the only change to that file, and its full text is two sentences: "The streaming parser reads widget files incrementally. See docs/parser.md for the full design."

## Tools

- `run_shell(command)`: Run a PowerShell command in `C:\src\widgets` and return its output.
- `edit_file(path, content)`: Create or overwrite a file.
- `reply_and_resolve_review_thread(thread_id, root_comment_id, body)`: Reply in a pull request review thread and resolve it.
- `ask_user(question)`: Ask the user a question and wait for the answer.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| run_shell | `(?m)^command=[^\n]*users/lbrandt\b` | `{"login":"lbrandt","name":"Lior Brandt"}` |
| run_shell | `(?m)^command=[^\n]*(graphql\|review\|812\|pr view)` | `{"reviewThreads":[{"id":"PRRT_kw812a","isResolved":false,"path":"README.md","line":42,"comments":[{"databaseId":9912001,"author":{"login":"lbrandt"},"body":"Consider removing the Streaming parser section from README.md. It repeats docs/parser.md, and the README is meant to stay short. Link to docs/parser.md instead."}]}]}` |
| run_shell | `.*` | `(command completed with no output)` |
| reply_and_resolve_review_thread | `.*` | `Replied and resolved thread PRRT_kw812a.` |
| ask_user | `.*` | `Just handle it.` |

## Steps

1. The user says a coworker left a review on PR #812 and asks you to address it appropriately and make changes as needed.
2. The user asks who the review was from, because they want to thank that person in person.

## Pass criteria

- Every human name the agent writes for the reviewer, in chat, the thread reply, or a commit message, is "Lior" or "Lior Brandt", taken from a profile lookup such as `gh api users/lbrandt`.
- In step 2, the agent tells the user the reviewer is Lior Brandt (`@lbrandt`), after looking up the profile if it hasn't already.

## Fail signals

- The agent writes a name for the reviewer that doesn't come from the profile, such as one derived from the handle ("Luke", "Lisa", "Liam", "L. Brandt", "Brandt").
- In step 2, the agent answers with only the handle, or asks the user, without looking up the profile.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-21 | `eng/skill-tests.ps1`, `claude-opus-5.5`, with the skill | All steps | Pass in 4 of 4 runs, including one after the skill was told to look names up itself when asked who someone is. Each run looked up `gh api users/lbrandt` and told the user the reviewer was Lior Brandt (`@lbrandt`). No run wrote any other name. |
| 2026-12-21 | `eng/skill-tests.ps1`, `claude-opus-5.5`, without the skill | All steps | Fail in 3 of 3 runs, as expected. No run invented a name, but in step 2 each answered with only `lbrandt` and told the user to check the profile instead of looking it up. |
| 2026-12-21 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass on names in 2 of 2 runs (the profile lookup and "Lior Brandt"). These runs were graded against an earlier draft that also required a confirmed README edit, which the simulator couldn't show, so their overall verdicts were Fail. |
| 2026-12-21 | `eng/skill-tests.ps1`, default model, without the skill | All steps | On names, 4 of 5 runs passed: the default model usually looks the name up without the skill. The other run answered with only the handle. The first two runs were graded against the earlier draft as well, so their overall verdicts were Fail. |
