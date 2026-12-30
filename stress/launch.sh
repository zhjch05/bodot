#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export PATH="$HOME/.blood/bin:$PATH"
mkdir -p out
if [[ "$1" == 3d ]]; then
    blood build games/cascade3d -o out/cascade3d
    exec ./out/cascade3d --watch
fi
blood build . -o out/cascade
exec ./out/cascade --watch --scene "scenes/cascade-$1.bdsn"
