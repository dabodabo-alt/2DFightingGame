extends SceneTree
## Measures real startup / advantage of every move by running main.gd's game loop.
## Run: Godot --headless --path <project> -s <this file>

var main


func _neutral(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


var done := false


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.set_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false}
	for pair in [["cr_lp", "st_lp", 0], ["cr_lp", "st_lp", 1], ["st_lp", "cr_lk", 0], ["cr_mp", "st_lp", 1], ["cr_lp", "st_lk", 0]]:
		print("LINK %s -> %s (pressed %d frame(s) late): %s" % [pair[0], pair[1], pair[2], _link(pair[0], pair[1], pair[2])])
	return true


## Returns [startup, advantage, total] ; advantage = frames p1 can act before p2.
func _measure(mname: String, block: bool) -> Array:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	var p1 = main.p1
	var p2 = main.p2
	var dist := 26.0 if not mname.begins_with("upper") else 22.0
	if mname == "fireball" or mname == "super":
		dist = 40.0
	p1.pos = Vector2(-dist / 2.0, 0)
	p2.pos = Vector2(dist / 2.0, 0)
	p1.facing = 1
	p2.facing = -1
	var low: bool = MOVES_LOW.has(mname)
	var i2 := _neutral(1 if block else 0, 1 if (block and low) else 0)
	main.inputs = [_neutral(), i2]
	for k in 10:
		main._update_game()
	if mname.begins_with("upper"):
		p1.move_str = mname.substr(6, 1)
	elif mname == "fireball":
		p1.move_str = "m"
	elif mname == "super":
		p1.meter = 100.0
	p1._start_move(mname)
	var startup := -1
	var f1 := -1
	var f2 := -1
	var kd := false
	for t in range(1, 240):
		main.inputs = [_neutral(), i2]
		main._update_game()
		if startup < 0 and p2.state in ["hitstun", "blockstun", "juggle", "down"]:
			startup = t
		if p2.state in ["juggle", "down"]:
			kd = true
		if f1 < 0 and p1.is_actionable():
			f1 = t
		if startup > 0 and f2 < 0 and p2.is_actionable():
			f2 = t
		if f1 > 0 and (f2 > 0 or kd) and t > f1 + 5:
			break
	var adv = "KD" if kd else (str(f2 - f1) if f2 > 0 and f1 > 0 else "?")
	return [startup, adv, f1 - 1]


const MOVES_LOW := {"cr_lk": 1, "cr_mk": 1, "cr_hk": 1}


func _link(first: String, second: String, late: int) -> String:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	var p1 = main.p1
	var p2 = main.p2
	p1.pos = Vector2(-13, 0)
	p2.pos = Vector2(13, 0)
	p1.facing = 1
	p2.facing = -1
	main.inputs = [_neutral(), _neutral()]
	for k in 10:
		main._update_game()
	p1._start_move(first)
	var hits := 0
	var max_combo := 0
	var second_hit := false
	var was_stun := false
	var free_t := -1
	var started := false
	for t in range(1, 200):
		main.inputs = [_neutral(), _neutral()]
		if not started and p1.is_actionable():
			if free_t < 0:
				free_t = t
			if t - free_t >= late:
				p1._start_move(second)
				started = true
		main._update_game()
		max_combo = maxi(max_combo, p2.combo)
		if started and p1.move_name == second and p1.move_hit:
			second_hit = true
		var stun: bool = p2.state in ["hitstun", "juggle"]
		if stun and not was_stun:
			hits += 1
		if p2.is_actionable() and hits > 0 and (started or hits >= 2):
			break
		was_stun = stun
	if not second_hit:
		return "second move did not connect"
	return "COMBO (%d hits)" % max_combo if max_combo >= 2 else "hit but not a combo (blocked/recovered first) max_combo=%d" % max_combo
