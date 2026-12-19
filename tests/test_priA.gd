extends SceneTree
## Priority A checks: prejump, counter hits, wakeup timings / rolls, roll catch, recording.

const Fighter = preload("res://scripts/fighter.gd")
var main
var done := false


func _n(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _btn(b: String, x: int = 0, y: int = 0) -> Dictionary:
	var d := _n(x, y)
	d[b] = true
	return d


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _setup(training: bool = false) -> void:
	main.vs_cpu = training
	main.training = training
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.pos = Vector2(240, 0)
	main.p2.pos = Vector2(266, 0)
	main.p1.facing = 1
	main.p2.facing = -1
	main.inputs = [_n(), _n()]
	for k in 5:
		main._update_game()


func _step(i0: Dictionary, i1: Dictionary) -> void:
	main.inputs = [i0, i1]
	main._update_game()
	while main.hitstop > 0 or main.freeze > 0:
		main.inputs = [_n(i0["x"], i0["y"]), _n(i1["x"], i1["y"])]
		main._update_game()


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.set_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	_t_prejump()
	_t_counter()
	_t_wakeup()
	_t_catch()
	_t_record()
	return true


func _t_prejump() -> void:
	_setup()
	var p1 = main.p1
	var air_at := -1
	for t in range(1, 12):
		_step(_n(0, -1), _n())
		if p1.airborne and air_at < 0:
			air_at = t
	print("PREJUMP airborne on frame %d (expect 5)" % air_at)
	# simultaneous cr.LK (4F) / throw (5F) against a jump
	for what in ["cr_lk", "throw"]:
		_setup()
		var i1 := _btn("lk", 0, 1) if what == "cr_lk" else _n()
		if what == "throw":
			i1["lp"] = true
			i1["lk"] = true
		var hit := false
		for t in range(1, 30):
			_step(_n(0, -1) if t > 0 else _n(), i1 if t == 1 else _n())
			if main.p1.state in ["hitstun", "juggle", "thrown"]:
				hit = true
		print("PREJUMP vs simultaneous %s: jumper %s" % [what, "HIT" if hit else "escaped"])


func _t_counter() -> void:
	for c in [["idle", -1], ["startup", 2], ["active", 7], ["recovery", 15]]:
		_setup()
		var p1 = main.p1
		var p2 = main.p2
		if c[1] >= 0:
			p2._start_move("st_hp")
			p2.move_t = c[1]
		main._apply_attack(p1, p2, Fighter.MOVES["st_lp"], p2.pos, 1, false, "?")
		# st_lp starts from p1's normal; _apply_attack checks a.move_name for leniency
		print("COUNTER victim %-9s -> stun %d  disp %s  hp %.2f" % [c[0], p2.stun, main.counter_disp[0]["k"], p2.hp])
	for setting in [1, 2]:
		_setup(true)
		main.tr.settings["counter"] = setting
		main._apply_attack(main.p1, main.p2, Fighter.MOVES["st_lp"], main.p2.pos, 1, false, "?")
		print("FORCED counter=%d idle dummy -> stun %d disp %s" % [setting, main.p2.stun, main.counter_disp[0]["k"]])
	# advantage via real input: p1 st.mp hits p2 during p2's whiffed st.hk recovery
	for kind in ["normal", "sc"]:
		_setup()
		var p1 = main.p1
		var p2 = main.p2
		if kind == "sc":
			p2._start_move("st_hk")
			p2.move_t = 13
		_step(_btn("mp"), _n())
		var t := 0
		var a_free := -1
		var v_free := -1
		while t < 80 and (a_free < 0 or v_free < 0):
			t += 1
			if a_free < 0 and p1.is_actionable():
				a_free = t
			if v_free < 0 and p2.is_actionable() and p2.combo == 0 and t > 2:
				v_free = t
			_step(_n(), _n())
		print("ADV st.mp on %s: victim free - attacker free = %d" % [kind, v_free - a_free - 1])


func _knock_down(v, dir: int) -> int:
	v.apply_hit(dir, 1.0, 0, 0.0, true)
	var n := 0
	while v.state != "down" and n < 120:
		_step(_n(), _n())
		n += 1
	return n


func _t_wakeup() -> void:
	for kind in ["none", "quick", "back", "fwd", "hard"]:
		_setup()
		var p1 = main.p1
		var p2 = main.p2
		p2.pos.x = 300
		p1.pos.x = 260
		_knock_down(p2, 1)
		if kind == "hard":
			p2.no_tech = true
		p1.pos.x = p2.pos.x - 26
		var x0: float = p2.pos.x
		var side0 := signf(p2.pos.x - p1.pos.x)
		var t := 0
		var crossed_at := -1
		while not p2.is_actionable() and t < 120:
			t += 1
			var i1 := _n()
			if t == 3 and kind != "none":
				var hx := 0
				if kind == "back":
					hx = 1
				elif kind == "fwd":
					hx = -1
				i1 = _btn("lp", hx, 0)
				i1["lk"] = true
			_step(_n(), i1)
			if crossed_at < 0 and signf(p2.pos.x - p1.pos.x) != side0:
				crossed_at = t
		print("WAKEUP %-5s actionable %dF after landing, moved %.1f, crossed %s, faces opp %s" % [kind, t, p2.pos.x - x0,
			str(crossed_at), str(p2.facing == (1 if p1.pos.x > p2.pos.x else -1))])


func _t_catch() -> void:
	var res := []
	for d in range(-8, 13):
		_setup()
		var p1 = main.p1
		var p2 = main.p2
		p2.pos.x = 450
		p1.pos.x = 420
		_knock_down(p2, 1)
		p1.pos.x = p2.pos.x - 26
		var roll_t := 9
		var caught := false
		var swapped := false
		for t in range(1, 70):
			var i1 := _n()
			if t == roll_t:
				i1 = _btn("lp", -1, 0)
				i1["lk"] = true
			var i0 := _n()
			if t == roll_t + d:
				i0["dash"] = "b"
			_step(i0, i1)
			if p2.roll_caught or p2.state == "roll_caught":
				caught = true
			if p2.pos.x < p1.pos.x:
				swapped = true
		res.append("%d:%s%s" % [d, "C" if caught else "-", "x" if swapped else "="])
	print("CATCH offset:caught/swapped(x)  ", " ".join(res))
	for where in ["mid", "corner"]:
		_setup()
		var a = main.p1
		var r = main.p2
		r.pos.x = 450 if where == "mid" else 500
		a.pos.x = 420
		_knock_down(r, 1)
		if where == "corner":
			r.pos.x = 30
			a.pos.x = 56
			a.facing = -1
			r.facing = 1
		else:
			a.pos.x = r.pos.x - 26
		var a0: float = a.pos.x
		var t := 0
		var af := -1
		var rf := -1
		var min_gap := 999.0
		while t < 120 and rf < 0:
			t += 1
			var i1 := _n()
			var i0 := _n()
			if t == 3:
				i1 = _btn("lp", 1 if where == "corner" else -1, 0)
				i1["lk"] = true
			if t == 14:
				i0["dash"] = "b"
			_step(i0, i1)
			min_gap = minf(min_gap, (a.pos.x - r.pos.x) * (1.0 if where == "mid" else -1.0))
			if af < 0 and t > 14 and a.is_actionable():
				af = t
			if rf < 0 and r.is_actionable():
				rf = t
		print("CATCH %s: backstepper moved %.1f, min gap %.1f (never swapped: %s), free %d vs roller %d -> advantage +%d" % [
			where, a.pos.x - a0, min_gap, str(min_gap > 0.0), af, rf, rf - af])


func _t_record() -> void:
	_setup(true)
	var tr = main.tr
	tr.toggle_record()
	tr.toggle_record()
	for t in range(1, 21):
		var i0 := _n(-1, 0)       # P1's keys walk the dummy (screen left = toward p1 -> forward for p2)
		if t == 10:
			i0 = _btn("mp", -1, 0)
		_step(i0, _n())
	tr.toggle_record()
	print("RECORD frames %d, state %d" % [tr.rec.size(), tr.rec_state])
	main._training_reset()
	var x0: float = main.p2.pos.x
	print("PLAY ", tr.toggle_play())
	var did := ""
	for t in range(1, 30):
		_step(_n(), _n())
		if main.p2.state == "attack" and did == "":
			did = main.p2.move_name + " at t=" + str(t)
	print("PLAYBACK dummy moved %.1f, attack %s, play_on %s" % [main.p2.pos.x - x0, did, str(tr.play_on)])
