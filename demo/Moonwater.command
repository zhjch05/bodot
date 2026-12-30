#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export PATH="$HOME/.blood/bin:$PATH"
mkdir -p out
blood build . -o out/moonwater
exec ./out/moonwater --scene scenes/moonwater.bdsn --play --width 1280 --height 800
