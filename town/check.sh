#!/usr/bin/env bash
# Lint, format check, type check and unit tests. Tools come from PATH or $HOME/tools.
set -uo pipefail
cd "$(dirname "$0")"
PATH="$PATH:$HOME/tools/rojo:$HOME/tools/selene:$HOME/tools/stylua:$HOME/tools/luau:$HOME/tools/lsp"
DEFINITIONS="${DEFINITIONS:-$HOME/tools/lsp/globalTypes.d.luau}"
status=0
[ -f roblox.yml ] || selene generate-roblox-std >/dev/null
stylua --check src || status=1
selene src || status=1
SOURCEMAP="$(mktemp)"
rojo sourcemap default.project.json -o "$SOURCEMAP" || status=1
# The new type solver: the old one reports 183 false errors on unions of names
luau-lsp analyze --flag:LuauSolverV2=true --definitions="$DEFINITIONS" --sourcemap="$SOURCEMAP" src || status=1
[ -f tests/run.py ] && { python3 tests/run.py || status=1; }
exit $status
