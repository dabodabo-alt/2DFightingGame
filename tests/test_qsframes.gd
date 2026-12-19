extends SceneTree
var main
var done := false
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": "", "dash": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	for t in 3:
		main.inputs = [_n(), _n()]
		main._update_game()
	main.p2.pos.x = main.p1.pos.x + 200
	main.p1.meter2 = 100.0
	var x0: float = main.p1.pos.x
	for t in 31:
		var a := _n()
		if t == 0: a["mp"] = true; a["mk"] = true; a["x"] = 1
		var px: float = main.p1.pos.x
		main.inputs = [a, _n()]
		main._update_game()
		var p = main.p1
		print("QF %2d state=%s st=%d inv=%d hurt=%s throwable=%s act=%s dx=%.1f total=%.1f" % [t + 1, p.state, p.state_t, p.invuln, str(p.hurtbox().size.x > 0), str(p.throwable()), str(p.is_actionable()), p.pos.x - px, p.pos.x - x0])
	return true
