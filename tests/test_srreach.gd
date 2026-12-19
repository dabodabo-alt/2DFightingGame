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
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	var best := 0
	var travel := 0.0
	for gap in range(30, 120, 2):
		main.training = false
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		for t in 5:
			main.inputs = [_n(), _n()]
			main._update_game()
		main.p2.pos.x = main.p1.pos.x + gap
		main.p1.meter2 = 100.0
		main.p1.sub_buf = 10
		main.p1.sub_fwd = true
		main.p1.wake_free = 3
		var x0: float = main.p1.pos.x
		var hit := false
		for t in 40:
			main.p2.pos.x = x0 + gap   # opponent stands still
			main.inputs = [_n(), _n()]
			main._update_game()
			if main.p2.state == "juggle": hit = true
		if main.p1.move_name != "sub_rev": print("REACH not started at gap ", gap)
		if gap == 110: travel = main.p1.pos.x - x0
		if hit: best = gap
	print("REACH: hits up to centre gap %d, lunge travel %.1f" % [best, travel])
	return true
