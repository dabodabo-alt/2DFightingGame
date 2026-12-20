extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": "", "dash": "", "srhold": false}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _hh(x: int = 0, y: int = 0) -> Dictionary:
	var d := _n(x, y)
	d["hp"] = true
	d["hk"] = true
	d["srhold"] = true
	return d
## HP+HK with the TIME STOP flag (as the CPU sends it: skips the 22 motion)
func _ht() -> Dictionary:
	var d := _hh()
	d["ts"] = true
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(gap: float, sub: float = 100.0) -> void:
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	for t in 3:
		_step(_n(), _n())
	main.p2.pos.x = main.p1.pos.x + gap
	main.p1.meter2 = sub
	main.p2.meter2 = 0.0
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
## pre: directions (as [x, y]) fed one frame each before the HP+HK frame
func _neutral_case(label: String, inp: Dictionary, sub: float, pre: Array = []) -> void:
	_setup(60.0, sub)
	for d in pre:
		_step(_n(d[0], d[1]), _n())
	_step(inp, _n())
	print("TS neutral %s, SUB %.0f: p1 %s %s, SUB after %.1f, p2 frozen %s, freeze %d" % [label, sub, main.p1.state, main.p1.move_name, main.p1.meter2, str(main.p2.frozen), main.freeze])
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	_neutral_case("5+HP+HK", _hh(), 100.0)
	_neutral_case("4+HP+HK", _hh(-1), 100.0)
	_neutral_case("2+HP+HK", _hh(0, 1), 100.0, [[0, 1]])
	_neutral_case("6+HP+HK", _hh(1), 100.0)
	_neutral_case("2,5,2+HP+HK", _hh(0, 1), 100.0, [[0, 1], [0, 0]])
	_neutral_case("2,5,2,5+HP+HK", _hh(), 100.0, [[0, 1], [0, 0], [0, 1], [0, 0]])
	_neutral_case("3,6,3+HP+HK", _hh(1, 1), 100.0, [[1, 1], [1, 0]])
	_neutral_case("2,5x20,2+HP+HK (too slow)", _hh(0, 1), 100.0, [[0, 1]] + [[0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0]])
	_neutral_case("2,5,2+HP+HK", _hh(0, 1), 66.7, [[0, 1], [0, 0]])
	# duration: frames p2 stays frozen (game frames after the flash), p1 recovery
	_setup(60.0)
	_step(_ht(), _n())
	var fl := 0
	while main.freeze > 0:
		_step(_n(), _n()); fl += 1
	var fz := 0
	var p1free := -1
	for t in 200:
		if not main.p2.frozen: break
		_step(_n(), _n())
		fz += 1
		if p1free < 0 and main.p1.is_actionable(): p1free = fz
	print("TS flash %d frames, then p2 frozen %d game frames, p1 can act from frame %d of the stop" % [fl, fz, p1free])
	# p2 attacking when stopped: its active st.HP must not hit
	_setup(40.0)
	var hit := false
	var froze := false
	for t in 120:
		var b := _n()
		if t == 0: b = _n(0, 0, "hp")
		var a := _n()
		if main.p2.state == "attack" and main.p2.move_t == int(main.p2.move["s"]) and not main.p2.frozen and main.p1.is_actionable():
			a = _ht()
		var was: bool = main.p2.frozen
		_step(a, b)
		if (was or main.p2.frozen) and main.p1.state in ["hitstun", "juggle"]: hit = true
		if main.p2.frozen: froze = true
		if froze and not main.p2.frozen: break
	print("TS stop while p2 st.HP is about to hit: stopped %s, p1 hit during stop %s, after release p2 %s move_t %d" % [str(froze), str(hit), main.p2.state, main.p2.move_t])
	# cancel combo: st.MP hits -> HP+HK -> walk in and st.HP x3 / cr.MK ... on the frozen victim
	for blocked in [false, true]:
		_setup(36.0)
		var b0 := _n(1) if blocked else _n()
		var stopped := false
		var hits_in := 0
		var hp0: float = main.p2.hp
		var st0 := ""
		var hit_t := -1
		for t in 200:
			var a := _n()
			var b := _n()
			if blocked: b = _n(1)
			if t == 0: a = _n(0, 0, "mp")
			# real input: 2, 5, 2+HP+HK once st.MP has connected
			if not stopped and main.p1.move_name == "st_mp" and main.p1.move_hit:
				var k: int = t - hit_t if hit_t >= 0 else 0
				if hit_t < 0: hit_t = t
				a = [_n(0, 1), _n(), _hh(0, 1)][mini(k, 2)]
			if main.p1.move_name == "tstop": stopped = true
			if stopped and main.p2.frozen and main.p1.is_actionable():
				if absf(main.p2.pos.x - main.p1.pos.x) > 40.0: a = _n(1)
				else: a = _n(0, 0, ["hp", "mk", "hp"][hits_in % 3])
			var c0: int = main.p2.combo
			_step(a, b)
			if main.p2.frozen and st0 == "": st0 = "%s stun %d" % [main.p2.state, main.p2.stun]
			if main.p2.frozen and main.p2.combo > c0: hits_in += 1
			if stopped and main.tstop == 0 and not main.p2.frozen and t > 20: break
		print("TS cancel from st.MP %s: stopped %s, victim frozen as [%s], hits during stop %d, damage %.1f, p2 after release %s" % ["BLOCKED" if blocked else "HIT", str(stopped), st0, hits_in, hp0 - main.p2.hp, main.p2.state])
	# damage on frozen vs normal: one st.HP
	for frz in [false, true]:
		_setup(30.0)
		if frz:
			main.p2.frozen = true
			main.tstop = 50
			main.tstop_victim = main.p2
		var hp0: float = main.p2.hp
		for t in 20:
			_step(_n(0, 0, "hp") if t == 0 else _n(), _n())
		print("TS st.HP damage on %s opponent: %.2f" % ["FROZEN" if frz else "normal", hp0 - main.p2.hp])
	# throw a frozen opponent
	_setup(30.0)
	main.p2.frozen = true
	main.tstop = 50
	main.tstop_victim = main.p2
	var th := false
	for t in 20:
		var a := _n()
		if t == 0: a["lp"] = true; a["lk"] = true
		_step(a, _n())
		if main.p2.state == "thrown": th = true
	print("TS throw on frozen: thrown %s (p1 %s %s)" % [str(th), main.p1.state, main.p1.move_name])
	# guard: HP+HK in block stun = RESET STRIKE in any direction (held too); 22+HP+HK too
	for mode in ["tap4", "tap6", "hold4", "tap22"]:
		_setup(34.0)
		var res := "-"
		for t in 60:
			var a := _n(-1)
			if mode == "hold4":
				if t == 0: a = _hh(-1)
				else:
					a = _n(-1); a["srhold"] = true
			elif mode == "tap22" and main.p1.state == "blockstun" and res == "-" and main.p1.state_t in [0, 1]:
				a = _n(-1, 1) if main.p1.state_t == 0 else _n(-1)
			elif main.p1.state == "blockstun" and res == "-" and main.p1.state_t == 2:
				a = _hh(1 if mode == "tap6" else -1, 1 if mode == "tap22" else 0)
				res = "pressed"
			_step(a, _n(0, 0, "mp") if t == 3 else _n())
			if main.p1.move_name in ["sub_rev", "tstop"] and not res.begins_with("USED"): res = "USED " + main.p1.move_name
		print("TS guard %s: %s, SUB %.1f" % [mode, res, main.p1.meter2])
	return true
