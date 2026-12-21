---
name: no-guessed-names
description: Use whenever you refer to a person by a human name (in chat, PR or issue descriptions, comments, review replies, commit messages, documents, or messages to other sessions) and you only know their username, login, handle, alias, or email address, such as a GitHub login like `lbussell`, an Azure DevOps alias, or a git author email. Get the name from their profile or another authoritative source instead of deriving it from the handle; if no name is available, refer to them by their handle.
---

# No guessed names

A handle rarely tells you what someone is called. `lbussell` could be Logan, Luke, Lisa, or someone who goes by their middle name. Calling a coworker by the wrong name in a reply or a summary is embarrassing for the user, and the real name is usually one lookup away.

## When this applies

Whenever you're about to write a person's first name, full name, or nickname, and your only evidence is an identifier: a GitHub or Azure DevOps login, an email address or alias, initials, or a bot-style account name. This includes greetings and thanks ("Thanks, Luke"), attributions ("Luke Bussell (@lbussell) asks..."), and summaries of who did what. It also applies when the user asks who someone is: look the name up yourself instead of answering with only the handle or telling the user to check the profile.

It doesn't apply to names you already have from an authoritative source (below), or to names the user gave you.

## The rule

Never derive a name from an identifier. Don't expand an initial (`lbussell` to "Luke Bussell"), split or capitalize a handle (`jbeck` to "J. Beck"), or turn an email alias into a name. Don't infer pronouns from a name or handle either; use the person's name, their handle, or "they".

Instead, get the name from one of these:

- **GitHub:** `gh api users/<login> --jq .name`. Add `--hostname <host>` for GitHub Enterprise. In GraphQL, request `author { login ... on User { name } }`. `gh pr view --json reviews,comments` returns only logins, so it isn't enough on its own.
- **Azure DevOps:** the `displayName` that API responses already include (for example `createdBy.displayName` or `reviewers[].displayName`).
- **Git:** the author or committer name the person configured, from `git log --format='%an'`.
- **The person's own words:** a signature or self-introduction they wrote, or what the user told you.

Look each person up once per session and reuse the result. Look up several people in one call or in parallel.

## Using what you find

- Use the name as written in the profile, including its spelling, script, and order.
- Shorten it to a first name only when it's clear which part that is. Otherwise use the full name.
- If the profile has no name, the lookup fails, or you can't access it, refer to the person by their handle (for example `@dkim-ms`). Don't fill in a guess. If the user asked for names, say which people didn't have one.
- If you already wrote a guessed name somewhere, correct it where you wrote it (for example, edit the comment) and tell the user.

## Example

A coworker with the login `lbussell` reviewed a pull request. The review data has only the login.

- Wrong: "Luke Bussell (@lbussell) asks to revert the AGENTS.md change." The first name is a guess.
- Right: run `gh api users/lbussell --jq .name`, which returns `Logan Bussell`, then write "Logan Bussell (@lbussell) asks to revert the AGENTS.md change." Or write "@lbussell asks to revert the AGENTS.md change" when a name isn't needed.
