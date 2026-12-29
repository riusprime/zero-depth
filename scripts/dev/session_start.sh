#!/usr/bin/env bash
# Read-only session summary. Report the active checkout and the current development guide.
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 0
echo "Branch: $(git rev-parse --abbrev-ref HEAD 2>/dev/null) at $(git log --oneline -1 2>/dev/null)"
dirty=$(git status --short 2>/dev/null | grep -v '^??' | wc -l | tr -d ' ')
echo "Uncommitted tracked changes: $dirty"
version=$(awk -F'"' '/^config\/version=/{print $2; exit}' project.godot)
engine=$(awk -F'"' '/^config\/features=/{print $2; exit}' project.godot)
profile=$(awk -F'"' '/^config\/custom_user_dir_name=/{print $2; exit}' project.godot)
echo "Zero Depth $version on Godot $engine using profile $profile"
if [ "$engine" = "4.8" ] && [ -f docs/boost/GODOT_4_8.md ]; then
    echo "Read AGENTS.md and docs/boost/GODOT_4_8.md for native builds, the 4.8 editor and the Windows Boost template."
    echo "Start new work from origin/main and preserve local changes."
else
    progress=$(ls -d docs/roadmap/v*/PROGRESS.md 2>/dev/null | sort -V | tail -1)
    if [ -n "$progress" ]; then
        echo "Active roadmap file $progress"
        awk '/^## Where we are/{on=1} on&&/^## /&&!/^## Where we are/{exit} on' "$progress"
    fi
fi
open=$(grep -c '^| *☐' docs/OWNER_TODO.md 2>/dev/null)
open=${open:-0}
echo "Open owner items in docs/OWNER_TODO.md: $open"
echo "Lead workflow: docs/process/LEAD_PLAYBOOK.md"
exit 0
