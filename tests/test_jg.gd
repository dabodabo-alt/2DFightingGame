extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d
func _b(b: String, y: int = 0) -> Dictionary:
	var d := _n(0, y)
	d[b] = true
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(gap: float = 34.0, tr: bool = false) -> void:
	main.training = tr
	main.vs_cpu = tr
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.meter2 = 0.0
	main.p2.meter2 = 0.0
	main.p2.pos.x = main.p1.pos.x + gap
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
func _kind() -> String:
	var v = main.p2
	if v.state == "hitstun" or v.state == "juggle": return "HIT"
	if v.state != "blockstun": return "-"
	return "JUST" if main.counter_disp[1]["k"] == "jg" and int(main.counter_disp[1]["t"]) > 0 else "guard"
## p2's x input per frame comes from `f`; returns the result on contact
func _once(atk: Dictionary, f: Callable, y: int = 0, gap: float = 34.0) -> Array:
	_setup(gap)
	var hp0: float = main.p2.hp
	for t in range(0, 90):
		_step(atk if t == 20 else _n(), _n(f.call(t), y))
		var k := _kind()
		if k != "-":
			return [k, t, main.p2.meter2, main.p2.stun, snappedf(hp0 - main.p2.hp, 0.01)]
	return ["none", -1, 0, 0, 0]
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	var fb := _n()
	fb["special"] = "fireball"
	fb["str"] = "m"
	for c in [["st.MP", _b("mp"), 0, 34.0], ["cr.LK(low)", _b("lk", 1), 1, 30.0], ["fireball", fb, 0, 90.0]]:
		var r0: Array = _once(c[1], func(_t): return 0, c[2], c[3])
		var hit: int = r0[1]
		var out := []
		for off in range(-1, 9):
			var r: Array = _once(c[1], func(t): return 1 if t >= hit - off else 0, c[2], c[3])
			out.append("%d:%s" % [off, r[0]])
		print("JG %s press N frames before contact  %s" % [c[0], " ".join(out)])
		print("JG   just  [kind,t,sub,stun,chip] %s" % str(_once(c[1], func(t): return 1 if t >= hit - 2 else 0, c[2], c[3])))
		print("JG   held  %s" % str(_once(c[1], func(t): return 1 if t >= hit - 8 else 0, c[2], c[3])))
		var m := []
		for ph in 4:
			m.append(_once(c[1], func(t): return 1 if t > 4 and (t + ph) % 4 < 2 else (-1 if t > 4 and main.p2.pos.x - main.p1.pos.x > c[3] else 0), c[2], c[3])[0])
		print("JG   mash  %s" % str(m))
	# standing guard press vs a low must still be hit
	var lo: int = _once(_b("lk", 1), func(_t): return 0, 0, 30.0)[1]
	print("JG stand press vs low: %s" % str(_once(_b("lk", 1), func(t): return 1 if t >= lo - 1 else 0, 0, 30.0)))
	# side switch while holding a direction is not a press
	_setup()
	for t in 30:
		_step(_n(), _n(-1))
	main.p2.pos.x = main.p1.pos.x - 34.0
	main.p1.facing = -1
	var ks := "-"
	for t in 30:
		_step(_b("mp") if t == 0 else _n(), _n(-1))
		if ks == "-": ks = _kind()
	print("JG side switch while holding: %s" % ks)
	# advantage: frames each side is free after the guard
	for jg in [false, true]:
		for mv in ["lp", "mp", "hp", "hk"]:
			var ht: int = _once(_b(mv), func(_t): return 0)[1]
			_setup()
			var f1 := -1
			var f2 := -1
			var x0 := 0.0
			for t in 110:
				var x := 0
				if jg: x = 1 if t >= ht - 1 and t <= ht else 0
				else: x = 1 if t <= ht and t >= ht - 7 else 0
				_step(_b(mv) if t == 20 else _n(), _n(x))
				if t == ht: x0 = main.p2.pos.x
				if t > ht:
					if f1 < 0 and main.p1.is_actionable(): f1 = t
					if f2 < 0 and main.p2.is_actionable(): f2 = t
			print("JGADV st.%s %s attacker adv %+d  slide %.1f" % [mv, "just " if jg else "guard", f2 - f1 - 1, main.p2.pos.x - x0])
	# string: cr.LK > cr.LP. p2 either keeps holding after the first just guard or re-presses for the second
	for mode2 in ["re-press", "keep holding", "release"]:
		_setup(24.0)
		var kinds := []
		var last := 0.0
		var lp_t := -1
		for t in 80:
			var a := _n()
			if t == 20: a = _b("lk", 1)
			if t > 20 and main.p1.move_hit and main.p1.move_name == "cr_lk" and main.p1.state == "attack": a = _b("lp", 1)
			if main.p1.state == "attack" and main.p1.move_name == "cr_lp" and lp_t < 0: lp_t = t
			var x := 1 if t in [22, 23] else 0
			if mode2 == "keep holding" and t >= 22: x = 1
			if mode2 == "re-press" and lp_t >= 0: x = 1
			_step(a, _n(x, 1))
			if main.p2.meter2 != last:
				kinds.append("%+.1f@%d" % [main.p2.meter2 - last, t])
				last = main.p2.meter2
		print("JG string, then %s: sub gains %s (cr.LP began %d)" % [mode2, str(kinds), lp_t])
	# chip can't KO
	for jg in [false, true]:
		var ht: int = _once(fb, func(_t): return 0, 0, 90.0)[1]
		_setup(90.0)
		main.p2.hp = 0.5
		for t in ht + 3:
			_step(fb if t == 20 else _n(), _n((1 if t >= ht - 1 else 0) if jg else (1 if t >= ht - 7 else 0)))
		print("JG chip at 0.5hp %s -> hp %.1f state %s" % ["just" if jg else "guard", main.p2.hp, main.p2.state])
	# training dummy modes
	for g in 4:
		_setup(34.0, true)
		main.tr.settings["guard"] = g
		main.p2.meter2 = 0.0
		var k := "-"
		for t in 30:
			_step(_b("mp") if t == 5 else _n(), _n())
			if k == "-": k = _kind()
		print("JG dummy guard mode %d: %s" % [g, k])
	main.tr.settings["guard"] = 0
	# CPU share of just guards
	for sk in [0.15, 0.65, 1.0]:
		seed(7)
		var cnt := {"JUST": 0, "guard": 0, "HIT": 0, "-": 0}
		for i in 400:
			_setup()
			var cpu = load("res://scripts/ai.gd").new()
			cpu.skill = sk
			main.ai = [null, cpu]
			var k := "-"
			for t in 30:
				_step(_b("hk") if t == 0 else _n(), _n())
				if k == "-": k = _kind()
			cnt[k] += 1
		print("JG cpu skill %.2f %s" % [sk, str(cnt)])
	return true
