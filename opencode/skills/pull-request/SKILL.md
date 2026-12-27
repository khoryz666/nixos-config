---
name: pull-request
description: >-
  Draft and open pull requests a maintainer can check quickly: one branch per
  problem, steps to reproduce, before and after, scope and gain. Use for "open a
  PR", "draft the PR", "PR body" or turning a list of fixes into PRs.
---

# pull-request

Words follow the `write` skill, commits the `commit` skill. Opening a PR speaks
for the user in public. Draft first, and open only when they say so.

## Before

- Read the project's `CONTRIBUTING.md`, PR template and recent merged PRs. Their
  rules win over this skill.
- Search open and closed issues and PRs for the same problem.
- Only problems you have seen happen. Reproduce each on the unchanged main
  branch. Drop, and list for the user, what you could not reproduce.
- One problem, one branch from the newest main, the smallest change that fixes
  it. No tidying on the side. Add a test that fails without the fix.

## Body

Title: what is better now, in one line, in the style of the project.

```markdown
## Problem
What the user of the app sees, then the cause in two or three sentences.

## How to reproduce
1. Numbered steps from a known start, with exact values.

| | Correct | Before | After |
|---|---|---|---|

## Screenshots
Before and after of the same screen, side by side. Only when it can be seen.

## Scope of change
- Which part does what now. What stays the same, such as data formats.

## Gain
- What gets better for whom.

## Test
The new test and the command that runs it.

## Merge note
Only when it overlaps another PR: which, and how to join them.
```

A stranger must be able to follow the steps without asking. Try them once more
from the written text, not from memory.

## Pictures

Take them with `playwright-screenshot` or `android-screenshot`, on made-up data.
`gh` cannot upload pictures to a PR. Either the user drags them into the body on
the website, or, where a browser tool is available and they agree, do that for
them. Never commit pictures to the project just to link them.

## Open

- Push the branch to the user's fork, or to the project when they can write to
  it. `gh pr create --draft` when anything is still unsure.
- Look at the page afterwards: pictures load, tables hold, the diff holds only
  this fix, CI is green.
- Several at once: open the surest first. Give the user a table of number, title,
  state and what each still needs from them.
