class_name HeistBook
extends RefCounted
## The player's progress (LevelSave): for each heist the stars earned - one
## for escaping with the treasure, one for taking every coin too, one for
## doing it within `clean_attempts` tries without the hint - and its trophy on
## the hideout wall; and the plan in progress for each heist (the route, the
## smoke bomb, how many alarms so far, whether the hint was used). Heists open
## one after another. Stars only ever go up; an alarm never takes anything
## away. `s` is the "heist" dictionary in the save, edited in place.

var db: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


func heists() -> Array:
	return db["heists"]


func heist(hid: String) -> Dictionary:
	for h in heists():
		if str(h["id"]) == hid:
			return h
	return {}


func index_of(hid: String) -> int:
	for i in heists().size():
		if str(heists()[i]["id"]) == hid:
			return i
	return -1


func next_id(hid: String) -> String:
	var i := index_of(hid)
	return str(heists()[i + 1]["id"]) if i >= 0 and i + 1 < heists().size() else ""


func map(hid: String) -> HeistMap:
	return HeistMap.new(heist(hid))


func done(hid: String) -> bool:
	return (s["done"] as Dictionary).has(hid)


func stars(hid: String) -> int:
	return int(s["done"][hid]["stars"]) if done(hid) else 0


func total_stars() -> int:
	var n := 0
	for h in heists():
		n += stars(str(h["id"]))
	return n


func done_count() -> int:
	return (s["done"] as Dictionary).size()


func unlocked(hid: String) -> bool:
	var i := index_of(hid)
	return i == 0 or (i > 0 and done(str(heists()[i - 1]["id"])))


## The plan in progress for a heist: {"route", "smoke_at", "attempts", "hint"} (edited in place).
func plan(hid: String) -> Dictionary:
	var plans: Dictionary = s["plans"]
	if typeof(plans.get(hid)) != TYPE_DICTIONARY:
		plans[hid] = {}
	var p: Dictionary = plans[hid]
	_repair_plan(hid, p)
	return p


func clean_attempts() -> int:
	return int(db["tuning"].get("clean_attempts", 3))


## Counts an alarm (a try that didn't work).
func alarm(hid: String) -> void:
	var p := plan(hid)
	p["attempts"] = int(p["attempts"]) + 1


## Records an escape. Returns {"stars", "escaped", "loot", "clean", "first", "improved"}.
## The same escape recorded twice changes nothing the second time.
func record(hid: String, coins: int) -> Dictionary:
	var p := plan(hid)
	var loot := coins >= map(hid).coins.size()
	var clean := int(p["attempts"]) + 1 <= clean_attempts() and not bool(p["hint"])
	var n := 1 + int(loot) + int(clean)
	var first := not done(hid)
	var before := stars(hid)
	var prev: Dictionary = s["done"].get(hid, {})
	s["done"][hid] = {"stars": maxi(n, before), "loot": loot or bool(prev.get("loot", false)), "clean": clean or bool(prev.get("clean", false))}
	# the plan starts fresh next time (the route is kept for replays)
	p["attempts"] = 0
	p["hint"] = false
	if first:
		events.append({"type": "escaped", "heist": hid})
	return {"stars": n, "best": stars(hid), "loot": loot, "clean": clean, "first": first, "improved": stars(hid) > before}


# ---- repair ------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["done", "plans"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for hid in (s["done"] as Dictionary).keys():
		var e: Variant = s["done"][hid]
		if heist(str(hid)).is_empty() or typeof(e) != TYPE_DICTIONARY:
			s["done"].erase(hid)
			continue
		var n := _num(e.get("stars"))
		var loot := _flag(e.get("loot"))
		var clean := _flag(e.get("clean"))
		(e as Dictionary).clear()
		e["stars"] = clampi(n, 1, 3)
		e["loot"] = loot
		e["clean"] = clean
	for hid in (s["plans"] as Dictionary).keys():
		if heist(str(hid)).is_empty() or typeof(s["plans"][hid]) != TYPE_DICTIONARY:
			s["plans"].erase(hid)
		else:
			_repair_plan(str(hid), s["plans"][hid])


func _repair_plan(hid: String, p: Dictionary) -> void:
	var m := map(hid)
	var run := HeistRun.new(m)
	var route := str(p.get("route", "")) if typeof(p.get("route")) == TYPE_STRING else ""
	if not run.valid(route):
		route = ""
	var sa := _num(p.get("smoke_at")) if typeof(p.get("smoke_at")) in [TYPE_INT, TYPE_FLOAT] and float(p.get("smoke_at")) >= 1.0 else -1
	if m.smoke <= 0 or sa > route.length():
		sa = -1
	var att := _num(p.get("attempts"))
	var hint := _flag(p.get("hint"))
	p.clear()
	p["route"] = route
	p["smoke_at"] = sa
	p["attempts"] = att
	p["hint"] = hint


## True only for a real true (anything else in a damaged save is false).
static func _flag(v: Variant) -> bool:
	return typeof(v) == TYPE_BOOL and bool(v)


static func _num(v: Variant) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) and float(v) >= 0.0:
		return int(v)
	return 0
