#!/usr/bin/env bash
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
APPIMAGE="$HERE/love-11.5-x86_64.AppImage"
ENGINE="$HERE/engine/linux-x86_64"

if [ ! -x "$ENGINE/AppRun" ]; then
    if [ ! -f "$APPIMAGE" ]; then
        echo "Missing engine and $APPIMAGE" >&2
        echo "Restore love-11.5-x86_64.AppImage or LÖVE 11.5." >&2
        exit 1
    fi
    cd "$HERE"
    "$APPIMAGE" --appimage-extract >/dev/null
    mkdir -p "$HERE/engine"
    rm -rf "$ENGINE"
    mv "$HERE/squashfs-root" "$ENGINE"
fi

exec "$ENGINE/AppRun" "$HERE/game"
