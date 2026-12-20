#!/usr/bin/env bash
# Verify Reconinstall's registry still matches npm reality:
# official packages exist, platform-package specs still pack.
# Run weekly in CI; a failure means upstream changed packaging and
# bin/recon's registry needs an update before users hit it.
set -uo pipefail
FAIL=0
check() { # check <label> <npm-spec>
  if npm view "$2" version >/dev/null 2>&1; then
    echo "ok   $1 ($2@$(npm view "$2" version 2>/dev/null))"
  else
    echo "FAIL $1 — npm view $2 failed"; FAIL=1
  fi
}
pack_check() { # pack_check <label> <spec>
  local tmp; tmp="$(mktemp -d)"
  if (cd "$tmp" && npm pack --dry-run --loglevel=error "$2" >/dev/null 2>&1); then
    echo "ok   $1 packs ($2)"
  else
    echo "FAIL $1 — npm pack $2 failed"; FAIL=1
  fi
  rm -rf "$tmp"
}

check "claude official"  "@anthropic-ai/claude-code"
check "codex official"   "@openai/codex"
check "gemini official"  "@google/gemini-cli"
check "qwen official"    "@qwen-code/qwen-code"

CLAUDE_VER="$(npm view @anthropic-ai/claude-code version 2>/dev/null)"
CODEX_VER="$(npm view @openai/codex version 2>/dev/null)"
[ -n "$CLAUDE_VER" ] && pack_check "claude platform" \
  "@anthropic-ai/claude-code-linux-arm64@$CLAUDE_VER"
[ -n "$CODEX_VER" ] && pack_check "codex platform" \
  "@openai/codex-linux-arm64@npm:@openai/codex@$CODEX_VER-linux-arm64"

# Engines floors the registry assumes.
for spec in "@google/gemini-cli" "@qwen-code/qwen-code" "@anthropic-ai/claude-code"; do
  echo "info $spec engines: $(npm view "$spec" engines --json 2>/dev/null | tr -d '\n ')"
done

[ "$FAIL" = 0 ] && echo "upstream registry OK" || echo "upstream drift detected"
exit "$FAIL"
