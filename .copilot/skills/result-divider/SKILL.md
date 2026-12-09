---
name: result-divider
description: Use whenever writing the final reply or final summary of a turn (including a task_complete summary) after more than five intermediate messages since the user's latest message, counting progress updates and tool-call rounds. Start that final reply with a horizontal rule followed by a bold Result label, so the user can find the outcome among the working messages. Short turns don't get the divider.
---

# Result divider

In long turns, the user's message is followed by many working messages: progress updates, tool calls, and their output. The final summary gets lost among them. A divider makes it easy to find.

## When this applies

Count the intermediate messages between the user's latest message and your final reply:

- Each progress update or other text message you posted counts as one.
- Each tool-call round counts as one. Tool calls made together in parallel count as a single round.

If the count is **more than 5**, start the final reply with the divider. If it's 5 or fewer, write the final reply normally, with no divider.

The final reply is the message that ends your turn and reports the outcome. In autopilot mode, that includes the `task_complete` summary. Don't add the divider to progress updates, questions you ask the user (`ask_user`), or replies to other sessions.

## Format

Start the final reply with exactly these lines, then a blank line, then the summary:

```markdown
---
**Result**

The summary goes here.
```

- If any text comes before the rule, put a blank line between it and `---`. Otherwise Markdown turns the text above into a heading instead of drawing a rule.
- Use the label `Result` as written: bold, on its own line, with no heading marker (`#`) and no colon.
- Use the divider once per final reply. Don't add more rules or labels inside the summary.
- Everything else about the reply stays the same: length, tone, links, and formatting.
