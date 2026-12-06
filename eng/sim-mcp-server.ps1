<#
.SYNOPSIS
    A minimal MCP server (stdio, newline-delimited JSON-RPC) that exposes simulated tools and records every call.

.DESCRIPTION
    Used by eng/skill-tests.ps1 to give a headless Copilot CLI run the tools a TEST.md scenario describes (for example
    create_session or ask_user) without touching anything real. Each call is appended to -LogFile as one JSON line and
    answered with a simulated result: the response of the tool's first rule whose regex matches the call's arguments, or a
    short generic result.

    -ToolsFile is a JSON array of { "name": "...", "description": "...", "parameters": ["..."],
    "responses": [{ "match": "<regex>", "after": "<regex>", "response": "<text>" }] }. Each rule's regex is matched,
    case-insensitively, against the call's arguments written as one "name=value" line per argument. A rule with "after"
    applies only once an earlier call, written as "tool=<name>" followed by its argument lines, matched that regex.
    {{1}} or {{name}} in a response is replaced by that capture group of the match. A call with "path" and "content"
    arguments (such as edit_file) is remembered, and a later call with only a "path" argument for the same file (such as
    view_file) returns that content instead of a rule's response.
#>
param(
    [Parameter(Mandatory)] [string] $ToolsFile,
    [Parameter(Mandatory)] [string] $LogFile
)

$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false)
$stdin = [IO.StreamReader]::new([Console]::OpenStandardInput(), $utf8)
$stdout = [IO.StreamWriter]::new([Console]::OpenStandardOutput(), $utf8)
$stdout.AutoFlush = $true

$tools = @(Get-Content -Raw $ToolsFile | ConvertFrom-Json)
# A resumed session starts a new server process, so continue numbering from the existing log.
$callCount = if (Test-Path $LogFile) { @(Get-Content $LogFile | Where-Object { $_.Trim() }).Count } else { 0 }

function Get-ArgumentText($arguments) {
    if ($null -eq $arguments) { return '' }
    ($arguments.PSObject.Properties | ForEach-Object {
            $value = if ($_.Value -is [string]) { $_.Value } else { $_.Value | ConvertTo-Json -Depth 20 -Compress }
            "$($_.Name)=$value"
        }) -join "`n"
}

function Get-SimulatedResult($tool, $arguments) {
    # A call that reads a file written earlier (a "path" argument and no "content") returns what was written.
    $names = @($arguments.PSObject.Properties.Name)
    if ($names -contains 'path' -and $names -notcontains 'content') {
        $written = Find-WrittenFile ([string]$arguments.path)
        if ($null -ne $written) { return $written }
    }
    $text = Get-ArgumentText $arguments
    foreach ($rule in @($tool.responses)) {
        if (-not $rule) { continue }
        $match = [regex]::Match($text, [string]$rule.match, 'IgnoreCase, Singleline')
        if (-not $match.Success) { continue }
        if ($rule.after -and -not ($history | Where-Object { [regex]::IsMatch($_, [string]$rule.after, 'IgnoreCase, Singleline') })) { continue }
        # {{1}} or {{name}} in a response is replaced by that group of the match.
        return [regex]::Replace([string]$rule.response, '\{\{(\w+)\}\}', {
                param($token)
                $group = $match.Groups[$token.Groups[1].Value]
                if ($group.Success) { $group.Value } else { $token.Value }
            })
    }
    @{ status = 'ok'; tool = $tool.name; id = "$($tool.name)-$callCount" } | ConvertTo-Json -Compress
}

# Files written by calls with "path" and "content" arguments (such as edit_file), keyed by normalized path.
$writtenFiles = @{}

function Get-NormalizedPath([string] $Path) {
    $Path.Trim().Trim('"', "'").Replace('/', '\').TrimStart('.', '\').ToLowerInvariant()
}

# Matches a relative path against an absolute one by suffix, so .\a\b.cs and C:\repo\a\b.cs are the same file.
function Find-WrittenFile([string] $Path) {
    $query = Get-NormalizedPath $Path
    if (-not $query) { return $null }
    foreach ($key in $writtenFiles.Keys) {
        if ($key -eq $query -or $key.EndsWith("\$query") -or $query.EndsWith("\$key")) { return $writtenFiles[$key] }
    }
    $null
}

function Save-WrittenFile($arguments) {
    $names = @($arguments.PSObject.Properties.Name)
    if ($names -contains 'path' -and $names -contains 'content') {
        $writtenFiles[(Get-NormalizedPath ([string]$arguments.path))] = [string]$arguments.content
    }
}

# Earlier calls as "tool=<name>" plus their argument lines, for rules with an After regex. A resumed session starts a new
# server process, so rebuild it (and the written files) from the log.
$history = [Collections.Generic.List[string]]::new()
if (Test-Path $LogFile) {
    Get-Content $LogFile | Where-Object { $_.Trim() } | ForEach-Object {
        $logged = $_ | ConvertFrom-Json
        $history.Add("tool=$($logged.tool)`n$(Get-ArgumentText $logged.arguments)")
        if ($logged.arguments) { Save-WrittenFile $logged.arguments }
    }
}

function Send-Message($message) {
    $stdout.WriteLine(($message | ConvertTo-Json -Depth 20 -Compress))
}

function Get-ToolDefinition($tool) {
    $properties = [ordered]@{}
    foreach ($parameter in @($tool.parameters)) {
        if ($parameter) { $properties[$parameter] = @{ type = 'string' } }
    }
    [ordered]@{
        name        = $tool.name
        description = $tool.description
        inputSchema = [ordered]@{ type = 'object'; properties = $properties; additionalProperties = $true }
    }
}

while ($null -ne ($line = $stdin.ReadLine())) {
    if (-not $line.Trim()) { continue }
    try { $request = $line | ConvertFrom-Json } catch { continue }
    $hasId = $request.PSObject.Properties.Name -contains 'id'
    switch ($request.method) {
        'initialize' {
            $version = if ($request.params.protocolVersion) { $request.params.protocolVersion } else { '2025-06-18' }
            Send-Message @{ jsonrpc = '2.0'; id = $request.id; result = @{
                    protocolVersion = $version
                    capabilities    = @{ tools = @{ listChanged = $false } }
                    serverInfo      = @{ name = 'skill-test-sim'; version = '1.0.0' }
                } }
        }
        'tools/list' {
            Send-Message @{ jsonrpc = '2.0'; id = $request.id; result = @{ tools = @($tools | ForEach-Object { Get-ToolDefinition $_ }) } }
        }
        'tools/call' {
            $callCount++
            $name = [string]$request.params.name
            $known = $tools | Where-Object { $_.name -eq $name } | Select-Object -First 1
            $text = if ($known) { Get-SimulatedResult $known $request.params.arguments } else { "Unknown tool '$name'." }
            $entry = [ordered]@{ seq = $callCount; time = (Get-Date).ToString('o'); tool = $name; arguments = $request.params.arguments; result = $text }
            Add-Content -Path $LogFile -Value ($entry | ConvertTo-Json -Depth 20 -Compress) -Encoding utf8
            $history.Add("tool=$name`n$(Get-ArgumentText $request.params.arguments)")
            if ($request.params.arguments) { Save-WrittenFile $request.params.arguments }
            if (-not $known) {
                Send-Message @{ jsonrpc = '2.0'; id = $request.id; result = @{ isError = $true; content = @(@{ type = 'text'; text = $text }) } }
                break
            }
            Send-Message @{ jsonrpc = '2.0'; id = $request.id; result = @{ content = @(@{ type = 'text'; text = $text }) } }
        }
        'ping' { Send-Message @{ jsonrpc = '2.0'; id = $request.id; result = @{} } }
        default {
            if ($hasId) {
                Send-Message @{ jsonrpc = '2.0'; id = $request.id; error = @{ code = -32601; message = "Method not found: $($request.method)" } }
            }
        }
    }
}
