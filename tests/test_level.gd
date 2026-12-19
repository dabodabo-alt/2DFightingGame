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
func _setup(gap: float, tr: bool = false) -> void:
	main.training = tr
	main.vs_cpu = tr
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + gap
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
func _run(atk: Dictionary, d: int, gap: float = 34.0, jump: bool = false) -> String:
	_setup(gap)
	for t in 80:
		var a := _n()
		if jump:
			if t == 5: a = _n(0, -1)
			if t == 37: a = atk
		elif t == 5: a = atk
		if jump:
			main.p2.pos.x = main.p1.pos.x + gap   # keep the spacing: holding back would walk away
			if t == 38: a = _n()
		_step(a, _n(1 if d == 4 or d == 1 else 0, 1 if d <= 2 else 0))
		if main.p2.state == "blockstun": return "guard"
		if main.p2.state in ["hitstun", "juggle"]: return "HIT"
	return "whiff"
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		print("LEVEL st.%s stand %s crouch %s | cr.%s stand %s crouch %s | j.%s stand %s crouch %s" % [b, _run(_n(0, 0, b), 4), _run(_n(0, 0, b), 1),
			b, _run(_n(0, 1, b), 4, 28.0), _run(_n(0, 1, b), 1, 28.0), b, _run(_n(0, 0, b), 4, 26.0, true), _run(_n(0, 0, b), 1, 26.0, true)])
	for g in [26.0, 34.0, 44.0, 52.0]:
		print("LEVEL 6MP gap %.0f: stand %s crouch %s neutral %s crouching-neutral %s" % [g, _run(_n(1, 0, "mp"), 4, g), _run(_n(1, 0, "mp"), 1, g), _run(_n(1, 0, "mp"), 5, g), _run(_n(1, 0, "mp"), 2, g)])
	# startup, total, advantage
	for hold in [2, 4]:
		_setup(34.0)
		var c := -1
		var f1 := -1
		var f2 := -1
		for t in 90:
			_step(_n(1, 0, "mp") if t == 0 else _n(), _n(1 if hold == 4 else 0, 1 if hold == 2 else 0))
			if c < 0 and main.p2.state in ["hitstun", "blockstun"]: c = t
			if c >= 0:
				if f1 < 0 and main.p1.is_actionable(): f1 = t
				if f2 < 0 and main.p2.is_actionable(): f2 = t
		print("LEVEL 6MP %s: move startup %dF  adv %+d  hp %.1f" % ["hit" if hold == 2 else "block", c + 1, f2 - f1 - 1, main.p2.hp])
	_setup(34.0)
	var seen := []
	for t in 60:
		var a := _n()
		if t == 5: a = _n(1, 0, "mp")
		if main.p1.move_hit: a["special"] = "upper"
		_step(a, _n())
		if main.p1.move_name != "" and not (main.p1.move_name in seen): seen.append(main.p1.move_name)
		if main.p1.state != "attack" and t > 10: break
	print("LEVEL 6MP cancel attempt -> %s" % str(seen))
	# motions win over 6MP
	_setup(90.0)
	for x in [[0, 1], [1, 1], [1, 0]]: _step(_n(x[0], x[1]), _n())
	_step(_n(1, 0, "mp"), _n())
	print("LEVEL 236MP -> %s" % main.p1.move_name)
	_setup(90.0)
	for x in [[1, 0], [0, 1], [1, 1]]: _step(_n(x[0], x[1]), _n())
	_step(_n(1, 0, "mp"), _n())
	print("LEVEL 623(6)MP -> %s" % main.p1.move_name)
	# dummy guard-all, all levels, crouching dummy + level readout
	for dm in 2:
		for b in [[1, 0, "mp"], [0, 1, "mk"], [0, 0, "mp"]]:
			_setup(30.0, true)
			main.tr.settings["guard"] = 1
			main.tr.settings["dummy"] = dm
			var r := "whiff"
			for t in 50:
				_step(_n(b[0], b[1], b[2]) if t == 5 else _n(), _n())
				if main.p2.state == "blockstun": r = "guard"
				elif main.p2.state == "hitstun": r = "HIT"
			print("LEVEL dummy %d vs %s -> %s readout %s" % [dm, main.p1.move_name, r, main.tr.last_lvl])
	main.tr.settings["guard"] = 0
	main.tr.settings["dummy"] = 0
	for sk in [0.15, 0.65, 1.0]:
		seed(3)
		var cnt := {}
		for i in 300:
			_setup(34.0)
			var cpu = load("res://scripts/ai.gd").new()
			cpu.skill = sk
			main.ai = [null, cpu]
			var r := "other"
			for t in 30:
				_step(_n(1, 0, "mp") if t == 0 else _n(), _n())
				if main.p2.state in ["blockstun", "hitstun"]:
					r = main.p2.state
					break
			cnt[r] = int(cnt.get(r, 0)) + 1
		print("LEVEL cpu %.2f vs 6MP %s" % [sk, str(cnt)])
		var n := 0
		for i in 60:
			_setup(34.0)
			var cpu = load("res://scripts/ai.gd").new()
			cpu.skill = sk
			main.ai = [cpu, null]
			for t in 180:
				_step(_n(), _n(1, 1))
				if main.p1.move_name == "ov_mp" and main.p1.state == "attack":
					n += 1
					break
		print("LEVEL cpu %.2f uses 6MP on a croucher in %d/60 (3s)" % [sk, n])
	return true
