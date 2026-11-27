extends SceneTree
## Content report (T06): every heist, by the game's own rules -
##  - its stored reference route wins (HeistRun.play), within the tick limit;
##  - a breadth-first search finds the shortest safe route, and one that also
##    takes every coin (so three stars are possible);
##  - for heists marked as needing timing, the plain shortest walk (no waiting)
##    gets caught - you have to watch the guards;
##  - heists with a smoke bomb can't be done without it.
##   godot --headless --path . --script res://tools/heist_report.gd
## Writes docs/heist_report.txt. With --print it also prints the solver's routes as JSON.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var ok := true
	var show := OS.get_cmdline_user_args().has("--print")
	var hs: Array = GameData.db()["heists"]
	_say("Pocket Heist content report: %d heists in %d sets." % [hs.size(), (GameData.db()["sets"] as Array).size()])
	_say("")
	for lv in hs:
		var map := HeistMap.new(lv)
		var run := HeistRun.new(map)
		var problems: PackedStringArray = []
		var best := HeistSolver.solve(map)
		var all := HeistSolver.solve(map, true)
		if best.is_empty():
			problems.append("no safe route exists")
		if not map.coins.is_empty() and all.is_empty():
			problems.append("the coins can't all be taken safely")
		for s in [best, all]:
			if not s.is_empty() and run.result(str(s["route"]), int(s["smoke_at"]))["outcome"] != "won":
				problems.append("the solver's route doesn't win when played (rules out of step)")
		var sol: Dictionary = lv.get("solution", {})
		if sol.is_empty():
			problems.append("no stored reference route")
		else:
			if not run.valid(str(sol["route"])):
				problems.append("the stored route crosses a wall or is too long")
			var r := run.result(str(sol["route"]), int(sol.get("smoke_at", -1)))
			if r["outcome"] != "won":
				problems.append("the stored route doesn't win (%s at tick %d)" % [r["outcome"], int(r["tick"])])
		var walk := HeistSolver.plain_walk(map)
		var walk_res := run.result(walk)
		if bool(lv.get("needs_timing", false)) and walk_res["outcome"] == "won":
			problems.append("the plain walk gets through: no timing needed")
		if map.smoke > 0 and not HeistSolver.solve(map, false, false).is_empty():
			problems.append("it can be done without the smoke bomb")
		if not problems.is_empty():
			ok = false
		_say("  %-16s %2d ticks shortest, %2d with every coin  plain walk: %-6s  %s%s" % [str(lv["name"]), str(best.get("route", "")).length(), str(all.get("route", "")).length(), walk_res["outcome"],
			"OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
		if show:
			print("SOLUTION %s %s" % [str(lv["id"]), JSON.stringify(all if not all.is_empty() else best)])
	_say("")
	_say("RESULT: %s" % ("every heist's reference route wins, every heist can be fully looted, and timing (or smoke) is needed where it should be" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/heist_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
