#!/bin/sh
# Pictures of the city view: the real screens over the real town, seen by the real camera. From the town folder:
#   sh tests/preview/cityview.sh [folder] [name...]     names as in cityview.luau; without any, all of them
# Needs lune, THREE_DIR (an installed three package), playwright in NODE_PATH, and for the game's own letters
# FONTS, a folder with fredoka.woff2 and nunito.woff2.
set -e
out=${1:-/tmp/cv}
[ $# -gt 0 ] && shift
export PATH="$PATH:$HOME/tools/lune"
export THREE_DIR="${THREE_DIR:-$HOME/tools/three/node_modules/three}" NODE_PATH="${NODE_PATH:-$(npm root -g)}"
mkdir -p "$out/work"
lune run tests/preview/cityview.luau "$out" "$@"
lune run tests/preview/land.luau "$out/work" city
views=$(node -p "Object.keys(JSON.parse(require('fs').readFileSync('$out/work/shots.json'))).map((name) => 'city_' + name).join(' ')")
node tests/preview/land.mjs "$out/work" --big $views
node tests/preview/ui.mjs "$out/work/ui.json" "$out"
