class_name SoulStyle
extends RefCounted
## Shared palette and localized names for the world light, status and recap.

const COLORS := {
	&"fallen": Color("#FFF1D2"),
	&"collector": Color("#FFB137"),
	&"forsaken": Color("#FF739E"),
	&"devourer": Color("#B28AFF"),
	&"cartographer": Color("#5CE7FA"),
}
const DIM := Color("#AAA9C2")


static func color(id: StringName) -> Color:
	return COLORS.get(id, DIM)


static func title(id: StringName) -> String:
	return "SOUL_%s_NAME" % String(id).to_upper()


static func detail(id: StringName) -> String:
	return "SOUL_%s_DESC" % String(id).to_upper()


static func status(data: Dictionary) -> String:
	if data.spent:
		return "SOUL_SACRIFICED"
	if data.id == &"devourer":
		return "DEVOUR_READY" if data.ready else "DEVOUR_SPENT"
	return ""
