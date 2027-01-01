#!/bin/sh
# Screenshots of every screen into tools/preview/shots (or the folder given): ./tools/preview/all.sh [out]
out=${1:-tools/preview/shots}
mkdir -p "$out"
for s in "$@"; do :; done
for screen in ${SCREENS:-alert:group alert:denied alert:invite alert:sense stack tooltip report page:home page:list page:loot page:alerts page:sharing page:look}; do
  node tools/preview/shot.js "$screen" "$out/$(echo "$screen" | tr ':@' '__').png" || exit 1
done
