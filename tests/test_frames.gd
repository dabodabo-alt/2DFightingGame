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
	var moves := ["st_lp", "st_mp", "st_hp", "st_lk", "st_mk", "st_hk", "cr_lp", "cr_mp", "cr_hp",
		"cr_lk", "cr_mk", "cr_hk", "ov_mp", "upper_l", "upper_m", "upper_h", "fireball", "super"]
	print("FRAMES move | startup(press=1) | hit | block")
	for m in moves:
		var hit := _measure(m, false)
		var blk := _measure(m, true)
		print("FRAMES %s | %s | %s | %s" % [m, int(hit[0]) + 1, hit[1], blk[1]])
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
