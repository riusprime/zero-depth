class_name VariantLooks
extends RefCounted
## ENEMIES.md V1-V5: how a biome variant looks. Each is its base's body (WorldReader.body_kind: the
## Rubble Warden the Warden's rock golem, the Dim Needle the Needle's turret, the Ember and Frost Chargers the Charger's
## crawler, the Split Sniper the Sniper's) in its biome's colours over the whole body: its plates, frame and eye
## (EnemyPalettes.VERSIONS, worn through AvatarBase.look_kind), and its other grey parts (legs, fists, joints) cast in
## its body colour (VERSION_CAST) in place of the floor's, with a separate baked mesh per look.
## The Rubble Warden wears plates on three sockets of its animated body.

## How far a variant's grey parts are pulled toward its body colour (ActorViews.grey_tinted: their light kept).
const Gear := preload("biome_foes/variant_gear.gd")
const Outfit := preload("regional_gear/mount.gd")
const VERSION_CAST := 0.8
const Crust := preload("warden_crust.gd")


static func is_variant(kind: int) -> bool:
	return EnemyPalettes.VERSIONS.has(kind) or EnemyPalettes.ARMOUR_CAST.has(kind)


## The cast a fresh actor of `kind` takes on its grey parts: a variant's body colour, else the floor's (`floor_tint`).
static func cast(kind: int, floor_tint: Color) -> Color:
	if EnemyPalettes.ARMOUR_CAST.has(kind):
		return EnemyPalettes.ARMOUR_CAST[kind]
	if not is_variant(kind):
		return floor_tint
	return Color(EnemyPalettes.color(kind, &"body"), VERSION_CAST)


## Wear the crust on live rigs and batched avatars alike.
static func dress(root: Node3D, facing: Node3D, kind: int) -> void:
	if kind != WorldReader.KIND_RUBBLE_WARDEN:
		return
	var crust := Crust.new()
	crust.name = "Crust"
	crust.attach(root.get_meta(&"enemy_avatar"))
	facing.add_child(crust)
	root.set_meta(&"crust", crust)


## Shows or hides actor i's crust as the sim has it (a node without one is left alone).
static func show_crust(node: Node3D, reader: WorldReader, i: int) -> void:
	if node.has_meta(&"crust"):
		(node.get_meta(&"crust") as Node3D).visible = reader.crust_on(i)
