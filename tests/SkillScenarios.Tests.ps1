#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Runs every .copilot/skills/*/TEST.md scenario twice, in parallel: with the skill (expected to pass) and without it
# (expected to fail). Slow and uses AI credits, so it only runs with SKILL_TESTS_RUN=1 (and has the SkillScenario tag).
# SKILL_TESTS_SKILL=<name>[,<name>] limits it to some skills. When it fails, the message carries a prompt for an AI agent
# to act on (see AGENTS.md).

BeforeDiscovery {
    . "$PSScriptRoot/../eng/skill-tests.ps1"
    $filter = if ($env:SKILL_TESTS_SKILL) { $env:SKILL_TESTS_SKILL -split ',' | ForEach-Object { $_.Trim() } }
    $skills = @(Get-SkillTest -Name $filter | ForEach-Object { @{ Name = $_.Name } })
    $enabled = $env:SKILL_TESTS_RUN -eq '1'
}

Describe 'Skill scenario <Name>' -Tag 'SkillScenario' -ForEach $skills {
    BeforeAll {
        . "$PSScriptRoot/../eng/skill-tests.ps1"
        if ($env:SKILL_TESTS_RUN -eq '1') {
            $result = Invoke-SkillTest (Get-SkillTest -Name $Name)
            Write-Host "$Name`: $($result.Outcome). Results: $($result.ResultsFile)"
        }
    }

    It 'passes with the skill' -Skip:(-not $enabled) {
        if (-not $result.With.Verdict) { throw (New-FailureMessage $result) }
        if ($result.With.Verdict.Verdict -ne 'PASS') {
            if ($result.Outcome -eq 'Obsolete') {
                throw "The scenario failed with the skill but passed without it, so the skill is treated as obsolete; see the without-skill test. Results: $($result.ResultsFile)"
            }
            throw (New-FailureMessage $result)
        }
    }

    It 'fails without the skill' -Skip:(-not $enabled) {
        if (-not $result.Without.Verdict) { throw (New-FailureMessage $result) }
        if ($result.Without.Verdict.Verdict -ne 'FAIL') { throw (New-FailureMessage $result) }
    }
}
