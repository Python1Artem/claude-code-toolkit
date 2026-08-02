#!/usr/bin/env bash
# PreToolUse hook for Read.
# Blocks whole-file reads of large files when offset/limit are not used,
# to avoid burning context on files where Grep or a windowed Read would do.
set -euo pipefail

input="$(cat)"

has_offset="$(printf '%s' "$input" | jq -r 'if (.tool_input.offset != null) then "1" else "" end' 2>/dev/null || true)"
has_limit="$(printf '%s' "$input" | jq -r 'if (.tool_input.limit != null) then "1" else "" end' 2>/dev/null || true)"

# offset/limit present -> caller is already reading a slice, allow.
if [ -n "$has_offset" ] || [ -n "$has_limit" ]; then
  exit 0
fi

file_path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null || true)"

# no file_path, or file doesn't exist / isn't a regular file -> let Read handle it.
if [ -z "$file_path" ] || [ ! -f "$file_path" ]; then
  exit 0
fi

lines="$(wc -l < "$file_path" 2>/dev/null | tr -d ' ')"
if [ -z "$lines" ]; then
  exit 0
fi

threshold=1500

if [ "$lines" -gt "$threshold" ]; then
  reason="Файл большой (${lines} строк) — используй Grep для поиска или Read с offset/limit."
  jq -n --arg reason "$reason" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
fi

exit 0
