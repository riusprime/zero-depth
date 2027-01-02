#!/bin/bash
# Finder launcher for macOS. Prefer the project-local editor when available.
set -eu
cd "$(dirname "$0")/.."
editor="$PWD/build/macos/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$editor" ]]; then
	editor=/Applications/Godot.app/Contents/MacOS/Godot
fi
if [[ ! -f "native/bin/zd_native.macos.template_debug.$(uname -m).dylib" || ! -f native/zd_native.gdextension ]]; then
	echo "Build the Mac extension first. See native/README.md." >&2
	exit 1
fi
exec "${GODOT:-$editor}" --path "$PWD" "$@"
