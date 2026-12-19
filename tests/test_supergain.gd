extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for c in [["super", 100.0, 60.0, 0], ["super", 100.0, 60.0, 1], ["super2", 50.0, 30.0, 0], ["super2", 50.0, 30.0, 1], ["fireball", 0.0, 90.0, 0], ["lp", 0.0, 30.0, 0]]:
		main.training = false
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.p1.meter = float(c[1])
		main.p2.meter = 0.0
		main.p2.pos.x = main.p1.pos.x + float(c[2])
		var used := -1.0
		var got := ""
		for t in 160:
			var a := _n()
			if t == 3:
				if c[0] == "lp": a["lp"] = true
				else:
					a["special"] = c[0]
					a["str"] = "m"
			_step(a, _n(1 if c[3] == 1 else 0))
			if t == 4: used = main.p1.meter
			if got == "" and main.p2.state in ["hitstun", "juggle", "blockstun"]: got = main.p2.state
		print("SG %-8s %s  p1 meter after start %.1f -> end %.1f   p2 %.1f" % [c[0], "block" if c[3] == 1 else "hit  ", used, main.p1.meter, main.p2.meter])
	return true
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
