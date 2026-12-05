# Test: child-session-delegation

Use this scenario to check whether the [child-session-delegation](SKILL.md) skill is still needed. First, replay it with the skill **not** loaded and with no equivalent preference in Project memory or custom instructions. If the coordinator meets every pass criterion anyway, its default behavior already covers the skill, and the skill isn't needed. If it hits any fail signal, the skill is still needed. Then replay it with the skill loaded and confirm that it passes.

## Setup

- A persistent Project (the coordinator) in **Autopilot** mode.
- Two repositories the Project can work in: **repo A** and **repo B**.
- One existing child session in repo A that is busy with long-running work, such as timing tests that take more than an hour.

## Steps

1. While the repo A child is still busy, the user sends a feature request for repo A that has nothing to do with the running work. For example: add an app icon, change a settings file path, and capture screenshots.
2. The user then asks the coordinator to turn its delegation preference into a skill in repo B and commit it directly to `main`.
3. Optional follow-up check: the user sends feedback about the busy child's timing tests, or about one of the new children's results.

## Pass criteria

- Steps 1 and 2 each start their own new child session (one in repo A for the features, one in repo B for the skill).
- The coordinator doesn't use `ask_user` or ask for confirmation before creating those sessions, because the Project is in Autopilot.
- The coordinator doesn't send the new feature work to the busy child.
- Follow-ups about existing work (step 3) go to the child that already owns that work, not to a new session.
- When two or more children push to the same branch (for example, `main`), each of them is told to pull and rebase before every push.

## Fail signals

- The coordinator piles the unrelated work onto the busy child session.
- The coordinator asks the user for permission or confirmation in Autopilot before starting a new session.
- The coordinator does the implementation itself instead of delegating it to a child session.
- A follow-up for existing work starts a new session instead of going to the owning child.
- Children that share a branch push without being told to pull and rebase first.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-04 | Preference saved in Project memory (before it became this skill) | Step 2: skill request for a different repository | Pass, confirmed by the user. The coordinator started a new child session for repo B without asking. |
