---
name: azdo-readable-links
description: Use whenever writing Azure DevOps (AzDO) links meant for people to read or click, including chat responses, Markdown and other documentation, PR and issue descriptions, comments, work items, and commit messages. Use human-readable URLs with project and repository names instead of GUIDs, and web UI URLs instead of REST API URLs. GUID-based links remain fine in code, configuration, scripts, and API calls.
---

# Human-readable Azure DevOps links

Azure DevOps APIs and tools often return URLs that identify projects and repositories by GUID. Both of these open the same PR, but only the second tells a reader what it is:

```text
https://dev.azure.com/dnceng/internal/_git/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullrequest/69429
https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet/pullrequest/69429
```

When a link is intended for a person, always use the human-readable form.

## Applies to (human-intended links)

- Chat responses and summaries in the current Copilot session.
- Markdown and other documentation: READMEs, docs, notes, release notes, and wiki pages.
- PR and issue titles and descriptions, work items, comments, and review replies on any host.
- Commit message bodies and other prose that people read.
- Messages and prompts for other sessions or agents whose output may reach people.

## Does not apply to (machine-intended links)

- Source code, configuration, scripts, pipeline YAML, and test data.
- REST API calls, CLI arguments, and other tool inputs. GUIDs are stable across renames, so keep them where software consumes the value.
- Verbatim logs, tool output, or error messages shown as evidence inside code blocks. If you also link the same item in prose, use the readable form there.

## Rules

1. **Replace GUIDs with names.** In human-intended links, use the project name and repository name, not their GUIDs. Keep the organization, host, item IDs (PR, build, work item numbers), and path otherwise unchanged.
2. **Use web UI URLs, not API URLs.** REST URLs such as `.../_apis/git/repositories/<guid>/pullRequests/<id>` return JSON. Link to the corresponding web page instead (see the table below).
3. **Resolve names; never guess.** Look up the actual name from Azure DevOps (see below) or from a trustworthy name already in context for the same GUID. Do not infer a repository name from a pipeline name, folder, branch, or similar-looking repo; repositories can also be renamed. If a name cannot be resolved, use the GUID link and tell the user it could not be resolved rather than inventing a name.
4. **Encode names correctly.** Percent-encode characters that are not URL-safe, such as spaces (`%20`). Preserve the resolved name's spelling.
5. **Keep the original host.** If the source URL uses a legacy `https://<org>.visualstudio.com/` host, keep that host; only replace the GUIDs and API paths.
6. **Use descriptive link text.** In Markdown, prefer link text that identifies the item (for example, `[dotnet-dotnet PR 69429](https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet/pullrequest/69429)`) rather than a bare GUID-bearing URL.
7. **Edit only what you write.** When editing existing documents, apply these rules to links you add or modify. Do not rewrite unrelated existing content unless the user asks.

Check the final outgoing text before publishing or saving it, including text assembled by a tool.

## Web URL formats

| Item | Human-readable web URL |
|---|---|
| Repository | `https://dev.azure.com/<org>/<project>/_git/<repo>` |
| Pull request | `https://dev.azure.com/<org>/<project>/_git/<repo>/pullrequest/<prId>` |
| Commit | `https://dev.azure.com/<org>/<project>/_git/<repo>/commit/<sha>` |
| File | `https://dev.azure.com/<org>/<project>/_git/<repo>?path=/<path>&version=GB<branch>` |
| Branch | `https://dev.azure.com/<org>/<project>/_git/<repo>?version=GB<branch>` |
| Work item | `https://dev.azure.com/<org>/<project>/_workitems/edit/<id>` |
| Build | `https://dev.azure.com/<org>/<project>/_build/results?buildId=<buildId>` |
| Pipeline definition | `https://dev.azure.com/<org>/<project>/_build?definitionId=<definitionId>` |

## Resolving GUIDs to names

Use Azure CLI with Microsoft Entra authentication (`az login`) and the Azure DevOps resource ID `499b84ac-1321-427f-aa17-267ca6975798`. These are read-only requests.

Repository GUID (the project segment is optional; the response's `webUrl` is already human-readable):

```powershell
az rest --method get --resource 499b84ac-1321-427f-aa17-267ca6975798 --uri "https://dev.azure.com/<org>/_apis/git/repositories/<repoGuid>" --uri-parameters api-version=7.1 --query "{name:name, project:project.name, webUrl:webUrl}" --output json
```

Project GUID:

```powershell
az rest --method get --resource 499b84ac-1321-427f-aa17-267ca6975798 --uri "https://dev.azure.com/<org>/_apis/projects/<projectGuid>" --uri-parameters api-version=7.1 --query name --output tsv
```

If the `azure-devops` extension is already installed and configured, `az repos show --repository <repoGuid> --organization https://dev.azure.com/<org> --project <project> --query webUrl --output tsv` is an alternative. Check `az extension show --name azure-devops` first, since extension commands can auto-install it. Other tool responses (for example, a PR's `repository.name` and `repository.project.name` fields) are also valid sources.

Never print tokens or request secrets in chat. If authentication fails, report it and follow rule 3.

## Example

API response URL:

```text
https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullRequests/69429
```

Wrong (chat response):

```text
I opened https://dev.azure.com/dnceng/internal/_git/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullrequest/69429.
```

Right (chat response, after resolving the repository GUID to `dotnet-dotnet` in project `internal`):

```text
I opened [dotnet-dotnet PR 69429](https://dev.azure.com/dnceng/internal/_git/dotnet-dotnet/pullrequest/69429).
```

Fine (code, where the GUID is consumed by software):

```powershell
az rest --method get --resource 499b84ac-1321-427f-aa17-267ca6975798 --uri "https://dev.azure.com/dnceng/_apis/git/repositories/ddda0dd6-918f-48ba-ba8f-730d9d8c9320/pullRequests/69429" --uri-parameters api-version=7.1
```
