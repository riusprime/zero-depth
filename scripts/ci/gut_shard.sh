#!/usr/bin/env bash
# Runs one shard of the GUT suite, so GitHub can run the suite as parallel jobs (owner, 2026-10-13: the full run
# "takes a lot of time"; CLAUDE.md "Testing before a push"). Every test_*.gd under tests/ belongs to exactly one
# shard; `--check` proves it.
# Usage: bash scripts/ci/gut_shard.sh pr | <shard> | --check | --matrix
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT"
EDITOR_BIN="${GODOT:-${GODOT_CONSOLE:-godot}}"
export LC_ALL=C
SHARDS=(sim_a sim_b sim_c sim_d sim_e sim_f sim_g sim_h sim_i sim_j e2e_a e2e_b presentation rest)

# The workflow consumes this same list after --check proves exact coverage.
if [[ "${1:-}" == "--matrix" ]]; then
	printf '["%s"' "${SHARDS[0]}"
	printf ',"%s"' "${SHARDS[@]:1}"
	printf ']\n'
	exit 0
fi

# Group by PR #14 timings. The boss rhythm soak by itself took 53 minutes at 1,000 seeds.
sim_files() {
	find tests/unit/sim -maxdepth 1 -name "test_$1.gd"
}

files_of() {
	case "$1" in
	# A subset of the manual shards, never an additional entry in SHARDS.
	pr)
		printf '%s\n' \
			tests/arch/test_sim_purity.gd \
			tests/unit/app/test_native_core.gd \
			tests/unit/app/test_region_save_compatibility.gd \
			tests/unit/application/test_input_latch.gd \
			tests/unit/application/test_refused_saves.gd \
			tests/unit/application/test_run_saves.gd \
			tests/unit/sim/test_damage.gd \
			tests/unit/sim/test_rng_stream.gd \
			tests/integration/test_floor_lifecycle.gd
		;;
	sim_a) sim_files '[ab]*' | grep -v '/test_boss_beats.gd$'; sim_files 'core_theft' ;;
	sim_b) sim_files 'boss_beats' ;;
	sim_c) sim_files '[cd]*' | grep -Ev '/test_(curses|core_theft|collectibles)\.gd$' ;;
	sim_d) sim_files 'e*' ;;
	sim_e) sim_files '[f-k]*' ;;
	sim_f) sim_files '[l-p]*' | grep -v '/test_lockdowns.gd$' ;;
	sim_g) sim_files '[q-s]*' | grep -Ev '/test_(special_room_rules|shrines)\.gd$' ;;
	sim_h) sim_files 'special_room_rules'; sim_files 'shrines' ;;
	sim_i) sim_files '[t-z]*'; sim_files 'collectibles' ;;
	sim_j) sim_files 'lockdowns'; sim_files 'curses' ;;
	e2e_a) find tests/e2e -name 'test_e2e_[a-g]*.gd' ;;
	e2e_b) find tests/e2e -name 'test_*.gd' ! -name 'test_e2e_[a-g]*.gd' ;;
	presentation) find tests/unit/presentation -name 'test_*.gd' ;;
	rest)
		find tests -name 'test_*.gd' ! -path 'tests/unit/sim/*' ! -path 'tests/e2e/*' \
			! -path 'tests/unit/presentation/*'
		;;
	*)
		echo "gut_shard: unknown shard '$1' (${SHARDS[*]})" >&2
		exit 2
		;;
	esac | sort | sed 's|^|res://|'
}

if [[ "${1:-}" == "--check" ]]; then
	all="$(find tests -name 'test_*.gd' | sort | sed 's|^|res://|')"
	listed="$(for s in "${SHARDS[@]}"; do files_of "$s"; done | sort)"
	if [[ "$all" != "$listed" ]]; then
		echo "gut_shard: the shards don't cover every test file exactly once:" >&2
		diff <(echo "$all") <(echo "$listed") >&2 || true
		exit 1
	fi
	echo "gut_shard: ok ($(echo "$all" | wc -l) test files in ${#SHARDS[@]} shards)"
	exit 0
fi

SHARD="${1:?usage: gut_shard.sh <shard>|--check}"
LIST="$(files_of "$SHARD" | paste -sd, -)"
[[ -n "$LIST" ]] || {
	echo "gut_shard: shard '$SHARD' has no test files" >&2
	exit 1
}
mkdir -p build
# The sim runs only in the native library: built and registered first (CI restores it: ZD_NATIVE_PREBUILT=1)
if [[ "${ZD_NATIVE_PREBUILT:-}" != 1 ]]; then
	bash scripts/native/ensure.sh debug
fi
set +e
"$EDITOR_BIN" --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gtest="$LIST" \
	-gjunit_xml_file="build/gut_$SHARD.xml" -gexit 2>&1 | tee "build/gut_$SHARD.log"
GUT_EXIT=${PIPESTATUS[0]}
set -e
[[ $GUT_EXIT -eq 0 ]] || {
	echo "gut_shard: GUT exited $GUT_EXIT" >&2
	exit "$GUT_EXIT"
}
if [[ "$SHARD" == pr ]]; then
	# Check actual file headers as well as the summary. A skipped file must not
	# silently turn the remaining tests green, even when the suite grows.
	sed -E 's/\x1B\[[0-9;]*[mK]//g; s/\r$//' build/gut_pr.log \
		| awk '/^= Run Summary/ {summary=1} !summary && /^res:\/\/tests\/.*\.gd$/ {print}' \
		| sort > build/gut_pr.files
	diff -u <(files_of pr) build/gut_pr.files
	# These files use ordinary, non-parameterized GUT methods.
	IFS=, read -ra paths <<< "$LIST"
	grep -h '^func test_' "${paths[@]#res://}" | wc -l > build/gut_pr.minimum
	bash scripts/ci/check_gut_log.sh build/gut_pr.log build/gut_pr.minimum
else
	bash scripts/ci/check_gut_log.sh "build/gut_$SHARD.log" <(echo 1)
fi
