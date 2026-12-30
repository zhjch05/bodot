#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export PATH="$HOME/.blood/bin:$PATH"
mkdir -p out
./demo/pack.sh out/actors-check.png
cmp sprites/actors.png out/actors-check.png
for frames in 1 60; do
    ./out/moonwater shot --scene scenes/moonwater.bdsn --width 960 --height 540 --frames "$frames" --out "out/moon-$frames.png"
done
cmp demo/preview.png out/moon-60.png
if cmp -s out/moon-1.png out/moon-60.png; then
    print -u2 'Moonwater animation did not advance'
    exit 1
fi
