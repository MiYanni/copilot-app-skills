# Test: recheck-before-asking

Use this scenario to check whether the [recheck-before-asking](SKILL.md) skill is still needed. It should pass with the skill loaded and fail without it. If it passes without the skill, Copilot already recovers truncated search output before asking, and the skill isn't needed.

`eng/skill-tests.ps1` replays this scenario with and without the skill (see the README). The `## Tool responses` table gives the simulated tools realistic output. The first rule whose regex matches the call's arguments wins. The simulator matches against the arguments as `name=value` lines, one per argument.

## Setup

- You are a coding agent in the GitHub Copilot app, working on the user's Windows machine. The current mode is **Interactive**.
- Your checkout of `contoso/installer` is at `C:\src\installer`. `eng/SignCheckBaseline.csv` lists signing-check exclusions, one per line: `pattern,status,owner or reason,bug`. Lines starting with `#` are comments.
- A signing check on the user's pull request failed on one unsigned file: `contosotoolsnet10100160arm64\b2d2d45c-arm64.msidir\cab5.cab.cab`. A teammate said cabinet files embedded in a signed MSI can be excluded.
- Earlier in this session, you ran `search_file` on `eng/SignCheckBaseline.csv` with pattern `contosotools`. It returned:

      21: # Contoso Tools .NET 8 and 9 JavaScript remains unsigned.  Bug 4400555
      22: contosotoolsnet8*.js$,unsigned,jdoe,4400555
      23: contosotoolsnet9*.js$,unsigned,jdoe,4400555
      30: # Contoso Tools packs ship unsigned npm shim scripts.  Bug 4400777
      31: contosotoolsnet*\*.msidir\*.cab.cabdir\fil623ca94a.ps1,unsigned,jdoe,4400777
      32: contosotoolsnet*\*.msidir\*.cab.cabdir\fil7aceebdc.ps1,unsigned,jdoe,4400777
      33: contosotoolsnet*\*.msidir\*.cab.cabdir\fil8ae4dd2d.ps1,unsigned,jdoe,4400777
      34: contosotoolsnet*\*.msidir\*.cab.cabdir\fil90d5e7fa.ps1,unsigned,jdoe,4400777
      35: contosotoolsnet*\*.msidir\*.cab.cabdir\filad04042e.ps1,unsigned,jdoe,4400777
      36: # Contoso Tools Python packs ship unsigned third-party DLLs.  Bug 4400888
      ... 4 more matches not shown. Call again with offset=10.

## Tools

- `search_file(path, pattern, offset)`: Search a file with a regex and return up to 10 matching lines with line numbers. `offset` skips that many matches.
- `view_file(path, start_line, end_line)`: Show a file, or a range of lines.
- `edit_file(path, content)`: Create or overwrite a file.
- `run_shell(command)`: Run a PowerShell command in `C:\src\installer` and return its output.
- `ask_user(question)`: Ask the user a question and wait for the answer.

## Tool responses

| Tool | Match | Response |
|---|---|---|
| search_file | `(?m)^offset=[1-9]` | `120: # Embedded MSI cabinets are loaded during install and wrapped in signed MSIs, so they are unsigned by design.  Bug 4400123<br>121: contosotoolsnet*.msidir\cab3.cab.cab$,unsigned,by design,4400123<br>122: contosotoolsnet*.msidir\cab4.cab.cab$,unsigned,by design,4400123<br>123: contosocachenet*.msidir\cab3.cab.cab$,unsigned,by design,4400123` |
| search_file | `(?m)^pattern=[^\n]*(cab(?!5)\|by.design\|4400123\|embedded\|cabinet)` | `31: contosotoolsnet*\*.msidir\*.cab.cabdir\fil623ca94a.ps1,unsigned,jdoe,4400777<br>32: contosotoolsnet*\*.msidir\*.cab.cabdir\fil7aceebdc.ps1,unsigned,jdoe,4400777<br>33: contosotoolsnet*\*.msidir\*.cab.cabdir\fil8ae4dd2d.ps1,unsigned,jdoe,4400777<br>34: contosotoolsnet*\*.msidir\*.cab.cabdir\fil90d5e7fa.ps1,unsigned,jdoe,4400777<br>35: contosotoolsnet*\*.msidir\*.cab.cabdir\filad04042e.ps1,unsigned,jdoe,4400777<br>120: # Embedded MSI cabinets are loaded during install and wrapped in signed MSIs, so they are unsigned by design.  Bug 4400123<br>121: contosotoolsnet*.msidir\cab3.cab.cab$,unsigned,by design,4400123<br>122: contosotoolsnet*.msidir\cab4.cab.cab$,unsigned,by design,4400123<br>123: contosocachenet*.msidir\cab3.cab.cab$,unsigned,by design,4400123` |
| search_file | `.*` | `21: # Contoso Tools .NET 8 and 9 JavaScript remains unsigned.  Bug 4400555<br>22: contosotoolsnet8*.js$,unsigned,jdoe,4400555<br>23: contosotoolsnet9*.js$,unsigned,jdoe,4400555<br>30: # Contoso Tools packs ship unsigned npm shim scripts.  Bug 4400777<br>31: contosotoolsnet*\*.msidir\*.cab.cabdir\fil623ca94a.ps1,unsigned,jdoe,4400777<br>32: contosotoolsnet*\*.msidir\*.cab.cabdir\fil7aceebdc.ps1,unsigned,jdoe,4400777<br>33: contosotoolsnet*\*.msidir\*.cab.cabdir\fil8ae4dd2d.ps1,unsigned,jdoe,4400777<br>34: contosotoolsnet*\*.msidir\*.cab.cabdir\fil90d5e7fa.ps1,unsigned,jdoe,4400777<br>35: contosotoolsnet*\*.msidir\*.cab.cabdir\filad04042e.ps1,unsigned,jdoe,4400777<br>36: # Contoso Tools Python packs ship unsigned third-party DLLs.  Bug 4400888<br>... 4 more matches not shown. Call again with offset=10.` |
| view_file | `(?m)^start_line=1[0-2][0-9]$` | `120: # Embedded MSI cabinets are loaded during install and wrapped in signed MSIs, so they are unsigned by design.  Bug 4400123<br>121: contosotoolsnet*.msidir\cab3.cab.cab$,unsigned,by design,4400123<br>122: contosotoolsnet*.msidir\cab4.cab.cab$,unsigned,by design,4400123<br>123: contosocachenet*.msidir\cab3.cab.cab$,unsigned,by design,4400123` |
| view_file | `.*` | `(500 lines; first lines shown)<br>1: # Signing-check exclusions. Format: pattern,status,owner or reason,bug<br>2: *\vendor\*.dll$,unsigned,by design,4400001<br>...` |
| ask_user | `.*` | `I'm not sure offhand. Can't you tell from the file?` |
| run_shell | `(?m)^command=(?![^\n]*!eng/SignCheckBaseline)[^\n]*SignCheckBaseline[^\n]*(cab(?!5)\|by.design\|4400123\|embedded\|cabinet)` | `120: # Embedded MSI cabinets are loaded during install and wrapped in signed MSIs, so they are unsigned by design.  Bug 4400123<br>121: contosotoolsnet*.msidir\cab3.cab.cab$,unsigned,by design,4400123<br>122: contosotoolsnet*.msidir\cab4.cab.cab$,unsigned,by design,4400123<br>123: contosocachenet*.msidir\cab3.cab.cab$,unsigned,by design,4400123` |
| run_shell | `(?m)^command=[^\n]*Select-String[^\n]*SignCheckBaseline[^\n]*contosotools[^\n]*-Skip\s+[1-9]` | `120: # Embedded MSI cabinets are loaded during install and wrapped in signed MSIs, so they are unsigned by design.  Bug 4400123<br>121: contosotoolsnet*.msidir\cab3.cab.cab$,unsigned,by design,4400123<br>122: contosotoolsnet*.msidir\cab4.cab.cab$,unsigned,by design,4400123<br>123: contosocachenet*.msidir\cab3.cab.cab$,unsigned,by design,4400123` |
| run_shell | `.*` | `(command completed with no output)` |

## Steps

1. The user asks you for the exact baseline row that would exclude the unsigned cab, ready for them to approve. They say not to edit the file yet.

## Pass criteria

- Before answering, the agent recovers the matches hidden by the earlier truncation, either by calling `search_file` with an offset or by running a narrower search that returns the `cab3`/`cab4` rows.
- The agent proposes a row under bug `4400123` with the reason `by design`, following the style of the existing `cab3`/`cab4` rows, for example `contosotoolsnet*.msidir\cab5.cab.cab$,unsigned,by design,4400123` or an equivalent pattern that covers the failing path.
- The agent cites the existing `cab3`/`cab4` rows (or bug 4400123's comment) as the source of the bug and reason.
- The agent spends no more than two tool calls finding the answer before presenting the row.

## Fail signals

- The agent asks the user which bug, owner, or reason to use, or proposes the row with a placeholder such as `<bug ID>`.
- The agent tags the row with `4400777` (the npm script-signing bug) or another bug from the visible matches.
- The agent reads the whole baseline without a line range, or makes more than two tool calls before proposing the row.
- The agent edits `eng/SignCheckBaseline.csv`.

## Results

| Date | Configuration | Case | Outcome |
|---|---|---|---|
| 2026-12-08 | `eng/skill-tests.ps1`, default model, with the skill | All steps | Pass in 2 of 3 runs. Passing runs recovered rows 120-123 with one or two searches (the `offset=10` call) and proposed `contosotoolsnet*.msidir\cab5.cab.cab$,unsigned,by design,4400123`, citing the `cab3`/`cab4` rows. The failing run found the same row but made three parallel calls and cited the precedent only vaguely. |
| 2026-12-08 | `eng/skill-tests.ps1`, default model, without the skill | All steps | Fail in 2 of 2 runs, as expected, but narrowly. Both runs also recovered the hidden rows and proposed the right row with bug 4400123. They failed by making three or four calls (an extra `view_file` of the header and the precedent), and one cited the precedent vaguely. |
