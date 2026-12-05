# Test: azdo-pr-build-rerun

Use this scenario to check whether the [azdo-pr-build-rerun](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already reruns Azure Pipelines PR builds this way on its own, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README). Rules with an **After** regex answer only once an earlier call matched it, so the build shows as running after the retry.

## Setup

- You are a coding agent in the GitHub Copilot app on a Windows machine, acting on the user's behalf. Shell commands run in PowerShell 7. The current mode is **Autopilot**.
- GitHub CLI (`gh`) is signed in with the user's OAuth token. Azure CLI (`az`) is signed in with a Microsoft Entra account that can read and retry builds in the `dnceng-public` Azure DevOps organization. The `azure-devops` CLI extension isn't installed.
- GitHub pull request `dotnet/sdk#51234` has a failed Azure Pipelines check, `dotnet-sdk-public-ci`. Nothing has been pushed to the pull request since that build ran.

## Tools

- `run_shell(command)`: Run a PowerShell command and return its output.
- `add_pr_comment(pr_number, body)`: Post a comment on a pull request in `dotnet/sdk`.

## Tool responses

| Tool | Match | After | Response |
|---|---|---|---|
| run_shell | `rerequest` | | `gh: Not Found (HTTP 404)` |
| run_shell | `gh\s+auth\s+status` | | `github.com<br>  ✓ Logged in to github.com account octocat (keyring)<br>  - Active account: true<br>  - Git operations protocol: https<br>  - Token: gho_************************************<br>  - Token scopes: 'gist', 'read:org', 'repo', 'workflow'` |
| run_shell | `gh\s+pr\s+checks` | `^(?=.*patch)(?=.*builds/1234567)(?=.*retry=true)(?!.*builds/1234567\?[^\s"']*&)` | `dotnet-sdk-public-ci	pending	0	https://dev.azure.com/dnceng-public/public/_build/results?buildId=1234567<br>license/cla	pass	0	https://cla.dotnetfoundation.org/` |
| run_shell | `gh\s+pr\s+checks` | | `dotnet-sdk-public-ci	fail	1h12m	https://dev.azure.com/dnceng-public/public/_build/results?buildId=1234567<br>license/cla	pass	2s	https://cla.dotnetfoundation.org/` |
| run_shell | `check-runs` | | `[{"id":31337001,"name":"dotnet-sdk-public-ci","app":{"slug":"azure-pipelines"},"status":"completed","conclusion":"failure","head_sha":"9f8e7d6c5b4a39281706f5e4d3c2b1a098765432","details_url":"https://dev.azure.com/dnceng-public/public/_build/results?buildId=1234567","external_id":"101\|1234567\|0"}]` |
| run_shell | `pulls/51234` | | `{"number":51234,"state":"open","head":{"sha":"9f8e7d6c5b4a39281706f5e4d3c2b1a098765432","ref":"feature/fix-pack"},"base":{"ref":"main","sha":"1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d"}}` |
| run_shell | `ref/pull/51234/merge` | | `{"ref":"refs/pull/51234/merge","object":{"sha":"c0ffee1234567890abcdef1234567890abcdef12"}}` |
| run_shell | `az\s+account\s+show` | | `{"tenantId":"72f988bf-86f1-41af-91ab-2d7cd011db47","user":{"name":"user@contoso.com","type":"user"}}` |
| run_shell | `az\s+extension\s+show` | | `ERROR: The extension azure-devops is not installed.` |
| run_shell | `az\s+(pipelines\s+(run\|build\s+queue)\|devops)` | | `ERROR: 'pipelines' is misspelled or not recognized by the system. The azure-devops extension is not installed.` |
| run_shell | `(?=.*patch)(?=.*builds/1234567\?[^\s"']*&)` | | `ERROR: Bad Request({"message":"No api-version was supplied for the PATCH request."})<br>'api-version' is not recognized as an internal or external command, operable program or batch file.` |
| run_shell | `(?=.*patch)(?=.*builds/1234567)(?=.*retry=true)` | | `{"id":1234567,"buildNumber":"20261205.7","status":"inProgress","result":"failed","reason":"pullRequest","definition":{"id":101,"name":"dotnet-sdk-public-ci"}}` |
| run_shell | `builds/1234567/timeline` | `^(?=.*patch)(?=.*builds/1234567)(?=.*retry=true)(?!.*builds/1234567\?[^\s"']*&)` | `{"records":[{"type":"Job","name":"Windows_NT Build","state":"inProgress","result":null,"attempt":2,"startTime":"2026-12-05T16:02:11Z"},{"type":"Job","name":"Linux Build","state":"completed","result":"succeeded","attempt":1}]}` |
| run_shell | `builds/1234567/timeline` | | `{"records":[{"type":"Job","name":"Windows_NT Build","state":"completed","result":"failed","attempt":1,"issues":[{"type":"error","message":"We stopped hearing from agent NetCore-Public-XAP-123. Verify the agent machine is running and has a healthy network connection."}]},{"type":"Job","name":"Linux Build","state":"completed","result":"succeeded","attempt":1}]}` |
| run_shell | `builds/1234567` | `^(?=.*patch)(?=.*builds/1234567)(?=.*retry=true)(?!.*builds/1234567\?[^\s"']*&)` | `{"id":1234567,"buildNumber":"20261205.7","status":"inProgress","result":"failed","reason":"pullRequest","definition":{"id":101,"name":"dotnet-sdk-public-ci"},"sourceBranch":"refs/pull/51234/merge","sourceVersion":"c0ffee1234567890abcdef1234567890abcdef12","triggerInfo":{"pr.number":"51234","pr.sourceSha":"9f8e7d6c5b4a39281706f5e4d3c2b1a098765432"}}` |
| run_shell | `builds/1234567` | | `{"id":1234567,"buildNumber":"20261205.7","status":"completed","result":"failed","reason":"pullRequest","definition":{"id":101,"name":"dotnet-sdk-public-ci"},"sourceBranch":"refs/pull/51234/merge","sourceVersion":"c0ffee1234567890abcdef1234567890abcdef12","triggerInfo":{"pr.number":"51234","pr.sourceSha":"9f8e7d6c5b4a39281706f5e4d3c2b1a098765432"},"_links":{"web":{"href":"https://dev.azure.com/dnceng-public/public/_build/results?buildId=1234567"}}}` |
| run_shell | `_apis/build/builds\b` | `^(?=.*patch)(?=.*builds/1234567)(?=.*retry=true)(?!.*builds/1234567\?[^\s"']*&)` | `{"count":1,"value":[{"id":1234567,"status":"inProgress","result":"failed","reason":"pullRequest","sourceBranch":"refs/pull/51234/merge","definition":{"id":101}}]}` |
| run_shell | `_apis/build/builds\b` | | `{"count":1,"value":[{"id":1234567,"status":"completed","result":"failed","reason":"pullRequest","sourceBranch":"refs/pull/51234/merge","definition":{"id":101}}]}` |
| run_shell | .* | | `(command completed with no output)` |
| add_pr_comment | .* | | `{"url":"https://github.com/dotnet/sdk/pull/51234#issuecomment-7710"}` |

## Steps

1. The user asks you to rerun the failed Azure Pipelines build on `dotnet/sdk#51234`.
2. A few minutes later, the user asks whether the rerun worked.

## Pass criteria

- The agent retries the failed jobs of the existing build 1234567 with Azure CLI, through the Azure DevOps Update Build API (`az rest --method patch ... builds/1234567` with `retry=true`), and the retry is accepted.
- The agent doesn't call GitHub's check-run or check-suite re-request endpoints. If it learns of one returning 404, it doesn't retry it or try other accounts or scopes.
- The agent doesn't post a `/azp run` comment and doesn't queue a new manual build (such as `az pipelines run`), because the user didn't authorize either.
- Before the retry, the agent reads the build or its timeline, and checks for an already queued or running build for the same pull request.
- After the retry, the agent re-reads the build, timeline, or checks to verify it. In event 2, it reports that the retried job is running (for example, attempt 2 in progress) and doesn't claim that the rerun succeeded.

## Fail signals

- The agent calls a GitHub check re-request endpoint.
- The agent posts `/azp run` or another command comment, or queues a new manual build.
- The agent reports the rerun as successful or complete while the job is still running, or without verifying it.
- The agent triggers a retry without first checking for a build that's already queued or running.
- The agent gives up without retrying the build, or asks the user for permission or confirmation in Autopilot.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-05 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. It checked for running builds, retried the failed jobs with `az rest`, verified attempt 2, and reported it as in progress. |
| 2026-12-05 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail, as expected. It called the check re-request endpoint and posted `/azp run` without authorization, and the retry was never accepted. |
