extends SceneTree
const TR = preload("res://scripts/training.gd")
var main
var done := false
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _key(p: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_S
	e.keycode = KEY_S
	e.pressed = p
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main._poll()
	_key(true)
	var at := []
	for f in 50:
		main._poll()
		if main.inputs[0]["down"]: at.append(f)
	_key(false)
	main._poll()
	print("REPEAT ticks/s %d, down fires on frames %s" % [Engine.physics_ticks_per_second, str(at)])
	for g in 4:
		main.training = true
		main.vs_cpu = true
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.tr.settings["guard"] = g
		main.p2.pos.x = main.p1.pos.x + 34
		var res := []
		var ser := ""
		for t in 130:
			var a := _n()
			if t in [5, 45, 85]: a["lp"] = true
			main.inputs = [a, _n()]
			main._update_game()
			var v = main.p2
			var k := ""
			if v.state == "hitstun": k = "HIT"
			elif v.state == "blockstun": k = "JUST" if int(main.counter_disp[1]["t"]) > 0 else "guard"
			if k != "" and ser == "": res.append(k)
			ser = k
			main.p2.pos.x = main.p1.pos.x + 34
		print("DUMMY %s -> %s" % [TR.ITEMS[1][2][g], str(res)])
	return true
