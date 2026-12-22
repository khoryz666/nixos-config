---
name: commit
description: >-
  Small, single-purpose commits with one-line Conventional Commit messages,
  gated on project checks; also apply review feedback one item at a time. Use
  for commits, splitting changes, history edits, or "apply the review".
---

# commit

- One commit, one concern. Plan boundaries first, commit after each change.
- One line, `feat|fix|refactor|docs|test|build|ci|chore(scope): imperative`,
  lower case, no full stop, no body. Describe the change, not the process.
- No AI co-author or trailer unless required.
- Run the project's checks with `&&` before every commit. Never commit red.
- Never push, tag or merge unless asked.

## Review feedback

Number every item and triage it as apply, defer, decide or no change. Apply one
at a time, each fixed, checked and committed alone. Measure claimed gains
before and after with the same command and keep only real ones.

Report three lists: applied (with hashes), deferred (with where), rejected
(with why).

## Splitting a change

`git add -p` may be unavailable. Stage hunks by number.

```bash
python3 <skill>/scripts/hunks.py [PATH...]                 # numbered hunks
python3 <skill>/scripts/hunks.py --stage 2 5 [-- PATH...]
git diff --cached && git commit -m "fix(x): ..."
```

Relist after each stage, numbers shift. Add untracked files whole. A hunk mixing
concerns means reset and replay one concern at a time.

Finish with `git log --oneline`.
