class_name Progress
extends RefCounted
## SaveV1: the heists escaped and their stars, and the plan in progress for
## each heist. Nothing personal is stored.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and HeistBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"heist": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("heist")) != TYPE_DICTIONARY:
		d["heist"] = {}
	var b := HeistBook.new(GameData.db(), d["heist"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for hid in b.s["done"]:
			if not (d["completed_level_ids"] as Array).has(str(hid)):
				(d["completed_level_ids"] as Array).append(str(hid))


static func book(d: Dictionary) -> HeistBook:
	return HeistBook.new(GameData.db(), d["heist"])
