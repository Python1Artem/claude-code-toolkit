---
name: pr-description-from-diff
description: "Generate a pull request title and description directly from git history and diff — no need to re-explain to the model what was already done. TRIGGERS: user asks to write/draft a PR description, open a PR, or is about to run `gh pr create` without a description ready. NOT for writing commit messages (those come from staged changes, not branch history) and NOT a substitute for reading the actual diff when the change is subtle — this speeds up drafting, it doesn't replace understanding the change."
---

# PR description from diff

The commits and diff already say what changed — don't ask the user to summarize it again, and don't guess from memory of the conversation. Derive it from git.

## 1. Gather source material (one batched call, not five)

```
git log --oneline <base>..HEAD
git diff <base>...HEAD --stat
```

If the stat shows a small, reviewable change, also pull the full diff. If it's large (many files or a big line count), work from `--stat` plus targeted `git diff <base>...HEAD -- <path>` on the files that matter — don't dump a huge diff into context to summarize it back down to three bullets.

## 2. Draft using the base branch, not just HEAD

Compare against the actual merge-base, not just "the last commit's message" — a branch with 8 commits usually has 2-3 that matter to a reviewer and several that were fixups. Read the *cumulative* diff, not each commit in isolation.

## 3. Structure

```markdown
## Summary
- <1-3 bullets, the "why", not a file-by-file changelog>

## Test plan
- [ ] <concrete, checkable step — not "tested manually">
```

Keep the summary about intent and user-facing effect. The diff itself is the changelog; don't restate it line by line.

## 4. Don't fabricate a test plan

If there's no test coverage for the change and no way to verify it locally from context available, say so directly ("no automated coverage for this path — manual verification needed: ...") rather than inventing checklist items that sound plausible but weren't actually run.
