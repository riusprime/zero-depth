#!/usr/bin/env bash
# Build the native library if needed, then register it with the editor.
# ZD_NATIVE_PREBUILT=1 uses a previously built debug library and descriptor.
# Usage: bash scripts/native/ensure.sh [debug|release|all]
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT"
mkdir -p build

case "$(uname -s)" in
MINGW* | MSYS* | CYGWIN*) LIB="native/bin/zd_native.windows.template_debug.x86_64.dll" ;;
Darwin) LIB="native/bin/zd_native.macos.template_debug.$(uname -m).dylib" ;;
*) LIB="native/bin/zd_native.linux.template_debug.x86_64.so" ;;
esac

if [[ "${ZD_NATIVE_PREBUILT:-}" == 1 ]]; then
	[[ -f "$LIB" && -f native/zd_native.gdextension ]] || {
		echo "native: ZD_NATIVE_PREBUILT=1 but $LIB or native/zd_native.gdextension is missing" >&2
		exit 1
	}
else
	bash scripts/native/build.sh "${1:-debug}" > build/native_build.log 2>&1 || {
		tail -20 build/native_build.log >&2
		echo "native: the library did not build (build/native_build.log; native/README.md lists what it needs)" >&2
		exit 1
	}
fi

bash scripts/native/import.sh build/import.log
