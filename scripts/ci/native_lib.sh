#!/usr/bin/env bash
# Build the native library and verify that the editor imports it without errors.
# Usage: bash scripts/ci/native_lib.sh [debug|release|all]
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT"
mkdir -p build

if ! bash scripts/native/build.sh "${1:-debug}" 2>&1 | tee build/native_build.log; then
	echo "native_lib: the native library did not build (build/native_build.log, native/README.md)" >&2
	exit 1
fi
bash scripts/native/import.sh build/native_import.log
echo "native_lib: built, and Godot loads it without errors"
