#!/usr/bin/env bash
# Z.A.E.B.A.L. installer — wires profanity-triggered self-audit hooks into
# Claude Code, Codex CLI, Kimi CLI and OpenCode (whichever are present).
# Idempotent and upgrade-safe: existing zaebal hook entries are replaced.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.zaebal"
KIMI_HOME="${KIMI_CODE_HOME:-$HOME/.kimi-code}"

if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 not found in PATH" >&2
  exit 1
fi

# 1. Core (user config ~/.zaebal/config.json is preserved)
case "$(uname -s)" in
  Darwin) PLATFORM=macos ;;
  Linux) PLATFORM=linux ;;
  *) echo "error: use the native installer for this OS" >&2; exit 1 ;;
esac
mkdir -p "$DEST/core"
cp -R "$SRC/core/." "$DEST/core/"
echo "[core]      installed to $DEST/core"

# 2. Use the same ownership checks and atomic JSON writes as native setup.
wire_json_hook() {
  python3 "$SRC/scripts/install_codex_hook.py" --platform "$PLATFORM" \
    --config "$1" --host "$2" --dest "$DEST" --portable-command
}

backup() {  # $1 = config file about to be modified
  if [ -f "$1" ]; then
    cp "$1" "$1.bak"
    echo "[backup]    $1 -> $1.bak"
  fi
}

failed=0
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_CONFIG_HOME="${CODEX_HOME:-$HOME/.codex}"
if [ -d "$CLAUDE_HOME" ]; then
  if wire_json_hook "$CLAUDE_HOME/settings.json" claude; then
    echo "[claude]    hooks wired into $CLAUDE_HOME/settings.json"
  else
    failed=1
  fi
fi

if [ -d "$CODEX_CONFIG_HOME" ]; then
  if wire_json_hook "$CODEX_CONFIG_HOME/hooks.json" codex; then
    echo "[codex]     hooks wired into $CODEX_CONFIG_HOME/hooks.json"
  else
    failed=1
  fi
fi

if [ -n "${KIMI_CODE_HOME:-}" ]; then
  mkdir -p "$KIMI_HOME"
fi
if [ -d "$KIMI_HOME" ]; then
  KIMI_CFG="$KIMI_HOME/config.toml"
  touch "$KIMI_CFG"
  backup "$KIMI_CFG"
  if grep -q ">>> Z.A.E.B.A.L. hook" "$KIMI_CFG"; then
    # replace old block (upgrade path)
    python3 - "$KIMI_CFG" <<'PYEOF'
import pathlib, re, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
text = re.sub(
    r"\n?# >>> Z\.A\.E\.B\.A\.L\. hook.*?# <<< Z\.A\.E\.B\.A\.L\. hook <<<\n?",
    "\n", text, flags=re.DOTALL)
path.write_text(text, encoding="utf-8")
PYEOF
  fi
  printf '\n' >> "$KIMI_CFG"
  cat "$SRC/adapters/kimi-cli/hooks-snippet.toml" >> "$KIMI_CFG"
  echo "[kimi]      hooks wired into $KIMI_CFG"
fi

if [ -d "$HOME/.config/opencode" ]; then
  mkdir -p "$HOME/.config/opencode/plugins"
  cp "$SRC/adapters/opencode/zaebal.ts" "$HOME/.config/opencode/plugins/zaebal.ts"
  echo "[opencode]  plugin installed to ~/.config/opencode/plugins/zaebal.ts"
fi

# 3. Skill (shared agents-skills path + Claude's native skills dir)
mkdir -p "$HOME/.agents/skills"
rm -rf "$HOME/.agents/skills/zaebal"
cp -r "$SRC/skills/zaebal" "$HOME/.agents/skills/zaebal"
echo "[skill]     installed to ~/.agents/skills/zaebal"
if [ -d "$KIMI_HOME" ]; then
  mkdir -p "$HOME/.kimi/skills"
  rm -rf "$HOME/.kimi/skills/zaebal"
  cp -r "$SRC/skills/zaebal" "$HOME/.kimi/skills/zaebal"
  echo "[skill]     installed to ~/.kimi/skills/zaebal"
fi

echo
if [ "$failed" -ne 0 ]; then
  echo "Z.A.E.B.A.L.: one or more hook registrations failed; see errors above." >&2
  exit "$failed"
fi
echo "Z.A.E.B.A.L. installed. Restart your agent sessions to pick up the hooks."
echo "Verify with:  echo '{\"session_id\":\"test\",\"prompt\":\"ты меня заебал\"}' | python3 ~/.zaebal/core/zaebal.py --host kimi"
