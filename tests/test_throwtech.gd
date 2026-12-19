extends SceneTree
## Throw tech must leave both fighters on the ground, and a later throw must connect.
var main
var done := false
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _step(a: Dictionary) -> void:
	main.inputs = [a, _n()]
	main._update_game()
func _throw() -> void:
	var a := _n()
	a["lp"] = true
	a["lk"] = true
	_step(a)
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for tech_frame in range(2, 7):
		main.vs_cpu = false
		main.training = false
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.timer = 99
		main.p2.pos.x = main.p1.pos.x + 30
		_throw()
		var teched := false
		var maxy := 0.0
		for t in 60:
			if main.p2.state == "thrown" and main.p2.state_t == tech_frame and not teched:
				main._throw_tech(main.p1, main.p2)
				teched = true
			_step(_n())
		var y2: float = main.p2.pos.y
		# throw again
		main.p2.pos.x = main.p1.pos.x + 30
		_throw()
		var grabbed := false
		for t in 10:
			if main.p2.state == "thrown":
				grabbed = true
			_step(_n())
		print("THROWTECH tech at %d: teched %s, p2 y after %.1f, p1 y %.1f, next throw connects %s" % [tech_frame, str(teched), y2, main.p1.pos.y, str(grabbed)])
	return true
