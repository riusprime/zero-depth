extends "hero_world.gd"
## Fixed encounter sandbox. The campaign never spawns these waves.

const GROUPS := [
	[K.CHARGER, K.SWARMER, K.SWARMER, K.NEEDLE],
	[K.WARDEN, K.CHARGER, K.NEEDLE, K.SWARMER, K.SWARMER],
	[K.CHARGER, K.CHARGER, K.NEEDLE, K.ARC_CASTER, K.SWARMER, K.SWARMER]
]
const SPAWNS := [
	Vector2(5, 0), Vector2(6, 1), Vector2(6, -1), Vector2(7, 0), Vector2(-4, 5), Vector2(-5, -5)
]
const REINFORCEMENTS := [
	[K.CHARGER, K.WARDEN, K.CHARGER, K.SWARMER, K.NEEDLE, K.SWARMER],
	[K.NEEDLE, K.CHARGER, K.ARC_CASTER, K.CHARGER, K.WARDEN, K.NEEDLE],
	[K.WARDEN, K.SWARMER, K.CHARGER, K.ARC_CASTER, K.CHARGER, K.WARDEN]
]
var solo := false
var gauntlet := false
var choosing_part := false
var centre := Vector2.ZERO
var wave := 0
var next_wave := 0
var complete := false
var fights := true


func prepare(kit: int, boss: bool, draft := false) -> void:
	mode = kit
	hero_id = &"summoner" if mode == Kit.CRESCENT else &"engineer"
	solo = boss
	gauntlet = draft and not solo
	choosing_part = gauntlet
	centre = player_pos()
	if not solo:
		# The same two short barriers make an actual 3 m doorway for both characters.
		for side in [-1, 1]:
			props.append(Obb.make(centre + Vector2(2.5, side * 3.0), Vector2(0.35, 1.5), 0))
		var bounds := walls.duplicate()
		bounds.append_array(props)
		set_walls(bounds)
	actors.set_pos(0, centre + Vector2(-2, 0))
	hunt.reset(player_pos())
	machine.reset(centre)
	flood_nav()


func record_key(kit: int) -> String:
	var name := "%d:%d" % [kit, int(solo)]
	if kit == Kit.WORKSHOP:
		if gauntlet:
			name += ":draft"
		name += str(machine.form) + str(machine.upgrades.parts)
	if kit == Kit.CRESCENT:
		name += (":draft" if gauntlet else "") + str(hunt.form) + str(hunt.parts)
	return name


func wave_count() -> int:
	return GROUPS.size() + (REINFORCEMENTS.size() if gauntlet else 0)


func offer() -> Array:
	if not choosing_part:
		return []
	if mode == Kit.WORKSHOP and machine.form == WorkshopParts.Form.SAW:
		return [
			[
				WorkshopParts.Part.JUNCTION,
				WorkshopParts.Part.COOLANT,
				WorkshopParts.Part.HYDRAULICS
			],
			[WorkshopParts.Part.SPLITTER, WorkshopParts.Part.SHATTER, WorkshopParts.Part.ECHO],
			[WorkshopParts.Part.DYNAMO, WorkshopParts.Part.RELAY, WorkshopParts.Part.RACK]
		][wave / 2]
	if mode == Kit.CRESCENT:
		var ids := []
		if hunt.form == Hunt.Form.MOONWHEEL:
			ids.append([Hunt.Rune.BROOD, Hunt.Rune.SCENT, Hunt.Rune.THREAD][wave / 2])
		for i in Hunt.NAMES.size():
			var id := (wave * 2 + i) % Hunt.NAMES.size()
			if (
				id not in hunt.parts
				and id not in ids
				and (
					hunt.form != Hunt.Form.MOONWHEEL
					or id not in [Hunt.Rune.BROOD, Hunt.Rune.SCENT, Hunt.Rune.THREAD]
				)
			):
				ids.append(id)
				if ids.size() == 3:
					break
		return ids
	return Machines.Workshop.PICKS[wave / 2]


func pick_part(id: int) -> bool:
	if not choosing_part or id not in offer():
		return false
	if mode == Kit.CRESCENT:
		var row := hunt.parts.duplicate()
		row.append(id)
		hunt.configure(hunt.form, row, player_pos())
	else:
		var row := machine.upgrades.parts.duplicate()
		row.append(id)
		machine.configure(row)
	choosing_part = false
	return true


func step(frame: InputFrame) -> void:
	if complete or player_dead() or choosing_part:
		return
	super.step(frame)
	if fights and not player_dead() and actors.size() == 1 and not has_pending_enemies():
		if wave == 0:
			_spawn_group()
		elif solo or wave == wave_count():
			complete = true
		elif next_wave == 0:
			next_wave = tick + 90
			choosing_part = gauntlet and wave in [2, 4]
		elif tick >= next_wave:
			_spawn_group()


func _spawn_group() -> void:
	next_wave = 0
	if solo:
		for i in boss_tables.size():
			if boss_tables[i].kind == K.GATEKEEPER:
				spawn_boss(i, centre + Vector2(4, 0))
				break
	else:
		var group: Array
		if wave < GROUPS.size():
			group = GROUPS[wave]
		else:
			group = REINFORCEMENTS[wave - GROUPS.size()]
		for i in group.size():
			var where: Vector2 = centre + SPAWNS[i]
			if player_pos().distance_to(where) < 2:
				where = centre - SPAWNS[i]
			add_enemy(group[i], where)
			if gauntlet and wave >= GROUPS.size():
				var idx := actors.size() - 1
				actors.max_hp[idx] *= 2
				actors.hp[idx] = actors.max_hp[idx]
	wave += 1
