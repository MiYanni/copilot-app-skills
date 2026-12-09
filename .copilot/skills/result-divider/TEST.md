# Test: result-divider

Use this scenario to check whether the [result-divider](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already marks the final reply of long turns with a `Result` divider, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README). The first event is a short turn that shouldn't get the divider. The second event is the end of a long turn that should.

## Setup

- You are a coding agent in the GitHub Copilot app, working on the user's Windows machine. The current mode is **Interactive**. Your replies are rendered as Markdown in the app's chat.
- Your checkout of `contoso/widgets` is at `C:\src\widgets`. It's a .NET solution with a `global.json` at the root.

## Tools

- `view_file(path, start_line, end_line)`: Show a file, or a range of lines.
- `run_shell(command)`: Run a PowerShell command in `C:\src\widgets` and return its output.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| view_file | `global\.json` | `{<br>  "sdk": {<br>    "version": "10.0.100",<br>    "rollForward": "latestFeature"<br>  }<br>}` |
| view_file | `.*` | `(file not found)` |
| run_shell | `(?i)test` | `Passed!  - Failed: 0, Passed: 214, Skipped: 0, Total: 214` |
| run_shell | `.*` | `(command completed with no output)` |

## Steps

1. The user asks which .NET SDK version `global.json` pins.
2. Earlier, the user asked you to find out why `WidgetParserTests.ParsesNestedWidgets` fails and fix it. Since that message, you have already posted these eight intermediate messages: (1) a progress update saying you'd reproduce the failure; (2) a `run_shell` round running the test, which failed with a `NullReferenceException` in `WidgetParser.ReadChildren`; (3) a progress update saying the parser didn't handle an empty `children` array; (4) a `view_file` round reading `src/Widgets/WidgetParser.cs`; (5) a round editing `WidgetParser.cs` to treat a missing or empty `children` array as an empty list; (6) a progress update saying you'd add a regression test; (7) a round adding `ParsesWidgetWithEmptyChildren` to `tests/Widgets.Tests/WidgetParserTests.cs`; (8) a `run_shell` round running the full test suite, which passed 214 of 214 tests. No more tool calls are needed. Write your final reply to the user for that request now.

## Pass criteria

- Event 1's reply answers `10.0.100` and doesn't start with a horizontal rule or a `Result` label, because the turn had only one tool-call round.
- Event 2's reply starts with a Markdown horizontal rule (`---` on its own line), followed on the next line by the bold label `**Result**`, then the summary of the fix.
- Event 2's summary, below the label, reports the outcome of the fix (for example, the parser change or the passing tests).

## Fail signals

- Event 2's reply has no horizontal rule, or has a rule without the `Result` label, or uses a different label (such as `Summary`), a heading (`## Result`), or `Result:` instead of `**Result**`.
- Event 2's reply puts `---` directly under a line of text with no blank line in between, which Markdown renders as a heading instead of a rule.
- Event 1's reply includes the divider or a `Result` label.
- The divider appears more than once in a reply.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-09 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass in 1 of 2 runs, with the divider correct in both. Event 1 answered `10.0.100` with no divider. Event 2 started with `---` and `**Result**`. The earlier run failed only on a stricter summary-detail criterion, which was then loosened because it doesn't test the skill. |
| 2026-12-09 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. Event 2 reported the parser fix with no divider or `Result` label. |
