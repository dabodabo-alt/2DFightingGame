extends SceneTree
var main
var done := false
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for sk in [0.15, 0.65, 1.0]:
		seed(11)
		var used := 0
		var rounds := 0
		main.training = false
		main._start_match(0, 1)
		main.mode = "fight"
		var c1 = load("res://scripts/ai.gd").new()
		var c2 = load("res://scripts/ai.gd").new()
		c1.skill = sk
		c2.skill = sk
		main.ai = [c1, c2]
		var was := ["", ""]
		for t in 60 * 120:
			main.inputs = [{"x": 0, "y": 0}, {"x": 0, "y": 0}]
			main._update_game()
			for i in 2:
				var f = main.fighters[i]
				if f.move_name == "sub_rev" and was[i] != "sub_rev": used += 1
				was[i] = f.move_name
			if main.mode == "matchend": break
		print("SRCPU skill %.2f: RESET STRIKE used %d times in %d s, SUB now %.0f / %.0f" % [sk, used, 120, main.p1.meter2, main.p2.meter2])
	return true
