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
func _setup(gap: float, tr := false) -> void:
	main.training = tr
	main.vs_cpu = tr
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + gap
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
## p1 jumps forward at t=3, presses `btn` at frame `at`; p2 holds screen x `hx` (-1 = original back, +1 = new back)
func _jump(gap: float, btn: String, at: int, hx: int) -> Array:
	_setup(gap)
	for t in 70:
		var a := _n()
		if t == 3: a = _n(1, -1)
		if t == at: a = _n(0, 0, btn)
		_step(a, _n(hx if t >= at else 0))
		var s: String = main.p2.state
		if s == "blockstun" or s == "hitstun" or s == "juggle":
			return [s, main.p1.pos.x > main.p2.pos.x, snappedf(main.p1.pos.x - main.p2.pos.x, 0.1)]
	return ["whiff", false, 0]
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for btn in ["lk", "mk", "hk", "hp"]:
		var line := []
		var best := "-"
		for gap in [50.0, 60.0, 70.0, 80.0, 90.0]:
			for at in range(22, 40, 2):
				var r := _jump(gap, btn, at, 0)
				if r[0] != "whiff" and r[1]:
					line.append("%d/%d(dx%+.0f)" % [gap, at, r[2]])
		print("CROSS j.%s hits from behind at gap/frame: %s" % [btn, str(line.slice(0, 6)) + (" ... %d total" % line.size())])
	# find one crossing case for j.MK and check guard directions
	var g := 0.0
	var fr := 0
	for gap in [60.0, 70.0, 80.0, 90.0]:
		for at in range(22, 40, 2):
			var r := _jump(gap, "mk", at, 0)
			if r[0] != "whiff" and r[1] and g == 0.0:
				g = gap
				fr = at
	print("CROSS case gap %d frame %d: hold old back -> %s, hold new back -> %s" % [g, fr, _jump(g, "mk", fr, -1)[0], _jump(g, "mk", fr, 1)[0]])
	# front hit still guarded the normal way
	print("CROSS front j.mk (gap 90, early): hold back -> %s, hold fwd -> %s" % [_jump(110.0, "mk", 26, 1)[0], _jump(110.0, "mk", 26, -1)[0]])
	# training dummy guard all
	_setup(g, true)
	main.tr.settings["guard"] = 1
	var r2 := "whiff"
	for t in 70:
		var a := _n()
		if t == 3: a = _n(1, -1)
		if t == fr: a = _n(0, 0, "mk")
		_step(a, _n())
		if main.p2.state in ["blockstun", "hitstun"]:
			r2 = main.p2.state
			break
	print("CROSS dummy GUARD ALL vs cross-up -> %s" % r2)
	main.tr.settings["guard"] = 0
	for sk in [0.15, 0.65, 1.0]:
		seed(5)
		var cnt := {}
		for i in 200:
			_setup(g)
			var cpu = load("res://scripts/ai.gd").new()
			cpu.skill = sk
			main.ai = [null, cpu]
			var r := "other"
			for t in 70:
				var a := _n()
				if t == 3: a = _n(1, -1)
				if t == fr: a = _n(0, 0, "mk")
				_step(a, _n())
				if main.p2.state in ["blockstun", "hitstun"]:
					r = main.p2.state
					break
			cnt[r] = int(cnt.get(r, 0)) + 1
		print("CROSS cpu %.2f vs cross-up %s" % [sk, str(cnt)])
	return true
