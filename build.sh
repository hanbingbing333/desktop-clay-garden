#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
destination="${1:-$root/dist}"
mkdir -p "$destination"
destination="$(cd "$destination" && pwd)"
scratch="$(mktemp -d "$destination/.build.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT

app="$scratch/陶土桌面花园.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$root/Info.plist" "$contents/"
cp "$root"/Assets/* "$contents/Resources/"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
flags=(-O)
arches=(arm64 x86_64)
if [[ "${CONFIGURATION:-Release}" == "Debug" ]]; then
    flags=(-Onone -g -D DEBUG)
    arches=("$(uname -m)")
fi

for arch in "${arches[@]}"; do
    xcrun --sdk macosx swiftc -swift-version 5 -sdk "$sdk" \
        -module-cache-path "$scratch/modules" -target "$arch-apple-macosx13.0" \
        "${flags[@]}" "$root"/Sources/*.swift -o "$scratch/UnifiedClayGarden-$arch"
done

xcrun lipo -create "$scratch"/UnifiedClayGarden-* -output "$contents/MacOS/UnifiedClayGarden"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

final="$destination/陶土桌面花园.app"
if [[ -e "$final" ]]; then
    mv "$final" "$scratch/previous.app"
fi
if ! mv "$app" "$final"; then
    if [[ -e "$scratch/previous.app" ]]; then mv "$scratch/previous.app" "$final"; fi
    exit 1
fi
printf '%s\n' "$final"
