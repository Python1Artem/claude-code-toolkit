---
name: context-budget
description: "Planning heuristics for token-expensive steps — long builds, deployments, chains of SSH/remote commands, or log analysis. Read BEFORE the first noisy operation of that kind. NOT for single code edits or short lookups. TRIGGERS: starting a build/compile spanning multiple targets, a multi-step SSH session, parsing large logs, or any task where command output volume is unpredictable."
---

# Context budget

Three rules. Apply before running the command, not after reading a wall of output.

## 1. Redirect noisy output, read the tail

Never run a verbose command directly into the transcript. Redirect to a scratch file and read only the summary:

```
<cmd> > "$SCRATCH/step.log" 2>&1; tail -30 "$SCRATCH/step.log"
```

On failure, `grep -nE 'error|Error|FAILED|panic'` the log file — don't blindly rerun the command hoping for a shorter failure.

See `references/quiet-flags.md` for the flag to reach for per tool family (only load it when you hit an unfamiliar one — don't read it preemptively).

## 2. Delegate when any of these is true

- Output volume is unpredictable (recursive scans, remote system inventory, dependency trees).
- The step will likely take more than ~3 trial-and-error iterations to get right.
- It's reconnaissance on a remote machine you don't already have a live picture of.

When delegating, the subagent prompt MUST include an explicit output budget, e.g.:

> Return at most 15 lines: verdict + key facts. Do not paste raw logs — leave them in files and give me the paths.

Without that line, the subagent just returns the same wall of text one level removed — no savings.

## 3. Batch reconnaissance into one call

Prefer:

```
{ systemctl is-active svc; ss -tlnp; df -h /; free -m; } 2>&1
```

over five separate round-trips to the same host — every extra round-trip is another tool result sitting in context permanently.

## Out of scope (needs hooks, not a skill)

Reading whole files where a targeted `grep`/`offset` would do, and de-duplicating repeated identical read-only checks, are per-call decisions this text can't reliably enforce as the conversation grows — those need `PreToolUse` hooks (see `../../hooks/`), not a skill instruction.
