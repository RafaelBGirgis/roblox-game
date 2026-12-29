#!/bin/sh
# Pictures of planning in a cavern: the real screens and brush over the real cavern, seen by the real camera. From the town
# folder:  sh tests/preview/cavernview.sh [folder] [name...]     names as in cavernview.luau; without any, all of them
# Needs what cityview.sh needs.
set -e
out=${1:-/tmp/cavern}
[ $# -gt 0 ] && shift
export PATH="$PATH:$HOME/tools/lune"
export THREE_DIR="${THREE_DIR:-$HOME/tools/three/node_modules/three}" NODE_PATH="${NODE_PATH:-$(npm root -g)}"
STROKES=1 lune run tests/preview/cavern.luau "$out"
lune run tests/preview/cavernview.luau "$out" "$@"
views=$(node -p "JSON.parse(require('fs').readFileSync('$out/ui.json')).map((s) => s.name).join(' ')")
node tests/preview/cavern.mjs "$out" "$out/p" $views
node tests/preview/ui.mjs "$out/ui.json" "$out"
