#!/usr/bin/env bash

cd "$(dirname "$0")"

APPIMAGE=./love-11.5-x86_64.AppImage

if [ -x ./squashfs-root/AppRun ]; then
    exec ./squashfs-root/AppRun ./game
fi

if "$APPIMAGE" ./game 2>/dev/null; then
    exit 0
fi

"$APPIMAGE" --appimage-extract >/dev/null
exec ./squashfs-root/AppRun ./game
