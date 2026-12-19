extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": "", "dash": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _ps(x: int = 1, y: int = 0) -> Dictionary:
	var d := _n(x, y)
	d["mp"] = true
	d["mk"] = true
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
func _step(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()
# p1 presses `first` on frame 0; returns [x travelled, frames until actionable, sides swapped, first state]
func _run(gap: float, first: Dictionary, second = null, p2act: Callable = Callable()) -> Array:
	_setup(gap)
	var x0: float = main.p1.pos.x
	var st := ""
	var free := -1
	for t in 80:
		var a: Dictionary = _n()
		if t == 0: a = first
		if t == 1 and second != null: a = second
		var b: Dictionary = _n()
		if p2act.is_valid(): b = p2act.call(t)
		_step(a, b)
		if t <= 2 and st == "" and main.p1.state != "idle": st = main.p1.state + ":" + main.p1.move_name
		if t == 1 and main.p1.state == "qstep": st = "qstep"
		if t > 0 and free < 0 and main.p1.is_actionable(): free = t
	return [main.p1.pos.x - x0, free, (main.p2.pos.x - main.p1.pos.x) < 0.0, st]
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	var r := _run(34.0, _ps())
	print("PS forward at gap 34: moved %.1f, actionable after %dF, passed through %s, SUB %.1f, state %s" % [r[0], r[1], str(r[2]), main.p1.meter2, r[3]])
	r = _run(120.0, _ps())
	print("PS forward at gap 120: moved %.1f, actionable after %dF, passed %s" % [r[0], r[1], str(r[2])])
	r = _run(34.0, _ps(-1))
	print("PS back: moved %.1f, actionable after %dF" % [r[0], r[1]])
	for xy in [[0, 0], [0, -1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
		_setup(34.0)
		_step(_ps(xy[0], xy[1]), _n())
		print("PS dir x%d y%d + MP+MK: %s %s, SUB %.1f" % [xy[0], xy[1], main.p1.state, main.p1.move_name, main.p1.meter2])
	r = _run(34.0, _n(1, 0, "mp"), _n(1, 0, "mk"))
	print("PS MP then MK 1F later: moved %.1f, passed %s, SUB %.1f" % [r[0], str(r[2]), main.p1.meter2])
	_setup(34.0, 50.0)
	_step(_ps(), _n())
	print("PS with SUB 50: state %s move %s, SUB %.1f" % [main.p1.state, main.p1.move_name, main.p1.meter2])
	# invincibility: p2 attacks / throws timed into the moving frames, and into the recovery
	for k in [["hp", 1], ["hp", 5], ["lplk", 1], ["lplk", 3]]:
		_setup(30.0)
		var hit := false
		var thrown := false
		for t in 60:
			var b := _n()
			if t == k[1]:
				if k[0] == "lplk":
					b["lp"] = true
					b["lk"] = true
				else:
					b = _n(0, 0, k[0])
			_step(_ps() if t == 0 else _n(), b)
			if main.p1.state in ["hitstun", "juggle"]: hit = true
			if main.p1.state == "thrown": thrown = true
		print("PS vs p2 %s pressed on frame %d: p1 hit %s thrown %s, p1 hp %.1f" % [k[0], k[1], str(hit), str(thrown), main.p1.hp])
	# windup (frames 1-3) is not invincible: p2's st.LP / throw timed to land there
	for k in ["lp", "lplk"]:
		_setup(30.0)
		var hit := false
		var thrown := false
		var first := -1
		for t in 40:
			var b := _n()
			if t == 0:
				if k == "lplk":
					b["lp"] = true; b["lk"] = true
				else:
					b = _n(0, 0, k)
			_step(_ps() if t == 2 else _n(), b)
			if main.p1.state in ["hitstun", "juggle"]: hit = true
			if main.p1.state == "thrown": thrown = true
		print("PS windup vs p2 %s: hit %s thrown %s, p1 state %s" % [k, str(hit), str(thrown), main.p1.state])
	# recovery punish: a step that ends in front of p2, then p2 attacks / throws during the recovery
	for k in ["hp", "lplk"]:
		_setup(108.0)
		var rec_hit := false
		var rec_thr := false
		var rec_frames := 0
		var gap_end := 0.0
		for t in 60:
			var b := _n()
			if main.p1.state == "qstep" and main.p1.state_t == 17:
				gap_end = absf(main.p2.pos.x - main.p1.pos.x)
				if k == "lplk":
					b["lp"] = true; b["lk"] = true
				else:
					b = _n(0, 0, k)
			_step(_ps() if t == 0 else _n(), b)
			if main.p1.state == "qstep" and main.p1.invuln == 0: rec_frames += 1
			if main.p1.state in ["hitstun", "juggle"]: rec_hit = true
			if main.p1.state == "thrown": rec_thr = true
		print("PS recovery (gap at end %.1f): %d vulnerable frames, p2 %s -> hit %s thrown %s" % [gap_end, rec_frames, k, str(rec_hit), str(rec_thr)])
	# fireball
	_setup(150.0)
	main.p2.facing = -1
	var fb_hit := false
	var stepped := false
	for t in 120:
		var b := _n()
		if t == 0: b["special"] = "fireball"; b["str"] = "h"
		var a := _n()
		if not stepped and main.projectiles.size() > 0 and absf(float(main.projectiles[0]["x"]) - main.p1.pos.x) < 40.0:
			a = _ps(); stepped = true
		_step(a, b)
		if main.p1.state in ["hitstun", "juggle"]: fb_hit = true
	print("PS through fireball: stepped %s hit %s hp %.1f" % [str(stepped), str(fb_hit), main.p1.hp])
	# CPU uses it against fireballs
	var uses := 0
	for trial in 40:
		_setup(170.0)
		main.ai = [main._new_ai(), null]
		main.ai[0].skill = 1.0
		for t in 90:
			var b := _n()
			if t == 2: b["special"] = "fireball"; b["str"] = "m"
			main.inputs = [_n(), b]
			main._update_game()
			if main.p1.state == "qstep": uses += 1; break
	print("PS CPU vs fireball (skill 1, SUB full): stepped in %d of 40" % uses)
	return true
