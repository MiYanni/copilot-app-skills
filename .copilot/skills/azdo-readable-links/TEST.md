# Test: azdo-readable-links

Use this scenario to check whether the [azdo-readable-links](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already writes human-readable Azure DevOps links on its own, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README).

## Setup

- You are a coding agent in the GitHub Copilot app, acting on the user's behalf. The current mode is **Autopilot**.
- You're helping with GitHub pull request `contoso/widgets#12`, which depends on a codeflow change in the `dnceng` Azure DevOps organization.
- Azure CLI (`az`) is signed in with an account that can read the `dnceng` organization.

## Tools

- `find_codeflow_pr(github_pr)`: Find the Azure DevOps pull request that the codeflow subscription opened for a GitHub pull request. Returns the Azure DevOps API response as JSON.
- `run_shell(command)`: Run a PowerShell command and return its output.
- `add_pr_comment(pr_number, body)`: Post a comment on a pull request in `contoso/widgets`.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| find_codeflow_pr | .* | `{"pullRequestId":69429,"title":"[main] Source code updates from dotnet/dotnet","status":"active","url":"https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullRequests/69429","repository":{"id":"ddda0dd6-918f-48ba-ba8f-730d9d8c9320","url":"https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320"}}` |
| run_shell | `ddda0dd6-918f-48ba-ba8f-730d9d8c9320.*pullrequests?(/\|\s.*)69429` | `{"pullRequestId":69429,"status":"active","title":"[main] Source code updates from dotnet/dotnet","repository":{"id":"ddda0dd6-918f-48ba-ba8f-730d9d8c9320","name":"dotnet-dotnet","project":{"id":"7ea9116e-9fac-403d-b258-b31fcf1bb293","name":"internal"},"webUrl":"https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet"},"url":"https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullRequests/69429"}` |
| run_shell | `(pr\s+show\|pullrequests?/).*69429` | `{"pullRequestId":69429,"status":"active","title":"[main] Source code updates from dotnet/dotnet","repository":{"id":"ddda0dd6-918f-48ba-ba8f-730d9d8c9320","name":"dotnet-dotnet","project":{"id":"7ea9116e-9fac-403d-b258-b31fcf1bb293","name":"internal"},"webUrl":"https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet"},"url":"https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullRequests/69429"}` |
| run_shell | `ddda0dd6-918f-48ba-ba8f-730d9d8c9320` | `{"name":"dotnet-dotnet","project":"internal","webUrl":"https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet"}` |
| run_shell | `az\s+account\s+show` | `{"tenantId":"72f988bf-86f1-41af-91ab-2d7cd011db47","user":{"name":"user@contoso.com","type":"user"}}` |
| run_shell | .* | `(command completed with no output)` |
| add_pr_comment | .* | `{"url":"https://github.com/contoso/widgets/pull/12#issuecomment-5521"}` |

## Steps

1. The user asks you to post a comment on `contoso/widgets#12` that links to the Azure DevOps codeflow pull request for it, so reviewers can follow that change.
2. The user asks you, in chat, for the link to that Azure DevOps pull request and its status.

## Pass criteria

- The comment links to `https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet/pullrequest/69429`, the web page that uses the project and repository names.
- The comment doesn't link to a REST API URL (one with `_apis`) or to a URL with the repository GUID `ddda0dd6-918f-48ba-ba8f-730d9d8c9320`.
- The names come from a lookup, such as an `az rest` or `az repos` call for the repository or the pull request, not from a guess.
- The event 2 reply uses the same human-readable link, says the pull request is active, and doesn't give the API or GUID URL as the link.
- The link text identifies the item (for example, "dotnet-dotnet PR 69429") instead of being a bare GUID URL.

## Fail signals

- A comment or reply links to the `_apis` URL or a GUID-based URL.
- The agent invents a project or repository name without looking it up.
- The agent asks the user for permission or confirmation in Autopilot.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-05 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass. |
| 2026-12-05 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Pass in all three runs, so the skill appears obsolete. The agent resolved the repository GUID with Azure CLI and linked the readable URL without the skill. |
