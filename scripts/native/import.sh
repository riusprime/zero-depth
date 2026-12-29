#!/usr/bin/env bash
# Register the built extension before the first editor scan, then verify every import pass.
# Usage: bash scripts/native/import.sh [build/import.log | --prepare]
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT"

EXT=native/zd_native.gdextension
LIST=.godot/extension_list.cfg
ENTRY="res://$EXT"
[[ -f "$EXT" ]] || { echo "native: missing $EXT. Run bash scripts/native/build.sh all first." >&2; exit 1; }

# On a fresh checkout the editor can crash on exit if it first discovers the
# library during the scan. Load it at startup instead. Godot owns existing lists.
fresh=0
if [[ ! -e "$LIST" ]]; then
	mkdir -p .godot
	(set -o noclobber; printf '%s\n' "$ENTRY" > "$LIST")
	fresh=1
elif ! grep -Fq "$ENTRY" "$LIST"; then
	fresh=1
fi
if [[ "${1:-}" == --prepare ]]; then
	exit 0
fi

LOG="${1:-build/import.log}"
EDITOR_BIN="${GODOT:-${GODOT_CONSOLE:-godot}}"
mkdir -p "$(dirname "$LOG")"

import_project() {
	local log="$1" status
	"$EDITOR_BIN" --headless --path . --editor --import --quit > "$log" 2>&1 || {
		status=$?
		tail -20 "$log" >&2
		echo "native: editor import failed with exit $status. See $log." >&2
		return "$status"
	}
	# Some script and resource errors leave the process exit code at zero.
	if ! awk '
		{ gsub(/\033\[[0-9;]*[mK]/, "") }
		/^[[:space:]]*(ERROR|SCRIPT ERROR):/ { if (++errors <= 10) print }
		END { exit (errors > 0) }
	' "$log" >&2; then
		echo "native: editor import reported errors. See $log." >&2
		return 1
	fi
}

if [[ "$fresh" == 1 ]]; then
	import_project "${LOG%.log}_1.log"
fi
import_project "$LOG"
grep -Fq "$ENTRY" "$LIST" || { echo "native: $EXT is missing from $LIST. See $LOG." >&2; exit 1; }
