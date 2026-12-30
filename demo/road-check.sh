#!/bin/zsh
# Replay exact game ticks and compare visual overrides on the same Metal device.
set -eu
cd "${0:A:h:h}"
exe=${1:-./out/bodot}
mkdir -p out
dir=$(mktemp -d out/replay.XXXXXX)
trap 'rm -rf "$dir"' EXIT
print '1 w down\n24 space down\n25 space up\n90 w up' > "$dir/input"
for id in moonwater roll; do
    scene=scenes/$id.bdsn
    cp "$scene" "$dir/source"
    "$exe" check --scene "$scene"
    "$exe" check-play --scene "$scene"
    shot=("$exe" shot --scene "$scene" --width 960 --height 540)
    "$shot[@]" --ticks 120,0,24 --input "$dir/input" --out "$dir/run"
    "$shot[@]" --ticks 120 --input "$dir/input" --out "$dir/end.png"
    cmp "$dir/end.png" "$dir/run.120.png"
    cmp "$dir/end.png.txt" "$dir/run.120.png.txt"
    ! cmp -s "$dir/run.0.png" "$dir/end.png" || exit 1
    for change in '#99999 transform.scale=1' '#1 wrong.field=8' '#1 transform.position=(bad)' '#1 material.roughness=8'; do
        if "$shot[@]" --set "$change" --out "$dir/bad.png"; then exit 1; fi
        [[ ! -e "$dir/bad.png" ]]
    done
    if [[ $id == moonwater ]]; then
        "$shot[@]" --frames 24 --out "$dir/base.png"
        "$shot[@]" --frames 24 --set '@juniper atlas.fps=6' --set '@juniper atlas.fps=8' --out "$dir/alt.png"
        "$shot[@]" --frames 24 --out "$dir/repeat.png"
        cmp "$dir/base.png" "$dir/repeat.png"
        ! cmp -s "$dir/base.png" "$dir/alt.png" || exit 1
    fi
    cmp "$scene" "$dir/source"
done
print 'scene 2 Bad\nentity bad "Bad" atlas.file="sprites/actors.png" atlas.rects="900,900,8,8"' >"$dir/bad.bdsn"
if "$exe" check --scene "$dir/bad.bdsn" >"$dir/report"; then exit 1; fi
grep 'error #0 atlas.file' "$dir/report"
"$exe" check-reload
