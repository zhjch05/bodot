#!/bin/zsh
# Pass a previously built bench executable to alternate old and new runs.
set -eu
cd "${0:A:h:h}"
export PATH="$HOME/.blood/bin:$PATH"
baseline=""
if [[ -n "${1:-}" && $1 != --rapier ]]; then baseline=$1; shift; fi
if [[ $# -gt 1 || ( $# -eq 1 && $1 != --rapier ) ]]; then
    print -u2 'usage: ./stress/measure.sh [baseline] [--rapier]'
    exit 2
fi
mkdir -p out
blood build bench -o out/cascade-bench >&2
if [[ "${1:-}" = --rapier ]]; then
    cargo build --manifest-path stress/rapier/Cargo.toml --release --locked --target-dir out/rapier >&2
fi
print 'version,run,scene,ticks,p50_ns,p95_ns,mean_ns,awake,contacts,events'
for i in {1..5}; do
    versions=(after)
    if [[ -n "$baseline" ]]; then
        if (( i % 2 )); then versions=(before after); else versions=(after before); fi
    fi
    if [[ "${1:-}" = --rapier ]]; then
        if (( i % 2 )); then versions+=(rapier); else versions=(rapier $versions); fi
    fi
    for scene in scenes/cascade-{2d,3d}.bdsn; do
        for version in $versions; do
            exe=./out/cascade-bench
            if [[ $version = before ]]; then exe="$baseline"; fi
            if [[ $version = rapier ]]; then exe=./out/rapier/release/cascade-reference; fi
            print -n "$version,$i,"
            "$exe" --physics "$scene"
        done
    done
done
