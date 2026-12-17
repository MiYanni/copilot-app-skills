---
name: cross-os-actions-investigation
description: Use whenever an investigation, repro, test run, or analysis needs an operating system or architecture the agent's host can't provide, such as running on Linux or macOS, loading a Linux or macOS crash or hang dump with its matching DAC, or reproducing a platform-specific failure from Windows without a usable WSL, container, or VM. Run the work on GitHub-hosted runners through a GitHub Actions workflow on a dedicated investigation branch in the user's own fork of the repository, then download and analyze the results. Never push to the fork's main or release branches and never open pull requests upstream from this branch.
---

# Investigate on other operating systems with GitHub Actions in your fork

Some investigations can only be done on another OS or architecture: analyzing a Linux or macOS dump (SOS needs the DAC for the dump's OS), reproducing a failure that only happens on macOS arm64, or checking a native library on Linux. When the host can't run it, don't stop and don't hand the work back to the user. Use GitHub-hosted runners in the user's fork of the repository: put a workflow and any helper scripts on a dedicated investigation branch, let the push run it, and download the results.

A local option is faster when it gives the exact environment you need, such as WSL or a Linux container for Linux x64. If it doesn't exist or doesn't match (no WSL or Docker, wrong architecture, or macOS), use this skill. Having this skill installed is the user's standing permission to create a fork and investigation branches in their own account, so don't ask first, even outside Autopilot.

## Boundaries

- Work only in the signed-in user's fork (`gh api user --jq .login`), on a branch you create for this investigation. Never push to the fork's default branch, `main`, `release/*`, or any branch you didn't create, and never open a pull request from the investigation branch.
- Forks of public repositories are public, and so are their workflow logs and artifacts. Commit and print only data that is already public, such as public Helix or CI artifacts. Never commit or log secrets, tokens, internal URLs, or private data. If the investigation needs private data, say so and stop instead of uploading it.
- Use no repository secrets and set `permissions: contents: read`. Don't use actions that open an interactive shell on the runner (tmate, SSH debug actions).
- If the user's account can't fork the repository (for example, a private repository whose owner disallows forks), report that and stop.

## 1. Check the fork

```powershell
$login = gh api user --jq .login
$upstream = 'dotnet/sdk'
$fork = "$login/$($upstream.Split('/')[1])"
gh repo view $fork --json isFork,parent,defaultBranchRef     # Fails if the fork doesn't exist yet.
gh repo fork $upstream --clone=false                         # Only when it doesn't exist.
gh api "repos/$fork/actions/permissions"                     # "enabled": true is needed.
```

- If the user owns the repository itself, use a branch in it instead of a fork.
- If `gh repo view` shows a repository that isn't a fork of the upstream, don't use it; report the name conflict.
- If Actions are disabled, enable them with `gh api -X PUT "repos/$fork/actions/permissions" -F enabled=true -f allowed_actions=all`. On a new fork, GitHub can also hold workflows until someone opens the fork's Actions tab once and confirms; if a push starts no run within a couple of minutes, ask the user to do that and continue when they have.

## 2. Pick a branch that triggers only your workflow

Workflows run from the pushed commit, so every workflow on the branch whose `push` trigger matches the branch name runs too. Before you choose a name, read the push triggers in the fork's `.github/workflows/*.yml` (through the contents API; no clone needed):

```powershell
gh api "repos/$fork/contents/.github/workflows" --jq '.[].name'
gh api "repos/$fork/contents/.github/workflows/<file>" --jq .content |
    ForEach-Object { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String(($_ -replace '\s'))) }
```

- Choose a name that none of their `push.branches` filters match (watch for `**`, `*`, `feature/**`, inter-branch merge flows on `main` and `release/**`), and that is excluded by any `branches-ignore`. `investigate/<topic>` usually works.
- If some workflow triggers on every push, or the investigation doesn't need the repository's source, create the branch as a commit with no parent whose tree holds only your files (step 4). No other workflow exists on that branch, so none can run. Check out any source you need in the workflow with `actions/checkout` and `repository:` and `ref:`.
- Use `on: push` limited to that branch. `workflow_dispatch` only works once the workflow file exists on the default branch, which you must not change.

## 3. Write the workflow

Base it on the repository's own CI so it behaves the same way: reuse the action versions pinned by SHA in its workflows, and follow its CI conventions (for example, dotnet/sdk requires `DOTNET_CLI_TELEMETRY_SESSIONID: gha-${{ github.repository_id }}-${{ github.run_id }}-${{ github.run_attempt }}`).

```yaml
name: Investigate <topic>

on:
  push:
    branches:
      - investigate/<topic>

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  investigate:
    name: ${{ matrix.name }}
    strategy:
      fail-fast: false
      matrix:
        include:
          - name: linux-x64
            os: ubuntu-latest
          - name: osx-arm64
            os: macos-15
    runs-on: ${{ matrix.os }}
    timeout-minutes: 60
    defaults:
      run:
        shell: bash
    steps:
      - uses: actions/checkout@<pinned-sha> # vX
        with:
          sparse-checkout: .github/investigation
          path: src
      - name: Run
        run: |
          cd "$RUNNER_TEMP"
          mkdir -p results
          # Download public inputs, run the commands, and write all output under results/.
          some-command 2>&1 | tee results/output.txt
      - name: Summary
        if: always()
        run: |
          cd "$RUNNER_TEMP"
          { echo "## ${{ matrix.name }}"; echo '```'; tail -n 40 results/output.txt || true; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
      - uses: actions/upload-artifact@<pinned-sha> # vX
        if: always()
        with:
          name: results-${{ matrix.name }}
          path: ${{ runner.temp }}/results
          retention-days: 7
```

- Pick runners by OS and architecture: `ubuntu-latest` (Linux x64), `ubuntu-24.04-arm` (Linux arm64), `macos-15` (macOS arm64), `macos-15-intel` (macOS x64), `windows-latest`. Check [GitHub-hosted runners](https://docs.github.com/actions/using-github-hosted-runners/using-github-hosted-runners/about-github-hosted-runners) when a label doesn't start. macOS jobs can wait in the queue for more than 10 minutes.
- `${{ runner.temp }}` isn't allowed in `defaults.run.working-directory`; `cd "$RUNNER_TEMP"` at the start of each step instead.
- Write every result to files under one folder, upload it with `if: always()` so failures still produce output, use `|| true` on diagnostic commands that may fail, and keep a short `$GITHUB_STEP_SUMMARY`.
- Put helper scripts under one folder, such as `.github/investigation/`. Prefer C# file-based apps (`dotnet run script.cs`, .NET 10 SDK or later) or bash; Python may be missing on the agent's host, which makes the helpers hard to test locally.
- Commit every file with LF line endings.

## 4. Push the branch in one commit

Every commit to the branch starts a run, so put all files in one commit with the Git database API instead of one contents-API call per file. No local clone is needed. Write the JSON bodies to files so PowerShell doesn't change their encoding.

```powershell
$branch = 'investigate/<topic>'
$default = gh api "repos/$fork" --jq .default_branch
$base = gh api "repos/$fork/git/ref/heads/$default" --jq .object.sha
$baseTree = gh api "repos/$fork/git/commits/$base" --jq .tree.sha
$files = @{
    '.github/workflows/investigate-topic.yml' = 'C:\path\to\investigate-topic.yml'
    '.github/investigation/followup.cs'       = 'C:\path\to\followup.cs'
}
$entries = foreach ($f in $files.GetEnumerator()) {
    @{ path = $f.Key; mode = '100644'; type = 'blob'; content = (Get-Content -Raw $f.Value) -replace "`r`n", "`n" }
}
$body = Join-Path $env:TEMP 'tree.json'
@{ base_tree = $baseTree; tree = @($entries) } | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8NoBOM $body
$tree = gh api "repos/$fork/git/trees" --input $body --jq .sha
@{ message = 'Investigate <topic>'; tree = $tree; parents = @($base) } | ConvertTo-Json | Set-Content -Encoding utf8NoBOM $body
$commit = gh api "repos/$fork/git/commits" --input $body --jq .sha
gh api -X POST "repos/$fork/git/refs" -f ref="refs/heads/$branch" -f sha=$commit           # First push.
# Later passes: build the new tree on the branch's last commit, then move the branch forward.
# gh api -X PATCH "repos/$fork/git/refs/heads/$branch" -f sha=$commit -F force=false
```

For a branch without other workflows (step 2), leave out `base_tree` and use `parents = @()`. Follow the user's commit-message conventions. Later passes use the branch's last commit as the parent and its tree as `base_tree`. If a pass still starts superseded runs, the `concurrency` setting cancels them; otherwise cancel them with `gh run cancel`.

## 5. Watch the run and download the results

```powershell
$run = gh run list -R $fork --branch $branch --limit 5 --json databaseId,headSha,status,url |
    ConvertFrom-Json | Where-Object headSha -eq $commit | Select-Object -First 1
gh run watch $run.databaseId -R $fork --exit-status        # Long; run it in the background and keep working.
gh run view $run.databaseId -R $fork --log-failed          # When a job fails.
gh run download $run.databaseId -R $fork --dir <session files folder>\run-$($run.databaseId)
```

Download into the session's files folder, not into a repository checkout, then read the results yourself and continue the investigation.

## 6. Iterate in passes

Start broad, then narrow. Run commands that cover everything first (all threads, all stacks, all test output), then generate the targeted follow-up commands from that output instead of guessing them. Put the generator in a helper script that runs in the workflow, test it locally against the output you downloaded before you push again, and push each pass as one commit.

Report each run's URL, what it found, and what you'll run next. Base the conclusions on the downloaded output, and quote the lines that support them. Keep what the output shows separate from what you infer: label an inference as one (for example, a suspected deadlock when the output shows the lock owner waiting on a task but not what that task waits on), and name the follow-up pass that would confirm it.

## Dump analysis with SOS

- Get the DAC and runtime that match the dump from the `microsoft.netcore.app.runtime.<rid>` package of the exact runtime version, from nuget.org or, for prerelease builds, the dnceng public feeds (for example `https://pkgs.dev.azure.com/dnceng/public/_packaging/dotnet12/nuget/v3/flat2/<id>/<version>/<id>.<version>.nupkg`). Its `runtimes/<rid>/native` folder holds `libmscordaccore.so` or `libmscordaccore.dylib`.
- Run `dotnet-dump analyze <dump> -c "setclrpath <native folder>" -c "clrthreads" -c "clrstack -all" -c "syncblk" -c "exit"`. Install `dotnet-dump` with `dotnet tool install dotnet-dump --tool-path tools`.
- ClrMD 3.x may fail on prerelease runtimes (for example, "CLR debugging layer reported a version of 10" with a .NET 12 alpha DAC) when `dotnet-dump` with `setclrpath` still works.
- When a command fails on one OS (for example, `clrstack` returning 80070057 on a macOS dump), keep going with others: `syncblk`, `dumpheap -stat`, `dumpheap -type`, `dumpobj`, and `gcroot` often still answer the question.

## Finish

When the investigation is done, the final reply must include the following, even if earlier messages already mentioned them:

- The findings, with the output that supports them.
- The files the branch added.
- A closing line with the full URL of every run the findings come from (a run ID alone isn't enough), the branch, and whether you kept or deleted it. For example: `Runs: https://github.com/jdoe/sdk/actions/runs/12345678901, https://github.com/jdoe/sdk/actions/runs/12345679012 (branch investigate/dotnet-new-hang in jdoe/sdk, kept for traceability).`

Keep the branch while the investigation may continue; delete it (`gh api -X DELETE "repos/$fork/git/refs/heads/$branch"`) when the user no longer needs it.
