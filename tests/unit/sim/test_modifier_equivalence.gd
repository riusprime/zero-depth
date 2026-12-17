extends GutTest
## v0.6.0 MX1: the migration is exact. Every AttackScenario case (the Blade's four steps, the Gun's bolt and both
## Skills, with each migrated item alone, the v0.5 riders, and all of them together with heat, combos and abilities)
## gives the same outcome digest as the v0.5 attack code did: tests/golden/fixtures/modifier_equivalence.json was
## recorded on 6a83bae before any engine code (tests/golden/generate_modifier_equivalence.gd). The digest covers
## every event's outcome fields (kind, tick, ids, root, parent, depth, amounts, tags, effect, ancestry, position)
## and the attack state (actors, projectiles, the proc ledger, the streams, the swing / echo / chain counters).
## v0.6.0 MX2: the abilities became weapon modifiers on purpose (owner B7), so the two cases that hold abilities
## (blade_all: Flame Trail and Orbit Blades; gun_all: Drone Buddy and Arc Field) were re-recorded on the MX2 code with
## the same generator; the other 20 cases still match their v0.5 recording, unchanged (PROGRESS "Goldens changed on
## purpose"). v0.8.0 GF1: the Gun's basic shot changed on purpose (owner O18: bigger, slower to fire, harder-hitting,
## a little slower; the Gun's heat a shot x9/7), so the twelve cases that hold the Gun were re-recorded with the same
## generator; the ten Blade-only cases still match, unchanged. v0.8.0 RM: blade_all, gun_all and both_all re-recorded on
## purpose (they hold Fire + Frost, which now Thermal Break, and the reworked Fracture Bank; the share rounds half up);
## the other 19 cases unchanged. v0.10.5 O1 (owner L23): the 17 cases that held a deleted card were removed with their
## fixture entries (not re-recorded); the five that remained matched as before.
## v0.12.5 adds a piercing wave to the Blade finisher. Only the two Blade runs changed.

const FIXTURE := "res://tests/golden/fixtures/modifier_equivalence.json"

var _want := {}


func before_all() -> void:
	_want = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))


func test_the_fixture_has_every_case() -> void:
	assert_eq(_want.size(), AttackScenario.CASES.size())
	for c: Array in AttackScenario.CASES:
		assert_true(_want.has(c[0]), c[0])


func test_every_case_matches_its_recorded_outcome() -> void:
	for c: Array in AttackScenario.CASES:
		var r := AttackScenario.run(AttackScenario.world(c[1], c[2], c[3], c[4]))
		var want: Dictionary = _want.get(c[0], {})
		assert_eq(r["digest"], want.get("digest"), "%s: the outcome digest" % c[0])
		assert_eq(
			[r["hits"], r["damage"], r["kills"]],
			[int(want.get("hits", -1)), int(want.get("damage", -1)), int(want.get("kills", -1))],
			"%s: hits, damage, kills" % c[0]
		)


func test_the_cases_use_the_migrated_items() -> void:
	var w := AttackScenario.world(&"", [&"frost_core", &"ember_core"], false, [])
	assert_eq(
		Modifiers.book(w).modifier_ids,
		PackedStringArray(["frost_core", "ember_core"]),
		"in pick order"
	)
