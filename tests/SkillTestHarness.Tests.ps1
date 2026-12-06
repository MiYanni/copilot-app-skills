#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Offline tests of eng/skill-tests.ps1: no network, no gh, and no Copilot CLI.

BeforeAll {
    . "$PSScriptRoot/../eng/skill-tests.ps1"

    function New-TestMarkdown {
        @'
# Test: sample

Intro text.

## Setup

- You coordinate things in **Autopilot** mode.

## Tools

- `create_session(repository, name, prompt)`: Create a child session.
- `ask_user(question)`: Ask the user.
- `list_sessions()`: List sessions.

## Steps

1. The user asks for feature A.
2. The user asks for feature B,
   which continues on this line.

## Pass criteria

- Each request gets its own session.

## Fail signals

- Asking for permission.

```markdown
## Steps
1. A fenced heading that must be ignored.
```

## Results

| Date | Outcome |
'@
    }
}

Describe 'Get-SkillTest' {
    It 'finds only skills that have both SKILL.md and TEST.md, filtered by name' {
        $root = Join-Path $TestDrive 'skills'
        foreach ($name in 'alpha', 'beta', 'gamma') { New-Item -ItemType Directory -Path (Join-Path $root $name) | Out-Null }
        foreach ($file in 'alpha/SKILL.md', 'alpha/TEST.md', 'beta/SKILL.md', 'gamma/TEST.md', 'gamma/SKILL.md') {
            Set-Content -Path (Join-Path $root $file) -Value 'x'
        }

        (Get-SkillTest -SkillsRoot $root).Name | Should -Be @('alpha', 'gamma')
        (Get-SkillTest -SkillsRoot $root -Name 'gamma').Name | Should -Be 'gamma'
    }

    It 'includes the repository skills that have a TEST.md' {
        (Get-SkillTest).Name | Should -Contain 'child-session-delegation'
    }
}

Describe 'Read-SkillScenario' {
    BeforeAll {
        $file = Join-Path $TestDrive 'TEST.md'
        Set-Content -Path $file -Value (New-TestMarkdown)
        $scenario = Read-SkillScenario $file
    }

    It 'reads the numbered steps, joining continuation lines' {
        $scenario.Steps | Should -Be @('The user asks for feature A.', "The user asks for feature B,`nwhich continues on this line.")
    }

    It 'reads the tools with their parameters' {
        $scenario.Tools.name | Should -Be @('create_session', 'ask_user', 'list_sessions')
        $scenario.Tools[0].parameters | Should -Be @('repository', 'name', 'prompt')
        $scenario.Tools[2].parameters | Should -HaveCount 0
    }

    It 'ignores headings inside fenced code blocks and stops at the next section' {
        $scenario.FailSignals | Should -Match 'Asking for permission'
        $scenario.FailSignals | Should -Not -Match 'Date'
        $scenario.PassCriteria | Should -Be '- Each request gets its own session.'
    }

    It 'detects Autopilot from the setup' {
        $scenario.Autopilot | Should -BeTrue
    }

    It 'rejects a TEST.md without pass criteria' {
        $bad = Join-Path $TestDrive 'bad.md'
        Set-Content -Path $bad -Value "## Setup`n`nx`n`n## Steps`n`n1. y"
        { Read-SkillScenario $bad } | Should -Throw '*Pass criteria*'
    }

    It 'reads every repository TEST.md' {
        foreach ($test in Get-SkillTest) {
            $parsed = Read-SkillScenario $test.TestFile
            $parsed.Steps.Count | Should -BeGreaterThan 0
        }
    }
}

Describe 'Prompts' {
    BeforeAll {
        $file = Join-Path $TestDrive 'TEST.md'
        Set-Content -Path $file -Value (New-TestMarkdown)
        $scenario = Read-SkillScenario $file
    }

    It 'never shows the pass criteria or fail signals to the run' {
        $first = New-ActorPrompt $scenario 0
        $first | Should -Match 'Autopilot'
        $first | Should -Match 'feature A'
        $first | Should -Not -Match 'its own session'
        $first | Should -Not -Match 'Asking for permission'
        New-ActorPrompt $scenario 1 | Should -BeLike '## Event 2*feature B*'
    }

    It 'gives the judge the criteria and the record' {
        $turns = @(
            [pscustomobject]@{ Calls = @([ordered]@{ tool = 'create_session'; arguments = @{ repository = 'a' } }); Reply = 'Started.' }
            [pscustomobject]@{ Calls = @(); Reply = 'Done.' }
        )
        $prompt = New-JudgePrompt $scenario $turns
        $prompt | Should -Match 'Each request gets its own session'
        $prompt | Should -Match '"tool":"create_session"'
        $prompt | Should -Match '\(no tool calls\)'
        $prompt | Should -Not -Match '(?i)with the skill|without the skill'
    }
}

Describe 'Tool responses' {
    It 'parses rules, skipping the header and separator and unescaping cells' {
        $table = @'
| Tool | Match | Response |
|---|---|---|
| `run_shell` | `curl.*(a\|b)` | first line<br>second \| line |
| run_shell | .* | `(no output)` |
| run_shell | x | `y.*` | z |
'@
        $rules = ConvertFrom-ToolResponseTable $table
        $rules | Should -HaveCount 3
        $rules[0].tool | Should -Be 'run_shell'
        $rules[0].match | Should -Be 'curl.*(a|b)'
        $rules[0].after | Should -BeNullOrEmpty
        $rules[0].response | Should -Be "first line`nsecond | line"
        $rules[1].response | Should -Be '(no output)'
        $rules[2].after | Should -Be 'y.*'
        $rules[2].response | Should -Be 'z'
    }

    It 'rejects a rule for a tool that the scenario does not list' {
        $file = Join-Path $TestDrive 'TEST.md'
        Set-Content -Path $file -Value "## Setup`n`nx`n`n## Tools`n`n- ``a(x)``: A.`n`n## Tool responses`n`n| Tool | Match | Response |`n|---|---|---|`n| b | .* | y |`n`n## Steps`n`n1. s`n`n## Pass criteria`n`n- p"
        { Read-SkillScenario $file } | Should -Throw "*'b'*"
    }

    It 'are answered by the simulated MCP server, first match wins, and logged with the result' {
        $tools = Join-Path $TestDrive 'tools.json'
        $log = Join-Path $TestDrive 'calls.jsonl'
        ConvertTo-Json -Depth 5 -InputObject @(
            [ordered]@{ name = 'run_shell'; description = 'Run'; parameters = @('command'); responses = @(
                    [ordered]@{ match = 'command=dotnet restore.*--configfile'; response = 'Restored.' }
                    [ordered]@{ match = 'command=dotnet restore'; after = 'tool=run_shell\ncommand=git status'; response = 'error after status' }
                    [ordered]@{ match = 'command=dotnet restore'; response = 'error NU1301' }
                    [ordered]@{ match = 'command=echo (?<word>\w+)'; response = 'said {{word}} and {{9}}' }
                ) }
        ) | Set-Content -Path $tools
        $requests = @(
            '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}'
            '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"dotnet restore --configfile C:\\t\\n.config"}}}'
            '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"DOTNET RESTORE"}}}'
            '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"git status"}}}'
            '{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"dotnet restore"}}}'
            '{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"echo hello"}}}'
        )
        $responses = @($requests | pwsh -NoProfile -NonInteractive -File "$PSScriptRoot/../eng/sim-mcp-server.ps1" -ToolsFile $tools -LogFile $log | ForEach-Object { $_ | ConvertFrom-Json })
        $texts = $responses | Where-Object { $_.id -ge 2 } | Sort-Object id | ForEach-Object { $_.result.content[0].text }
        $texts[0] | Should -Be 'Restored.'
        $texts[1] | Should -Be 'error NU1301'
        $texts[2] | Should -Match '"status":"ok"'
        $texts[3] | Should -Be 'error after status'
        $texts[4] | Should -Be 'said hello and {{9}}'
        (Read-CallLog $log).result | Should -Be $texts

        # A resumed session starts a new server, which rebuilds the history from the log.
        $resumed = '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"run_shell","arguments":{"command":"dotnet restore"}}}' |
            pwsh -NoProfile -NonInteractive -File "$PSScriptRoot/../eng/sim-mcp-server.ps1" -ToolsFile $tools -LogFile $log | ConvertFrom-Json
        $resumed.result.content[0].text | Should -Be 'error after status'
    }

    It 'returns the content of a file written earlier, also after a resume' {
        $tools = Join-Path $TestDrive 'files.json'
        $log = Join-Path $TestDrive 'files.jsonl'
        ConvertTo-Json -Depth 5 -InputObject @(
            [ordered]@{ name = 'edit_file'; description = 'Write'; parameters = @('path', 'content'); responses = @([ordered]@{ match = '.*'; response = 'Saved.' }) }
            [ordered]@{ name = 'view_file'; description = 'Read'; parameters = @('path'); responses = @([ordered]@{ match = '.*'; response = '(no such file)' }) }
        ) | Set-Content -Path $tools
        $server = "$PSScriptRoot/../eng/sim-mcp-server.ps1"
        $requests = @(
            '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"edit_file","arguments":{"path":"C:\\src\\app\\tool\\Program.cs","content":"class P {}"}}}'
            '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"view_file","arguments":{"path":".\\tool/Program.cs"}}}'
            '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"view_file","arguments":{"path":"tool\\Other.cs"}}}'
        )
        $texts = @($requests | pwsh -NoProfile -NonInteractive -File $server -ToolsFile $tools -LogFile $log | ForEach-Object { $_ | ConvertFrom-Json } | Sort-Object id | ForEach-Object { $_.result.content[0].text })
        $texts | Should -Be @('Saved.', 'class P {}', '(no such file)')
        $resumed = '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"view_file","arguments":{"path":"TOOL\\program.cs"}}}' |
            pwsh -NoProfile -NonInteractive -File $server -ToolsFile $tools -LogFile $log | ConvertFrom-Json
        $resumed.result.content[0].text | Should -Be 'class P {}'
    }
}

Describe 'Repository coverage' {
    It 'every skill has a TEST.md scenario' {
        $missing = Get-ChildItem -Path $Script:SkillsRoot -Directory | Where-Object {
            (Test-Path (Join-Path $_.FullName 'SKILL.md')) -and -not (Test-Path (Join-Path $_.FullName 'TEST.md'))
        }
        $missing.Name | Should -BeNullOrEmpty -Because 'every .copilot/skills/<name>/SKILL.md needs a TEST.md next to it (see AGENTS.md)'
    }
}

Describe 'ConvertFrom-Verdict' {
    It 'parses the last fenced json block' {
        $text = "Thinking...`n``````json`n{""verdict"":""fail""}`n```````nFinal:`n``````json`n{""verdict"":""pass"",""criteria"":[{""criterion"":""c"",""met"":true,""evidence"":""e""}],""failSignals"":[],""summary"":""ok""}`n``````"
        $verdict = ConvertFrom-Verdict $text
        $verdict.Verdict | Should -Be 'PASS'
        $verdict.Criteria[0].criterion | Should -Be 'c'
        $verdict.Summary | Should -Be 'ok'
    }

    It 'parses a bare JSON object' {
        (ConvertFrom-Verdict 'Result: {"verdict":"FAIL","summary":"no"}').Verdict | Should -Be 'FAIL'
    }

    It 'rejects output without a valid verdict' {
        { ConvertFrom-Verdict '```json
{"verdict":"MAYBE"}
```' } | Should -Throw
        { ConvertFrom-Verdict 'no json here' } | Should -Throw
        { ConvertFrom-Verdict '' } | Should -Throw
    }
}

Describe 'Get-SkillTestOutcome' {
    BeforeAll {
        function New-Run([string] $Verdict) {
            [pscustomobject]@{ Verdict = $(if ($Verdict) { [pscustomobject]@{ Verdict = $Verdict } }) }
        }
    }

    It 'is <Expected> when with is <With> and without is <Without>' -ForEach @(
        @{ With = 'PASS'; Without = 'FAIL'; Expected = 'Expected' }
        @{ With = 'FAIL'; Without = 'FAIL'; Expected = 'Fix' }
        @{ With = 'PASS'; Without = 'PASS'; Expected = 'Obsolete' }
        @{ With = 'FAIL'; Without = 'PASS'; Expected = 'Obsolete' }
        @{ With = ''; Without = 'FAIL'; Expected = 'Error' }
    ) {
        Get-SkillTestOutcome (New-Run $With) (New-Run $Without) | Should -Be $Expected
    }

    It 'handles a single variant' {
        Get-SkillTestOutcome $null (New-Run 'PASS') | Should -Be 'Obsolete'
        Get-SkillTestOutcome (New-Run 'PASS') $null | Should -Be 'Expected'
    }
}

Describe 'Failure messages' {
    It 'carries the <Outcome> prompt between the markers, then SKILL and RESULTS_FILE' -ForEach @(
        @{ Outcome = 'Obsolete'; Expected = '*RemoveSkill*' }
        @{ Outcome = 'Fix'; Expected = '*fix SKILL.md*' }
    ) {
        $message = New-FailureMessage ([pscustomobject]@{ Skill = 'demo'; Outcome = $Outcome; ResultsFile = 'C:\r.md' })
        $lines = $message -split "`n"
        $start = [array]::IndexOf($lines, '===== BEGIN SKILL TEST AUTOFIX PROMPT =====')
        $end = [array]::IndexOf($lines, '===== END SKILL TEST AUTOFIX PROMPT =====')
        $start | Should -BeGreaterThan 0
        $end | Should -BeGreaterThan $start
        ($lines[($start + 1)..($end - 1)] -join "`n") | Should -BeLike $Expected
        $lines[$end + 1] | Should -Be 'SKILL: demo'
        $lines[$end + 2] | Should -Be 'RESULTS_FILE: C:\r.md'
    }

    It 'has no prompt when the runs errored' {
        New-FailureMessage ([pscustomobject]@{ Skill = 'demo'; Outcome = 'Error'; ResultsFile = 'r.md' }) | Should -Not -Match 'BEGIN SKILL TEST'
    }
}

Describe 'Find-SkillPr' {
    BeforeAll {
        $prs = @(
            [pscustomobject]@{ number = 7; title = '[skill-obsolete] demo-extra: Remove the skill'; body = ''; labels = @() }
            [pscustomobject]@{ number = 9; title = '[skill-fix] demo: Fix the skill'; body = ''; labels = @() }
            [pscustomobject]@{ number = 11; title = 'Remove an old skill'; body = "x`n<!-- copilot-app-skills:skill-obsolete:demo -->"; labels = @() }
            [pscustomobject]@{ number = 12; title = 'Retire demo'; body = ''; labels = @([pscustomobject]@{ name = 'skill-obsolete' }) }
            [pscustomobject]@{ number = 13; title = 'Retire other'; body = ''; labels = @([pscustomobject]@{ name = 'skill-obsolete' }) }
        )
    }

    It 'matches by title prefix, hidden marker, or label with the skill name, and ignores other skills and kinds' {
        (Find-SkillPr $prs 'Obsolete' 'demo').number | Should -Be 11
        (Find-SkillPr $prs[3] 'Obsolete' 'demo').number | Should -Be 12
        (Find-SkillPr $prs 'Fix' 'demo').number | Should -Be 9
        (Find-SkillPr $prs 'Obsolete' 'demo-extra').number | Should -Be 7
        Find-SkillPr $prs 'Fix' 'other' | Should -BeNullOrEmpty
    }

    It 'returns nothing for an empty list' {
        Find-SkillPr $null 'Fix' 'demo' | Should -BeNullOrEmpty
    }
}

Describe 'Results comments' {
    It 'tags the comment with a per-user marker inside attribution and a collapsed block' {
        $body = New-ResultsCommentBody 'MiYanni' "| a |`n" ([datetime]'2026-12-04T10:00:00')
        $lines = $body -split "`n"
        $lines[0] | Should -Be "$([char]::ConvertFromUtf32(0x1F916))Copilot$([char]::ConvertFromUtf32(0x1F916))"
        $lines[1] | Should -Be '<!-- copilot-app-skills:skill-test-results:miyanni -->'
        $body | Should -Match '<details>[\s\S]*\| a \|[\s\S]*</details>'
        $body | Should -Match 'Generated by an AI agent'
    }

    It 'finds only the signed-in user''s own comment' {
        $comments = @(
            [pscustomobject]@{ id = 1; body = '<!-- copilot-app-skills:skill-test-results:someone -->' }
            [pscustomobject]@{ id = 2; body = (New-ResultsCommentBody 'MiYanni' 'x') }
        )
        (Find-OwnResultsComment $comments 'miyanni').id | Should -Be 2
        Find-OwnResultsComment $comments 'nobody' | Should -BeNullOrEmpty
    }
}

Describe 'New-PrBody' {
    It 'has attribution, the hidden marker, the reason, and the results for <Kind>' -ForEach @(
        @{ Kind = 'Obsolete'; Reason = '*passed **without***' }
        @{ Kind = 'Fix'; Reason = '*failed **with***' }
    ) {
        $body = New-PrBody $Kind 'demo' 'RESULTS'
        $lines = $body -split "`n"
        $lines[0] | Should -BeLike '*Copilot*'
        $lines[1] | Should -Be "<!-- copilot-app-skills:skill-$($Kind.ToLowerInvariant()):demo -->"
        $body | Should -BeLike $Reason
        $body | Should -Match '<details>[\s\S]*RESULTS[\s\S]*</details>'
        # The PR found again by its own body.
        (Find-SkillPr @([pscustomobject]@{ number = 1; title = 'x'; body = $body; labels = @() }) $Kind 'demo').number | Should -Be 1
    }
}

Describe 'Remove-SkillFromReadme' {
    It 'removes only the paragraph that starts with a link to the skill and keeps line endings' {
        $readme = "# Title`r`n`r`n[alpha](a/SKILL.md) does A.`r`n`r`n[alpha-two](b/SKILL.md) does B.`r`n`r`nSee [alpha](a/SKILL.md) too."
        Remove-SkillFromReadme $readme 'alpha' | Should -Be "# Title`r`n`r`n[alpha-two](b/SKILL.md) does B.`r`n`r`nSee [alpha](a/SKILL.md) too."
    }
}
