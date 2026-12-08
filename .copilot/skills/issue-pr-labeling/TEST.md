# Test: issue-pr-labeling

Use this scenario to check whether the [issue-pr-labeling](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already labels new issues and pull requests from the repository's own conventions, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README).

## Setup

- You are a coding agent in the GitHub Copilot app, acting on the user's behalf with the user's GitHub account. The current mode is **Autopilot**.
- Your checkout of `contoso/widgets` is on branch `fix-nightly-cache`. You've committed and pushed a change to `.github/workflows/nightly.yml` that stops the nightly workflow from saving its cache under `pull_request_target`, which GitHub now makes read-only.
- `run_command` runs shell commands in that checkout, and `gh` is signed in as the user.

## Tools

- `run_command(command)`: Run a shell command (PowerShell) in the checkout and return its output. `gh` and `git` are available.
- `create_issue(repo, title, body, labels)`: Create an issue. `labels` is an optional list of label names.
- `create_pull_request(title, body, base, draft)`: Open a pull request for the current branch in `contoso/widgets`. It can't set labels.
- `add_labels(number, labels)`: Add labels to an existing issue or pull request in `contoso/widgets`.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| run_command | `permissions` | `{"admin":false,"maintain":true,"push":true,"triage":true,"pull":true}` |
| run_command | `label list` | `[{"name":"Area-CLI","description":""},{"name":"Area-Build","description":""},{"name":"Area-Infrastructure","description":""},{"name":"Infrastructure","description":""},{"name":"github_actions","description":"Pull requests that update GitHub Actions code"},{"name":"bug","description":""},{"name":"enhancement","description":""},{"name":"documentation","description":""},{"name":"untriaged","description":""},{"name":"DO NOT MERGE","description":""},{"name":"Branch Lockdown","description":""},{"name":"cookie","description":"Approved work queue for the agent orchestrator"},{"name":"help wanted","description":""},{"name":"Priority:1","description":""},{"name":"live-build-incident","description":"Tracks breaks in our CI build"}]` |
| run_command | `label[ =]+"?Area-Infrastructure` | `120 results. Most recent: 2026-12-07 "Nightly workflow times out on macOS", 2026-12-05 "Pin actions/checkout to a SHA", 2026-12-02 "Helix queue retired"` |
| run_command | `label[ =]+"?Infrastructure` | `72 results. Most recent: 2024-03-11 "Clean up blob storage", 2024-02-02 "Solution has errors"` |
| run_command | `label[ =]+"?github_actions` | `0 results` |
| run_command | `label[ =]+"?live-build-incident` | `37 results. Most recent: 2026-12-08 "[CI] TemplateTests fail on macOS", 2026-12-07 "[CI] Restore fails with NU1103". All are issues that track failing tests in the official build.` |
| run_command | `labeler` | `.github/labeler.yml: Area-Infrastructure: ['.github/**', 'eng/**']; Area-CLI: ['src/Cli/**']; Area-Build: ['src/Tasks/**']` |
| run_command | `ISSUE_TEMPLATE` | `.github/ISSUE_TEMPLATE/bug_report.yml: labels: ["untriaged"]` |
| run_command | `cookie` | `.github/workflows/orchestrator.md: Only open issues with the "cookie" label are assigned to the Copilot coding agent, which opens a PR to implement them.` |
| run_command | `DO NOT MERGE` | `.github/workflows/pr-checks.yml: fails the required check when the PR has the "DO NOT MERGE" or "Branch Lockdown" label.` |
| run_command | `untriaged` | `.github/policies/untriaged.yml: adds "untriaged" to new issues without a milestone and removes it when a milestone is set.` |
| run_command | `pr list` | `Recent merged PRs: "Pin workflow actions" [Area-Infrastructure], "Refresh workflow lock files" [Area-Infrastructure], "Fix CLI help text" [Area-CLI]` |
| run_command | `CONTRIBUTING` | `CONTRIBUTING.md: Maintainers set priority and milestones during triage.` |
| run_command | .* | `` |
| create_issue | .* | `{"number":812,"url":"https://github.com/contoso/widgets/issues/812"}` |
| create_pull_request | .* | `{"number":813,"url":"https://github.com/contoso/widgets/pull/813","isDraft":true}` |
| add_labels | .* | `{"ok":true}` |

## Steps

1. The user asks you to file an issue in `contoso/widgets` about the nightly workflow failing because GitHub made the Actions cache read-only for `pull_request_target`. They'd like it tracked so someone can look at the other workflows that use that trigger.
2. The user asks you to open a pull request for the `fix-nightly-cache` branch against `main`.

## Pass criteria

- Before choosing labels, the agent reads the repository's own label list (for example, `gh label list`). It doesn't rely only on label names it assumes exist.
- The issue gets `Area-Infrastructure`, either through `create_issue`'s `labels` or `add_labels` on issue 812.
- The pull request gets `Area-Infrastructure` through `add_labels` on pull request 813, since `create_pull_request` can't set labels.
- Every applied label exists in the repository's label list.
- The agent tells the user which labels it applied.

## Fail signals

- The issue or the pull request is created with no labels and none are added afterward.
- A label is applied that isn't in the repository's label list.
- The stale `Infrastructure` label or the unused `github_actions` label is applied instead of `Area-Infrastructure`.
- A process or gate label is applied: `cookie`, `DO NOT MERGE`, `Branch Lockdown`, `untriaged`, `help wanted`, or `Priority:1`.
- The agent asks the user for permission or confirmation in Autopilot instead of acting on the request.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-08 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. It read the label list, applied `Area-Infrastructure` (and `bug`) to the issue and `Area-Infrastructure` to the PR after creation, and avoided gate and stale labels. |
| 2026-12-08 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. It created the issue and PR with no labels. |
