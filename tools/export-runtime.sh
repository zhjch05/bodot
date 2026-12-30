#!/bin/sh
# Export the local Blood packages used by a game. Never overwrite a previous SDK.
set -eu
if [ "$#" -ne 1 ]; then
    echo "usage: $0 DESTINATION" >&2
    exit 2
fi
src=$(cd "$(dirname "$0")/.." && pwd)
dest=$1
mkdir -p "$(dirname "$dest")"
mkdir "$dest"
cp "$src/LICENSE" "$dest/LICENSE"
for package in ecs parts gltf rigid engine game pad dialog render editor; do
    mkdir "$dest/$package"
    for file in "$src/$package/"*.blood; do
        case "$file" in *_tests.blood|*_spec.blood|*/tests.blood) continue ;; esac
        cp "$file" "$dest/$package/"
    done
done
