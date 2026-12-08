---
name: issue-pr-labeling
description: Use whenever creating a GitHub issue or pull request on the user's behalf, in any repository and through any tool (app issue/PR tools, GitHub CLI, MCP, or API). Discover the repository's own labels and labeling conventions, choose the existing labels that apply from evidence, avoid labels that gate merges, trigger automation, or belong to maintainers, then apply and verify them.
---

# Label new issues and pull requests

Repositories route, triage, and prioritize work by label. An unlabeled item is easy to miss, and a wrong label can block a merge or start automation. When you create an issue or pull request for the user, choose labels the way an experienced contributor to **that** repository would. Base the choice on the repository's own labels, documentation, automation, and history, not on label names that are common elsewhere.

## 1. Check that you can label

Run `gh api repos/<owner>/<repo> --jq .permissions`. Labeling needs `triage` or higher. Without it, GitHub silently drops labels on creation. In that case, don't attempt to label. Include the labels you would have chosen in your reply to the user, not in the item body.

## 2. Discover the repository's labels and conventions

Collect this evidence before you choose. Each check is cheap; skip any that doesn't exist.

- **Label catalog:** `gh label list --repo <owner>/<repo> --limit 1000 --json name,description`. You may apply only labels from this list. Never create labels.
- **Written conventions:** `CONTRIBUTING.md`, `AGENTS.md`, `docs/` or `documentation/` pages about labels or triage, and `.github/` README files.
- **Automatic labels:** issue templates (`labels:` in `.github/ISSUE_TEMPLATE/*`) and path-based labelers (`.github/labeler.yml`). Also check bots and policies, such as `.github/policies/*.yml`, `.github/workflows/*` that add labels, and labelers that predict area labels. Labels that automation adds are applied for you. Path-to-label rules, like a labeler config or `CODEOWNERS` areas, are strong evidence for which area labels fit.
- **Label side effects:** search `.github/` for each candidate label name. Look for workflows, rulesets, and agent orchestrators that block merges, assign work, or start runs when a label is present.
- **History:** look at how candidate labels are actually used. For example, run `gh search issues --repo <owner>/<repo> --label "<label>" --sort updated --limit 5` and check how recent the items are. Also look at the labels on recent, similar merged PRs (`gh pr list --state merged --search "<keywords>"`), or on PRs that touched the same paths. Prefer the label the repository still uses over a near-duplicate that has gone stale.
- **Repository prediction tools:** if a labeling or prediction tool for the repository is available (for example, a model-backed label predictor), treat its output as one signal. Check its suggestions against the catalog and history.

## 3. Choose labels

- **Classify the item** by its area or component, its type (bug, feature, docs, infrastructure, test), and its platform or product, but only for dimensions the repository actually labels.
- **Follow label families.** Many repositories group labels by a shared prefix (`Area-`, `area/`, `type:`, `kind/`, `os-`). Usually apply one label from each family that applies, and match the exact casing.
- **Require evidence for every label.** The evidence can be the item's content, its changed paths, a documented rule, or consistent history. When two labels fit equally, prefer the more specific one that's still in use. When nothing fits confidently, leave that dimension unlabeled rather than guess. Triage exists for that.
- **Don't apply process or gate labels** unless the user explicitly asks or the repository's docs tell authors to apply them. This covers labels such as:
  - Merge and branch gates (`DO NOT MERGE`, lockdown, `blocked`)
  - Approval and servicing decisions (`approved`, `Servicing-approved`, `backport`)
  - Triage state (`untriaged`, `needs-triage`, `needs-more-info`)
  - Priority, severity, and cost
  - Contributor-invitation labels (`help wanted`, `good first issue`)
  - Labels that hand work to bots or agents (for example, a queue label an orchestrator picks up)
  - Breaking-change or release-note labels that need a maintainer's decision
- **Don't remove labels** that templates, bots, or other people added. Leave triage-state labels to the automation that manages them.

## 4. Apply and verify

- Pass labels at creation when the tool supports them (`gh issue create --label`, `gh pr create --label`, or the issue tool's `labels` parameter). Automation that reacts to new items then sees the labels. If the tool can't set labels at creation, as with some PR tools, apply them right after with `gh issue edit` or `gh pr edit --add-label`.
- Read the labels back (`gh issue view` or `gh pr view --json labels`). Report a label that failed to apply rather than retrying with a different one.
- In your reply, list each label you applied with a short reason. Also list any labels you considered but rejected, if that helps the user.
