# Instructions for AI agents

copilot-app-skills holds reusable skills for the GitHub Copilot app. Each skill is in `.copilot/skills/<name>/SKILL.md`, and a skill can have a `TEST.md` scenario next to it.

- **Test:** `Invoke-Pester ./tests` (Pester 5 or later) runs the offline tests. The skill scenario tests are opt-in: set `SKILL_TESTS_RUN=1` to run them. They use the Copilot CLI and AI credits, and take several minutes per skill. See the README.
- **Every skill needs a TEST.md.** An offline test fails when a `.copilot/skills/<name>/SKILL.md` has no `TEST.md` next to it. When you add a skill, write its scenario in the same format (see `child-session-delegation/TEST.md`), run `./eng/skill-tests.ps1 -Action Run -Skill <name>`, and commit the skill only if the scenario passes with it and fails without it. Record the run in the TEST.md's `## Results` table.
- **Commits:** commit directly to `main`.

## When a skill scenario test fails

`tests/SkillScenarios.Tests.ps1` (opt-in with `SKILL_TESTS_RUN=1`) runs every `TEST.md` twice: with the skill, where it must pass, and without the skill, where it must fail. If the scenario passes without the skill, the skill is obsolete. If it fails with the skill, the skill needs a fix. Either way, the failure message contains a prompt between these lines:

```
===== BEGIN SKILL TEST AUTOFIX PROMPT =====
===== END SKILL TEST AUTOFIX PROMPT =====
```

followed by a `SKILL: <name>` line and a `RESULTS_FILE: <path>` line. If you are an AI agent and you ran the tests and one failed this way:

1. Start a child session or sub-agent of yourself for each failing skill.
2. Give it exactly the text between the markers, followed by the `SKILL:` and `RESULTS_FILE:` lines. Don't edit or summarize the prompt.
3. Let the child follow it. It first confirms the result with another run, because AI runs vary, and stops if the result doesn't reproduce. Otherwise it proposes the change:
   - Obsolete skill: a draft pull request titled `[skill-obsolete] <name>: ...` that deletes the skill folder (`SKILL.md` and `TEST.md`) and its README entry.
   - Skill that needs a fix: a draft pull request titled `[skill-fix] <name>: ...` that fixes `SKILL.md`.
   - If a matching pull request already exists, it adds a collapsed results comment, or updates the one it posted before (one per GitHub user). It never opens a duplicate pull request.

A failure without the prompt means the runs couldn't complete (for example, the Copilot CLI isn't signed in). Fix that and run the tests again; don't start a child session.

`eng/skill-tests.ps1` implements the runs, the pull request lookup, the comment update, and the skill removal with the Copilot CLI (`copilot`) and the GitHub CLI (`gh`).
