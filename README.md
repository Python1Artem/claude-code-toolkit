# claude-code-toolkit

Small, focused skills and hooks for [Claude Code](https://claude.com/claude-code) — built while working on a real project, kept general-purpose on purpose. Nothing here is tied to any particular codebase.

## What's here

### Skills (`skills/`)

Drop a skill's folder into `~/.claude/skills/` (available in every project) or `.claude/skills/` inside a repo (project-only). Picked up automatically on the next session — no restart command needed, just open a new one.

- **`context-budget`** — planning heuristics for token-expensive steps: redirect noisy command output instead of dumping it into the transcript, delegate unpredictable-output work to a sub-agent with an explicit output budget, batch reconnaissance into one call instead of five round-trips.
- **`pr-description-from-diff`** — drafts a PR title/description straight from `git log`/`git diff` against the merge-base, instead of asking the model to re-explain a change it just made.

### Hooks (`hooks/`)

Shell scripts wired into `~/.claude/settings.json` under `PreToolUse`. Unlike skills (text the model reads and follows), hooks run at the harness level on every matching tool call — they don't degrade as a conversation gets longer.

- **`read-guard.sh`** — denies `Read` on a file over ~1500 lines when `offset`/`limit` weren't given, with a message pointing at `Grep` instead. Whole-file reads on large files are one of the most common silent sources of wasted context.
- **`bash-dedup-warn.sh`** — flags (doesn't block) a read-only command (narrow allowlist: `ls`, `cat`, `grep`, `ps`, `git status/log/diff`, `ss`, `df`, `free`, etc. — no redirects/pipes/subshells) that was already run identically in the last 10 minutes.

  **Known limitation, documented rather than hidden:** `PreToolUse` hooks in this harness can only `allow`/`deny`/`ask` or inject `additionalContext` — they cannot substitute a tool's actual output. So this hook cannot replay a cached result instead of re-running the command; it can only warn that you're about to run the same read-only check again. If a future harness version supports response substitution, this hook is the one to revisit.

## Install

```bash
# skills
cp -r skills/context-budget skills/pr-description-from-diff ~/.claude/skills/

# hooks
cp hooks/*.sh ~/.claude/hooks/
chmod +x ~/.claude/hooks/*.sh
```

Then merge this into `~/.claude/settings.json` (or run the `update-config` skill and describe what you want — it knows the current hook schema for your harness version):

```json
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Read", "hooks": [{ "type": "command", "command": "$HOME/.claude/hooks/read-guard.sh", "timeout": 10 }] },
      { "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.claude/hooks/bash-dedup-warn.sh", "timeout": 10 }] }
    ]
  }
}
```

Run `/hooks` in an open session to reload, or just start a new one.

## Why these two forms

Skills are text the model reads at the *start* of a task and is expected to keep following — useful for planning-stage decisions (batch this, delegate that) that only need to happen once. They degrade as the conversation grows, because there's nothing forcing the model to re-read them before every single tool call.

Hooks run at the harness level on *every* matching call, so they don't degrade — but they can only act on what the tool-call protocol exposes (allow/deny/modify-input/inject-context), not rewrite what already happened. Use skills for judgment calls, hooks for anything that has to hold no matter how long the conversation gets.

## License

MIT — see [LICENSE](LICENSE).
