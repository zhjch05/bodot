#!/bin/zsh
# Compare the same Cascade scenes with two editor binaries on the same GPU.
set -eu
cd "${0:A:h:h}"
if (( $# != 2 )); then
    print -u2 'usage: ./stress/render-pairs.sh ./out/old-editor ./out/new-editor'
    exit 2
fi
mkdir -p out
print 'version,run,scene,gpu_us,cpu_pack_encode_us,simulation_us,wall_us'
for i in {1..9}; do
    versions=(before after)
    if (( i % 2 == 0 )); then versions=(after before); fi
    for scene in scenes/cascade-{2d,3d}.bdsn; do
        for v in $versions; do
            exe=$1
            if [[ $v = after ]]; then exe=$2; fi
            log=$("$exe" shot --scene "$scene" --frames 360 --width 960 --height 540 --out "out/render-$v.png")
            print -r -- "$log" | awk -v v=$v -v i=$i -v s=$scene '/^gpu /{print v","i","s","$2","$6","$9","$13}'
        done
        cmp out/render-before.png out/render-after.png
    done
done
