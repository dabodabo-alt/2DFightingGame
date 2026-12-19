extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": "", "dash": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _sr(x: int = 0) -> Dictionary:
	var d := _n(x)
	d["hp"] = true
	d["hk"] = true
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(gap: float) -> void:
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + gap
	main.p1.meter2 = 100.0
func _step(a: Dictionary, b: Dictionary) -> void:
	if a.get("hp", false) and a.get("hk", false): a["x"] = main.p1.facing
	main.inputs = [a, b]
	main._update_game()
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	# 1) p2 st.MP, p1 blocks then RESET STRIKE during block stun -> hits p2's recovery
	_setup(34.0)
	var press := -1
	var act := -1
	var real := 0
	var gclk0 := 0
	var kd_t := -1
	var f1 := -1
	var f2 := -1
	var dashed := false
	var dash_free := -1
	for t in 400:
		var a := _n(-1)
		var b := _n()
		if t == 3: b = _n(0, 0, "mp")
		if press < 0 and main.p1.state == "blockstun":
			a = _sr()
			press = main.p1.anim_t
			print("SR press in blockstun: SUB %.1f -> " % main.p1.meter2, "")
		if press >= 0 and main.p1.is_actionable() and not dashed:
			a = _n()
			a["dash"] = "f"
			dashed = true
		_step(a, b)
		if press >= 0 and main.p1.move_name == "sub_rev" and t < 300 and main.p1.meter2 < 99: pass
		if kd_t < 0 and main.p2.state == "juggle":
			kd_t = t
			act = main.p1.move_t + 1
		if dashed and dash_free < 0 and main.p1.is_actionable(): dash_free = main.p1.anim_t
		if f2 < 0 and kd_t >= 0 and main.p2.is_actionable(): f2 = main.p1.anim_t
		if dash_free >= 0 and f2 >= 0: break
	print("SR startup %dF (SF count), SUB after %.1f, p2 hp %.1f, p2 no_tech %s" % [act, main.p1.meter2, main.p2.hp, str(main.p2.no_tech)])
	print("SR after hit + one forward dash: adv %+d (p1 view), gap %.1f" % [f2 - dash_free - 1, absf(main.p2.pos.x - main.p1.pos.x)])
	# 2) blocked: p1 forced into block stun, p2 holding back
	_setup(34.0)
	main.p1.set_state("blockstun")
	main.p1.stun = 10
	var g1 := -1
	var g2 := -1
	var blocked := false
	for t in 80:
		var a := _sr() if t == 0 else _n()
		_step(a, _n(1))
		if main.p2.state == "blockstun": blocked = true
		if blocked and g2 >= 0 and g1 >= 0: break
		if blocked:
			if g1 < 0 and main.p1.is_actionable(): g1 = main.p1.anim_t
			if g2 < 0 and main.p2.is_actionable():
				g2 = main.p1.anim_t
				print("SR   gap when the blocker is free: %.1f" % absf(main.p2.pos.x - main.p1.pos.x))
	print("SR blocked: %s  adv %+d  gap %.1f  (throw range 48)" % [str(blocked), g2 - g1 - 1, absf(main.p2.pos.x - main.p1.pos.x)])
	# 3) strike invincible vs a jab pressed at the same time
	_setup(30.0)
	main.p1.set_state("blockstun")
	main.p1.stun = 10
	for t in 40:
		_step(_sr() if t == 0 else _n(), _n(0, 0, "lp") if t == 0 else _n())
	print("SR vs simultaneous jab: p1 hp %.1f p2 state %s" % [main.p1.hp, main.p2.state])
	print("SR throwable during startup: checked below")
	_setup(30.0)
	main.p1.set_state("blockstun")
	main.p1.stun = 10
	_step(_sr(), _n())
	print("SR throwable() on move frame %d: %s, strike_inv %d" % [main.p1.move_t, str(main.p1.throwable()), main.p1.strike_inv])
	# 4) super projectile beats it, normal fireball passes through
	for sup in [false, true]:
		_setup(120.0)
		main.p2.meter = 100.0
		var pressed := false
		var res := "-"
		for t in 120:
			var b := _n()
			if t == 3:
				b["special"] = "super" if sup else "fireball"
				b["str"] = "m"
			var a := _n()
			if not pressed:
				for pr in main.projectiles:
					if absf(float(pr["x"]) - main.p1.pos.x) < 27.0:
						main.p1.set_state("blockstun")
						main.p1.stun = 10
						a = _sr()
						pressed = true
			_step(a, b)
			if pressed and res == "-" and main.p1.state in ["hitstun", "juggle"]: res = "p1 HIT on move frame %d (strike_inv %d)" % [main.p1.move_t, main.p1.strike_inv]
		if res == "-": res = "passes through" if pressed else "no press"
		print("SR vs %s: %s" % ["super" if sup else "fireball", res])
	# 5) airborne opponent: no hit
	_setup(40.0)
	main.p1.set_state("blockstun")
	main.p1.stun = 30
	var hit := false
	for t in 60:
		var b := _n(0, -1) if t == 0 else _n()
		var a := _sr() if t == 6 else _n()
		_step(a, b)
		if main.p2.state in ["juggle", "hitstun", "blockstun"]: hit = true
	print("SR vs jumping opponent: hit %s" % str(hit))
	# 6) no gauge -> st.HP after block stun, gauge 1 stock -> works
	_setup(34.0)
	main.p1.meter2 = 30.0
	main.p1.set_state("blockstun")
	main.p1.stun = 4
	var seen := []
	for t in 20:
		_step(_sr() if t == 0 else _n(), _n())
		if main.p1.move_name != "" and not (main.p1.move_name in seen): seen.append(main.p1.move_name)
	print("SR with SUB 30: %s" % str(seen))
	# 7) not in neutral, yes on wakeup
	_setup(34.0)
	for t in 20: _step(_sr() if t == 2 else _n(), _n())
	print("SR in neutral -> %s, SUB %.1f" % [main.p1.move_name, main.p1.meter2])
	_setup(34.0)
	main.p1.set_state("getup")
	main.p1.state_t = 10
	for t in 20:
		_step(_sr() if t == 2 else _n(), _n())
	print("SR on wakeup -> %s" % main.p1.move_name)
	# 8) slow motion length (real frames from press to the end of the move)
	_setup(34.0)
	main.p1.set_state("blockstun")
	main.p1.stun = 10
	var n := 0
	var gsteps := 0
	var last: int = main.p1.anim_t
	for t in 80:
		_step(_sr() if t == 0 else _n(), _n(1))
		n += 1
		if main.p1.anim_t != last: gsteps += 1
		last = main.p1.anim_t
		if main.p1.is_actionable(): break
	print("SR whole move: %d real frames for %d game frames" % [n, gsteps])
	return true
