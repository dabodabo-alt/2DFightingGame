extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(m: float) -> void:
	main.vs_cpu = false
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.timer = 99
	main.p1.meter = m
	main.p2.pos.x = main.p1.pos.x + 40
## 236236 + button by real directions (p1 faces right)
func _motion_input(btn: String) -> String:
	var seq := [[0, 1], [1, 1], [1, 0], [0, 1], [1, 1], [1, 0]]
	var started := ""
	for s in seq:
		for k in 2:
			main.inputs = [_n(s[0], s[1]), _n()]
			main._update_game()
	var last := _n(1, 0)
	last[btn] = true
	main.inputs = [last, _n()]
	main._update_game()
	for t in 70:
		if started == "" and main.p1.state == "attack":
			started = main.p1.move_name
		main.inputs = [_n(), _n()]
		main._update_game()
	return started
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for c in [["lk", 50.0], ["hk", 100.0], ["mk", 49.0], ["lp", 100.0], ["lp", 60.0]]:
		_setup(c[1])
		var hp0: float = main.p2.hp
		var mv := _motion_input(c[0])
		print("SUPER2 236236%s with gauge %.0f -> %s, gauge left %.0f, p2 dmg %.1f, p2 state %s no_tech %s" % [c[0].to_upper(), c[1], mv, main.p1.meter, hp0 - main.p2.hp, main.p2.state, str(main.p2.no_tech)])
	# CPU-style special input
	_setup(50.0)
	var i := _n()
	i["special"] = "super2"
	i["lp"] = true
	main.inputs = [i, _n()]
	main._update_game()
	print("SUPER2 via special -> %s gauge %.0f" % [main.p1.move_name, main.p1.meter])
	return true
