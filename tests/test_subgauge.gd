extends SceneTree
var main
var done := false
func _n(x: int = 0) -> Dictionary:
	var d := {"x": x, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup() -> void:
	main.vs_cpu = false
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.timer = 99
	main.p2.pos.x = main.p1.pos.x + 30
func _run(a0: Dictionary, b_hold: int, b_first: Dictionary, n: int) -> void:
	for t in n:
		main.inputs = [a0 if t == 0 else _n(), b_first if t == 0 else _n(b_hold)]
		main._update_game()
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	var mp := _n()
	mp["mp"] = true
	_setup()
	_run(mp, 0, _n(), 40)
	print("SUB hit taken:   p1 %.1f p2 %.1f (power p1 %.1f)" % [main.p1.meter2, main.p2.meter2, main.p1.meter])
	_setup()
	_run(mp, 1, _n(1), 40)   # p2 holds back (p2 faces left, so +x is back)
	print("SUB guard:       p1 %.1f p2 %.1f  p2 state seen blocking" % [main.p1.meter2, main.p2.meter2])
	var th := _n()
	th["lp"] = true
	th["lk"] = true
	_setup()
	main.inputs = [th, _n()]
	main._update_game()
	var teched := false
	for t in 12:
		var press: bool = main.p2.state == "thrown" and not teched
		if press:
			teched = true
		main.inputs = [_n(), th if press else _n()]
		main._update_game()
	for t in 40:
		main.inputs = [_n(), _n()]
		main._update_game()
	print("SUB throw tech:  p1 %.1f p2 %.1f (p2 pressed tech %s)" % [main.p1.meter2, main.p2.meter2, str(teched)])
	_setup()
	main.inputs = [th, th]
	for t in 40:
		main._update_game()
		main.inputs = [_n(), _n()]
	print("SUB both throw:  p1 %.1f p2 %.1f" % [main.p1.meter2, main.p2.meter2])
	return true
