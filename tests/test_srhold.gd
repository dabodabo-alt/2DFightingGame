extends SceneTree
var main
var done := false
func _n(x: int = 0, y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": "", "srhold": false}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(sub: float) -> void:
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + 34
	main.p1.meter2 = sub
func _step(a: Dictionary, b: Dictionary) -> void:
	if a.get("hp", false) and a.get("hk", false): a["x"] = main.p1.facing
	main.inputs = [a, b]
	main._update_game()
## p1 knocked down; `mode`: hold = press HP+HK at frame 5 and keep holding, tap = press once, none
func _down(sub: float, mode: String) -> String:
	_setup(sub)
	main.p1.apply_hit(1, 1.0, 0, 0.0, true)
	var land := -1
	var free := -1
	var first := ""
	for t in 200:
		var a := _n()
		if mode in ["hold", "tap"] and (t == 5 or (mode == "hold" and t > 5)):
			a["srhold"] = true
			if t == 5:
				a["hp"] = true
				a["hk"] = true
		if mode == "taplate" and land >= 0 and t == land + 44:
			a["hp"] = true
			a["hk"] = true
		if mode == "lplk" and land >= 0 and t == land + 2:
			a["lp"] = true
			a["lk"] = true
		_step(a, _n())
		if land < 0 and main.p1.state == "down": land = t
		if land >= 0 and free < 0 and (main.p1.is_actionable() or main.p1.state == "attack"):
			free = t
			first = main.p1.move_name if main.p1.state == "attack" else main.p1.state
			if first == "idle" and mode == "hold": first = "idle, next frame: (see SUB)"
		if free >= 0 and t > free + 3: break
	var used: bool = main.p1.meter2 < sub - 1.0
	return ("STRIKE " if used else "no strike ") + "free %d F after landing, first: %s, rise %s, SUB %.0f" % [free - land, first, main.p1.rise_kind if main.p1.rise_kind != "" else "-", main.p1.meter2]
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	print("HOLD down, no input:        %s" % _down(100.0, "none"))
	print("HOLD down, hold HP+HK:      %s" % _down(100.0, "hold"))
	print("HOLD down, tap HP+HK:       %s" % _down(100.0, "tap"))
	print("HOLD down, tap late (getup):%s" % _down(100.0, "taplate"))
	print("HOLD down, hold, SUB 20:    %s" % _down(20.0, "hold"))
	print("HOLD down, LP+LK after land:%s" % _down(100.0, "lplk"))
	# guard: hold HP+HK before the hit arrives, while holding back
	for sub in [100.0, 20.0]:
		_setup(sub)
		var res := "-"
		for t in 60:
			var a := _n(-1)
			a["srhold"] = true   # already held (pressed earlier)
			_step(a, _n(0, 0, "mp") if t == 3 else _n())
			if main.p1.move_name == "sub_rev" and res == "-": res = "RESET STRIKE in state frame, p2 %s" % main.p2.state
			if t == 2: res = res if res != "-" else "-"
		print("HOLD guard, held from before the hit, SUB %.0f: %s, p1 state %s" % [sub, res, main.p1.state])
	# guard: tap HP+HK k frames before the block stun starts (while walking back)
	for k in [1, 4, 8, 10, 12]:
		_setup(100.0)
		main.p2.pos.x = main.p1.pos.x + 34
		var bs := -1
		for t in 40:
			_step(_n(-1 if t >= 18 else 0), _n(0, 0, "mp") if t == 20 else _n())
			if main.p1.state == "blockstun":
				bs = t
				break
		_setup(100.0)
		var res2 := "-"
		for t in 60:
			var a := _n(-1 if t >= 18 else 0)
			if t == bs - k:
				a["hp"] = true
				a["hk"] = true
			_step(a, _n(0, 0, "mp") if t == 20 else _n())
			if main.p1.move_name == "sub_rev" and res2 == "-": res2 = "STRIKE"
		print("HOLD guard, tap %d F before block stun (t=%d): %s (first move %s)" % [k, bs, res2, main.p1.move_name])
	return true
