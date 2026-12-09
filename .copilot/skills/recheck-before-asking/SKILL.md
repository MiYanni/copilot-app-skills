---
name: recheck-before-asking
description: Use right before asking the user for a fact, such as an ID, bug number, owner, name, version, path, or which existing entry to follow, or before telling them to look something up themselves. If an earlier search or listing relevant to the question was capped or truncated (Select-Object -First, head, $top, head_limit, partial view ranges, "N more not shown", paging), first recover the hidden part with one narrow call. Bounded to at most two tool calls; then ask, saying what was checked.
---

# Recheck before asking

Asking the user for something you could have read yourself costs them a round trip. The usual cause isn't missing access but output you capped yourself, for example a search that found 40 matches when you printed 30.

## When this applies

Only at these moments:

- You're about to ask the user for a fact: an ID, bug number, owner, name, version, path, or which existing entry to follow or reuse.
- You're about to tell the user to find something that a search you already ran was meant to answer, such as "tell me the bug ID" or "check which owner to use."
- You're about to report something as unconfirmed when a search you already ran could have confirmed it.

Questions only the user can answer don't count: preferences, approvals, authorization to act, or facts outside anything you searched. Ask those directly.

## The check

1. Look back at the searches and listings related to the question. Was any of them cut short? It was if you capped it (`Select-Object -First`, `head`, `$top`, `head_limit`, `-m`, a `view_range`), or if the tool said so ("truncated", "showing 30 of 42", "N more matches", a next page or continuation token).
2. If so, recover the hidden part with one narrow call instead of an uncapped dump. Either:
   - Rerun the same search, filtered to what the answer would look like (an identifier, path fragment, or field), without a cap.
   - Fetch only what was cut: the remaining range, the next page, or the next `offset`.
3. For "which existing entry should I follow or reuse" questions, look for entries that nearly match your case, with the same component, file type, or container. Their values, such as a bug number, owner, label, or pattern style, are usually the answer.
4. If you find the answer, use it, say where it came from, and continue. If the next action still needs approval, present the concrete action with the value filled in, not an open question.
5. If one or two calls don't turn it up, ask the user and briefly say what you checked so they don't repeat it.

## Budget

This is a last check, not a new investigation. Spend at most two tool calls on it. Keep capping output as usual. Don't remove caps up front or reread whole files. Revisit truncated output only when you're about to ask.

## Example

Asked to exclude an unsigned `…-arm64.msidir\cab5.cab.cab` from a signing baseline, the agent searched the baseline for `cab.cab|emscripten`, printed the first 30 of about 40 matches, and asked the user which bug ID to use. The hidden matches included near-identical rows: `msemscriptensdknet*.msidir\cab3.cab.cab$,unsigned,by design,3023563`, and the same for `cab4`. One uncapped search for `msemscriptensdk.*cab\d*\.cab\.cab` would have shown both the bug and the row pattern to follow.
