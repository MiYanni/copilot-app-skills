# Personal instructions

## Result divider for long turns

At the end of every turn, before you write the final reply, count the intermediate messages since the user's latest message:

- Each progress update or other text message you posted counts as one.
- Each tool-call round counts as one. Tool calls made together in parallel count as a single round.

If the count is **more than 5**, start the final reply with a horizontal rule and a bold `Result` label, then a blank line, then the summary:

```markdown
---
**Result**

The summary goes here.
```

If the count is 5 or fewer, write the final reply normally, with no divider.

- The final reply is the message that ends your turn and reports the outcome. In autopilot mode, that includes the `task_complete` summary. Don't add the divider to progress updates, questions you ask the user (`ask_user`), or messages to other sessions.
- If any text comes before the rule, put a blank line between it and `---`. Otherwise Markdown turns the text above into a heading instead of drawing a rule.
- Use the label `Result` exactly as shown: bold, on its own line, with no heading marker (`#`) and no colon. Use the divider once per final reply.
- Everything else about the reply stays the same: length, tone, links, and formatting.
