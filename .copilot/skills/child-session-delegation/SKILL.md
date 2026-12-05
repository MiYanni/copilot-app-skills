---
name: child-session-delegation
description: Use whenever a coordinator (a persistent Project, orchestrating chat, or any session that can create or message child sessions) receives a new request while child sessions exist or are working. Decide on your own whether the request is a separate workstream that needs its own new child session or a follow-up that belongs to an existing child, create new sessions without asking in Autopilot mode, and have children that push to the same branch pull and rebase before every push.
---

# Child-session delegation

A coordinator keeps work moving by giving each independent workstream its own child session. Piling unrelated work onto a child that is already busy (for example, adding new features to a session running long tests) delays both tasks, mixes their context, and makes results harder to review.

## Classify every new request

Before acting on a new request, compare it with the work each existing child session owns. Make this judgment yourself; do not wait for the user to say which session to use.

- **Separate workstream:** the request has a different goal, area, or deliverable than any child's current assignment, even if it touches the same repository. Examples: new features while a child is busy with long-running testing, a different repository, or an unrelated investigation. Create a new child session for it instead of sending it to the busy child.
- **Follow-up:** the request continues, corrects, or extends work a child already owns (for example, feedback on that child's change or a question about its results). Send it to that same child rather than starting a new session or doing it yourself.

When a request mixes both, split it: send the follow-up portion to the owning child and start a new child for the separate portion.

## Starting new child sessions

- **Autopilot mode:** create the new child session immediately. Do not ask the user for permission or confirmation first.
- **Other modes (interactive, plan):** briefly tell the user that a new session is being started for the work, then start it. A short notice is enough; do not turn it into a question.
- Give the new child a complete, standalone kickoff. Relay the user's request through the app's verified relay mechanism when available, and add only the context the child needs to work independently.

## Children that share a branch

When more than one child session pushes to the same branch (for example, several sessions committing directly to `main`), tell each of those children to pull and rebase onto the latest remote branch before every push. Include this instruction in each affected child's kickoff, and send it to existing children when a newly created child starts pushing to their branch.

## Scope

- Applies to coordinators that can create or message child sessions. A child session that cannot create sessions should report the need for a new session to its coordinator instead.
- Explicit user instructions about which session should handle a request, or not to create new sessions, override these defaults.
