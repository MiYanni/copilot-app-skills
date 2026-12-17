---
name: azdo-task-definition-lookup
description: Use whenever you need facts about an Azure Pipelines task, such as `EsrpRelease@14` or `PowerShell@2`, including its inputs, an input's label, type, required flag, default, allowed options, visibility rule, aliases, or help text, its available versions, execution handler, demands, or deprecation, or whenever you write, review, or fix pipeline YAML that uses a task. Look up the task.json definition installed in the Azure DevOps organization through its REST API with an Azure CLI token, and treat it as the source of truth over documentation or memory.
---

# Look up Azure Pipelines task definitions

Every Azure Pipelines task is defined by a `task.json` that lists its inputs, versions, and execution details. The definitions installed in an Azure DevOps organization are what pipelines in that organization actually run, so they are the source of truth for what a task accepts. Documentation, wiki pages, blog posts, and memory can be out of date or describe a different major version. Don't guess an input's name, type, default, or allowed values: look it up.

For example, one internal wiki's NuGet example for `EsrpRelease@14` set `domaintenantid` to a tenant ID that the installed v14 pick list doesn't offer; the pick list only allows the AME, PME, and Torus tenants. When documentation and the installed definition disagree, follow the installed definition and tell the user about the mismatch.

## Choose the organization

Installed tasks and versions differ between organizations, especially for tasks that come from extensions. Use the organization the pipeline runs in:

- A pipeline, build, or PR URL in the conversation (`https://dev.azure.com/<org>/...` or `https://<org>.visualstudio.com/...`).
- The repository's Azure DevOps remote URL, when the pipeline YAML lives in Azure DevOps.
- The organization named by the user or by earlier context.

If none of these identifies it, ask the user. In Autopilot, pick the most likely organization from context, say which one you used, and continue.

## Query the REST API

Use an Azure CLI access token for Azure DevOps (resource ID `499b84ac-1321-427f-aa17-267ca6975798`). A normal `az login` is enough; no PAT is needed. These requests are read-only.

| Request | Returns |
|---|---|
| `GET https://dev.azure.com/<org>/_apis/distributedtask/tasks?api-version=7.1` | Every task version installed in the organization (hundreds of entries, a few MB). Use it to find a task's `id` by `name`. |
| `GET https://dev.azure.com/<org>/_apis/distributedtask/tasks/<taskId>?api-version=7.1` | Every installed version of one task. |

In PowerShell 7, use `Invoke-WebRequest` and parse the body with `ConvertFrom-Json -AsHashtable`:

```powershell
$org = 'dnceng'; $task = 'EsrpRelease'; $major = 14

$token = az account get-access-token --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken --output tsv
$headers = @{ Authorization = "Bearer $token" }
function Get-AzdoJson([string] $uri) {
    (Invoke-WebRequest -Uri $uri -Headers $headers).Content | ConvertFrom-Json -AsHashtable
}

# Find the task's ID. More than one extension can install a task with the same name.
$all = Get-AzdoJson "https://dev.azure.com/$org/_apis/distributedtask/tasks?api-version=7.1"
$all.value | Where-Object { $_.name -eq $task } | Group-Object { $_.id } | ForEach-Object {
    [pscustomobject]@{ id = $_.Name; extension = $_.Group[0].contributionIdentifier; majors = ($_.Group.version.major | Sort-Object -Unique) -join ',' }
}

# Get the task's versions and resolve Name@<major> to the newest minor and patch.
$taskId = 'be2a31a6-134a-482d-a926-deef3349ffca'
$versions = (Get-AzdoJson "https://dev.azure.com/$org/_apis/distributedtask/tasks/$taskId`?api-version=7.1").value
$def = $versions | Where-Object { $_.version.major -eq $major } |
    Sort-Object { $_.version.minor }, { $_.version.patch } -Descending | Select-Object -First 1

# All inputs, then one input in full (YAML can use an input's name or one of its aliases).
$def.inputs | ForEach-Object { [pscustomobject]@{ name = $_.name; type = $_.type; required = $_.required; default = $_.defaultValue; visibleRule = $_.visibleRule } } | Format-Table
$def.inputs | Where-Object { $_.name -eq 'approvers' -or $_.aliases -contains 'approvers' } | ConvertTo-Json -Depth 10
```

- **Don't use plain `ConvertFrom-Json` or `Invoke-RestMethod` for the full task list.** Some installed definitions contain a property with an empty name, which plain `ConvertFrom-Json` rejects and `Invoke-RestMethod` handles by silently returning the raw string, so counts and filters come out wrong without an error. `-AsHashtable` parses it correctly.
- **Avoid `az rest` for task details on Windows.** It re-encodes output to the console code page and drops characters it can't encode, which can corrupt help text. It's fine for a quick ID lookup, such as `--query "value[?name=='EsrpRelease'] | [0].id"`.
- Don't print the token or put it in files, chat, or commits. If the token request or an API call fails with 401 or 403, report it instead of guessing the definition.

## Resolve the task reference

- `Name@N` in YAML means major version `N`. Pick the installed entry whose `version.major` is `N` with the highest `minor`, then `patch`. If no installed entry has that major, say so and list the majors that are installed.
- Match `name` case-insensitively. YAML can also reference a task by its GUID, or by `<contributionIdentifier>.<name>@N` to choose between tasks with the same name from different extensions. Built-in tasks have no `contributionIdentifier`.
- If several tasks share the name and the YAML doesn't say which, list them with their extensions instead of picking one silently.

## Read the definition

Each task version has these fields:

| Field | Meaning |
|---|---|
| `name`, `friendlyName`, `description`, `helpMarkDown`, `helpUrl` | How the task is named and documented in the task editor. |
| `version` | `major`, `minor`, `patch`, and `isTest`. |
| `contributionIdentifier`, `contributionVersion` | The extension that installed the task, if any. |
| `execution`, `preJobExecution`, `postJobExecution` | Handlers, such as `Node20_1` or `PowerShell3`. |
| `demands`, `minimumAgentVersion`, `runsOn` | Agent requirements. |
| `groups` | Maps each `groupName` to a `displayName`, the section the input appears in. |
| `inputs` | The task's inputs (see below). |
| `outputVariables`, `restrictions` | Output variables, and limits on commands or settable variables. |
| `deprecated`, `deprecationMessage`, `retiredDate`, `preview` | Lifecycle state. Mention it when it's set. |

Each input has:

| Field | Meaning |
|---|---|
| `name`, `aliases` | The YAML key. Any alias works too. |
| `label`, `helpMarkDown` | The editor label and tooltip text. |
| `type` | For example `string`, `multiLine`, `boolean`, `pickList`, `radio`, `filePath`, or `connectedService:AzureRM`. |
| `required`, `defaultValue` | Whether it's required, and the value used when it's omitted. |
| `options` | For `pickList` and `radio`, the allowed values (keys) and their display text (values). |
| `properties` | Extra behavior. `EditableOptions: True` means a pick list also accepts values that aren't in `options`. |
| `visibleRule` | When the input applies, for example `contentsource = Folder`. A required input only matters when its rule is true. |
| `groupName`, `validation` | Its editor section, and an expression the value must satisfy. |

When reporting an input, give its label, type, required flag, default, allowed options (and whether they're editable), visibility rule, group display name, aliases, and help text, plus the exact task version you read (for example `EsrpRelease 14.0.0`) and the organization.

When writing or reviewing YAML, check each input against the definition: the key is a name or alias, every required input whose `visibleRule` is true has a value, and every value of a non-editable `pickList` or `radio` input is one of its `options` keys.

When an example, wiki page, or existing YAML doesn't match the definition, fix it while you write the step instead of stopping:

- Rename keys that aren't inputs or aliases, and drop inputs that don't exist in the resolved version.
- Fill in required inputs that the source leaves out, using values from the conversation or repository (for example, the organization a team publishes under).
- Replace a value that isn't an allowed option with the option the context points to, or with the input's `defaultValue` when it's allowed. Omitting the input also gives the default.

Then finish the requested change, such as the edit and commit, and tell the user which values you changed, why, and which ones they should confirm. Don't copy a value the installed definition rejects just because a document uses it. Stop and ask only when a required value can't be found or reasonably defaulted.
