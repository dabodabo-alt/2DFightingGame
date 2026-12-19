extends SceneTree
## Priority B checks: reversal move, start position, rounds / time options, key config events, CPU level.
## Never calls Config.save_all (the real user settings file is left alone).

const Config = preload("res://scripts/config.gd")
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


func _training() -> void:
	main.vs_cpu = true
	main.training = true
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.inputs = [_n(), _n()]


func _step() -> void:
	main.inputs = [_n(), _n()]
	main._update_game()
	while main.hitstop > 0 or main.freeze > 0:
		main._update_game()


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	# --- reversal
	for mv in [0, 10, 12, 15, 17, 18]:
		_training()
		var tr = main.tr
		tr.settings["wake"] = 5
		tr.settings["rev_move"] = mv
		main.p2.meter = 100.0
		var p2 = main.p2
		p2.apply_hit(1, 1.0, 0, 0.0, true)
		var t := 0
		while p2.state != "down" and t < 200:
			_step()
			t += 1
		var land := t
		var started := ""
		var at := -1
		var free_at := -1
		while t < land + 80:
			_step()
			t += 1
			if free_at < 0 and (p2.is_actionable() or p2.state == "attack"):
				free_at = t - land
			if p2.state == "attack" and started == "":
				started = p2.move_name
				at = t - land
		print("REVERSAL %-11s -> started %-9s at %dF after landing (free at %d)" % [tr.REVERSAL_LABELS[mv], started, at, free_at])
	# --- start position
	for sp in 5:
		_training()
		main.tr.settings["start_pos"] = sp
		main._training_reset()
		print("STARTPOS %d: p1 %.0f (face %d)  p2 %.0f (face %d)  cam %.0f" % [sp, main.p1.pos.x, main.p1.facing, main.p2.pos.x, main.p2.facing, main.cam.x])
	# --- rounds / time
	Config.rounds_idx = 0
	Config.time_idx = 3
	main.vs_cpu = false
	main.training = false
	main._start_match(0, 1)
	print("TIME no limit -> timer %d" % main.timer)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.hp = 0.0
	var n := 0
	while main.mode != "matchend" and n < 1500:
		main.inputs = [_n(), _n()]
		main._update_game()
		n += 1
	print("ROUNDS 1 to win -> mode %s after round %d, p1 wins %d" % [main.mode, main.round_num, main.p1.wins])
	Config.rounds_idx = 1
	Config.time_idx = 2
	# --- CPU level
	for lv in [1, 3, 5]:
		Config.cpu_level = lv
		print("CPU LEVEL %d -> skill %.2f" % [lv, main._new_ai().skill])
	Config.cpu_level = 3
	# --- key config events (rebind P1 light punch to Q, then restore defaults)
	var kc = main.kc
	kc.open()
	for i in 6:   # rows: player, controller, up, down, left, right, lp
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = KEY_DOWN
		kc.on_event(e)
	var ok := InputEventKey.new()
	ok.pressed = true
	ok.physical_keycode = KEY_ENTER
	kc.on_event(ok)
	kc.update()
	kc.update()
	var q := InputEventKey.new()
	q.pressed = true
	q.physical_keycode = KEY_Q
	kc.on_event(q)
	print("KEYCFG row %d waiting %s -> P1 lp keys %s" % [kc.idx, str(kc.waiting), str(Config.keys[0]["lp"])])
	var pb := InputEventJoypadButton.new()
	pb.pressed = true
	pb.button_index = JOY_BUTTON_LEFT_SHOULDER
	kc.on_event(ok)
	kc.update()
	kc.update()
	kc.on_event(pb)
	print("KEYCFG pad lp -> %s" % Config.pad_name(int(Config.pad[0]["lp"])))
	Config.reset_keys(0)
	kc.active = false
	print("KEYCFG reset -> P1 lp keys %s pad %s" % [str(Config.keys[0]["lp"]), Config.pad_name(int(Config.pad[0]["lp"]))])
	return true
