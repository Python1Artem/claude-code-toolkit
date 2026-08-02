#!/usr/bin/env bash
# PreToolUse hook for Bash.
#
# HONEST LIMITATION: PreToolUse hooks in this harness can only allow/deny/ask
# and (via hookSpecificOutput) inject additionalContext text or modify the
# input before the tool runs. They cannot substitute a cached stdout for the
# real tool result, because the hook fires BEFORE the command executes and
# there is no field that overrides the actual tool_response. So this hook
# does NOT return cached output. It always lets the command run for real,
# and only adds a warning note when the same read-only command (allowlisted
# by prefix) was already run within the last ~10 minutes, so the model can
# decide for itself whether re-running is actually needed.
set -euo pipefail

STATE_DIR="$HOME/.claude/hook-state"
STATE_FILE="$STATE_DIR/bash-cache.json"
WINDOW_SECONDS=600   # 10 minutes
PRUNE_SECONDS=1800   # drop entries older than 30 min so the state file stays small

mkdir -p "$STATE_DIR"
if [ ! -f "$STATE_FILE" ]; then
  printf '{}' > "$STATE_FILE"
fi

input="$(cat)"
command="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null || true)"

if [ -z "$command" ]; then
  exit 0
fi

# trim leading/trailing whitespace
trimmed="$(printf '%s' "$command" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"

# narrow, conservative read-only allowlist by exact prefix.
# deliberately NOT a broad heuristic - extend this list explicitly if needed.
is_readonly=0
case "$trimmed" in
  ls|ls\ *) is_readonly=1 ;;
  cat\ *) is_readonly=1 ;;
  grep\ *) is_readonly=1 ;;
  ps|ps\ *) is_readonly=1 ;;
  "route -n get"*) is_readonly=1 ;;
  ss\ *) is_readonly=1 ;;
  netstat|netstat\ *) is_readonly=1 ;;
  df|df\ *) is_readonly=1 ;;
  free|free\ *) is_readonly=1 ;;
  "git status"|"git status "*) is_readonly=1 ;;
  "git log"|"git log "*) is_readonly=1 ;;
  "git diff"|"git diff "*) is_readonly=1 ;;
esac

if [ "$is_readonly" -eq 0 ]; then
  exit 0
fi

# safety net: never treat commands with output redirection or chaining as
# read-only, even if they start with an allowlisted prefix.
case "$trimmed" in
  *'>'*|*'|'*|*';'*|*'&&'*|*'`'*|*'$('*)
    exit 0
    ;;
esac

now="$(date +%s)"
key_hash="$(printf '%s' "$trimmed" | shasum -a 256 | cut -d' ' -f1)"

last_ts="$(jq -r --arg k "$key_hash" '.[$k].ts // empty' "$STATE_FILE" 2>/dev/null || true)"

output_json=""
if [ -n "$last_ts" ]; then
  diff=$(( now - last_ts ))
  if [ "$diff" -ge 0 ] && [ "$diff" -lt "$WINDOW_SECONDS" ]; then
    mins=$(( diff / 60 ))
    reason="Повтор: эта read-only команда уже выполнялась ${mins} мин. назад (в пределах 10-минутного окна). Свежий вывод ниже, но проверь, нет ли уже нужного результата выше в контексте диалога — повторный запуск может быть избыточным."
    output_json="$(jq -n --arg reason "$reason" \
      '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "allow", permissionDecisionReason: $reason, additionalContext: $reason}}')"
  fi
fi

# record this invocation
tmp="$(mktemp "$STATE_DIR/.bash-cache.XXXXXX")"
jq --arg k "$key_hash" --argjson now "$now" --arg cmd "$trimmed" \
  '.[$k] = {ts: $now, cmd: $cmd}' "$STATE_FILE" > "$tmp" && mv "$tmp" "$STATE_FILE"

# prune stale entries
tmp2="$(mktemp "$STATE_DIR/.bash-cache.XXXXXX")"
jq --argjson now "$now" --argjson cutoff "$PRUNE_SECONDS" \
  'with_entries(select((.value.ts // 0) > ($now - $cutoff)))' "$STATE_FILE" > "$tmp2" && mv "$tmp2" "$STATE_FILE"

if [ -n "$output_json" ]; then
  printf '%s\n' "$output_json"
fi

exit 0
