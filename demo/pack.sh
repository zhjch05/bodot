#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export PATH="$HOME/.blood/bin:$PATH"
mkdir -p out
blood build . -o out/moonwater >&2
frames=()
for crop in 3,18,10,12 19,18,10,12 35,18,10,12 51,18,10,12 \
            0,32,16,16 16,32,16,16 32,32,16,16 48,32,16,16 \
            4,50,8,14 20,50,8,14 36,50,8,14 52,50,8,14; do
    frames+=("sprites/moonwater.png#$crop")
done
exec ./out/moonwater pack "${1:-sprites/actors.png}" 68 "${frames[@]}"
