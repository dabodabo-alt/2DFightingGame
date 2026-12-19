extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
## returns [kind, dist at landing, dist when both free, follow-up result]
func _run(gap: float, at: int, hold: int, follow: Array) -> Array:
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + gap
	var kind := ""
	var land_d := -1.0
	var free_d := -1.0
	var fol := "-"
	var pressed := -1
	for t in 130:
		var a := _n()
		if t == 3: a = _n(1, -1)
		if t == at: a = _n(0, 0, "mk")
		if kind != "" and land_d >= 0.0 and pressed < 0 and follow.size() > 0 and main.p1.state in ["land", "idle", "crouch"]:
			a = _n(0, int(follow[1]), str(follow[0]))
			pressed = t
		var h := 0
		if t >= at: h = hold * (1 if main.p1.pos.x < main.p2.pos.x else -1)   # 1 = guard correctly
		_step(a, _n(h))
		if kind == "" and main.p2.state in ["hitstun", "blockstun"]:
			kind = main.p2.state
		if kind != "" and land_d < 0.0 and not main.p1.airborne:
			land_d = absf(main.p1.pos.x - main.p2.pos.x)
		if kind != "" and free_d < 0.0 and main.p1.is_actionable() and land_d >= 0:
			free_d = absf(main.p1.pos.x - main.p2.pos.x)
		if pressed >= 0 and fol == "-" and main.p1.move_hit and main.p1.move_name.substr(0, 3) in ["st_", "cr_"]:
			fol = "connect(" + main.p2.state + ")"
	return [kind, snappedf(land_d, 0.1), snappedf(free_d, 0.1), fol, main.p1.pos.x > main.p2.pos.x]
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for c in [[60.0, 26, "cross"], [50.0, 30, "cross"], [110.0, 30, "front"], [100.0, 34, "front"]]:
		for hold in [0, 1]:
			var out := []
			for f in [["lp", 0], ["lp", 1], ["lk", 1], ["mp", 1], ["mk", 1]]:
				var r := _run(c[0], c[1], hold, f)
				out.append("%s%s:%s" % ["cr." if f[1] == 1 else "st.", f[0], r[3]])
			var r0 := _run(c[0], c[1], hold, [])
			print("CC %s gap%d f%d %s  land dist %.1f free dist %.1f  | %s" % [c[2], c[0], c[1], r0[0], r0[1], r0[2], " ".join(out)])
	return true
