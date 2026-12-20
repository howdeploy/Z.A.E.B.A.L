#!/usr/bin/env bash
# Z.A.E.B.A.L. uninstaller — removes hooks, plugin, skill and core.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.zaebal"
KIMI_HOME="${KIMI_CODE_HOME:-$HOME/.kimi-code}"
case "$(uname -s)" in
  Darwin) PLATFORM=macos ;;
  Linux) PLATFORM=linux ;;
  *) echo "error: use the native uninstaller for this OS" >&2; exit 1 ;;
esac
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_CONFIG_HOME="${CODEX_HOME:-$HOME/.codex}"

remove_json_hook() {
  [ -f "$1" ] || return 0
  python3 "$SRC/scripts/install_codex_hook.py" --platform "$PLATFORM" \
    --config "$1" --host "$2" --dest "$DEST" --remove
}

failed=0
remove_json_hook "$CLAUDE_HOME/settings.json" claude || failed=1
remove_json_hook "$CODEX_CONFIG_HOME/hooks.json" codex || failed=1

KIMI_CFG="$KIMI_HOME/config.toml"
if [ -f "$KIMI_CFG" ] && grep -q ">>> Z.A.E.B.A.L. hook" "$KIMI_CFG"; then
  python3 - "$KIMI_CFG" <<'PYEOF'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
text = re.sub(
    r"\n?# >>> Z\.A\.E\.B\.A\.L\. hook.*?# <<< Z\.A\.E\.B\.A\.L\. hook <<<\n?",
    "\n", text, flags=re.DOTALL,
)
path.write_text(text, encoding="utf-8")
PYEOF
  echo "[kimi]      hooks removed"
fi

if [ -f "$HOME/.config/opencode/plugins/zaebal.ts" ]; then
  rm -f "$HOME/.config/opencode/plugins/zaebal.ts" && echo "[opencode]  plugin removed"
fi
if [ -d "$HOME/.agents/skills/zaebal" ]; then
  rm -rf "$HOME/.agents/skills/zaebal" && echo "[skill]     removed from ~/.agents/skills"
fi
if [ -d "$CLAUDE_HOME/skills/zaebal" ]; then
  rm -rf "$CLAUDE_HOME/skills/zaebal" && echo "[skill]     removed from Claude Code"
fi
if [ -d "$HOME/.kimi/skills/zaebal" ]; then
  rm -rf "$HOME/.kimi/skills/zaebal" && echo "[skill]     removed from ~/.kimi/skills"
fi

if [ -f "$DEST/config.json" ]; then
  cp "$DEST/config.json" "$HOME/zaebal-config.backup.json"
  echo "[core]      user config backed up to ~/zaebal-config.backup.json"
fi
if [ -e "$DEST" ]; then
  rm -rf "$DEST" && echo "[core]      $DEST removed"
fi

echo
if [ "$failed" -ne 0 ]; then
  echo "Some hooks could not be removed. Check the configuration errors above." >&2
  exit 1
fi
echo "Z.A.E.B.A.L. uninstalled."
