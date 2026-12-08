#!/usr/bin/env bash
# Installs mcpctx by symlinking it from this folder, so a change here is live at once.
set -eo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="${PREFIX:-$HOME/.local/bin}"
comp="${ZSH_COMPLETION_DIR:-$HOME/.zsh/completions}"
cfg="${MCPCTX_DIR:-$HOME/.claude/mcp}"

chmod +x "$here/mcpctx"
mkdir -p "$bin" "$comp"
ln -sf "$here/mcpctx" "$bin/mcpctx"
ln -sf "$here/completions/_mcpctx" "$comp/_mcpctx"

mkdir -p "$cfg" && chmod 700 "$cfg"
[[ -f "$cfg/.gitignore" ]] || printf '*\n!*/\n!mcp.json\n!.gitignore\n' > "$cfg/.gitignore"   # track only mcp.json and .gitignore

echo "Installed: $bin/mcpctx -> $here/mcpctx"
echo "Config dir: $cfg"
command -v jq  >/dev/null || echo "MISSING: jq   (brew install jq)"
command -v fzf >/dev/null || echo "optional: fzf (brew install fzf) for a fuzzy picker (a numbered menu works without it)"
case ":$PATH:" in *":$bin:"*) ;; *) echo "Add to ~/.zshrc:  export PATH=\"$bin:\$PATH\"";; esac
grep -q "$comp" "$HOME/.zshrc" 2>/dev/null || \
  echo "Add to ~/.zshrc (before compinit / oh-my-zsh source):  fpath=($comp \$fpath)"
echo "Next: mcpctx init <tool> <env>"
