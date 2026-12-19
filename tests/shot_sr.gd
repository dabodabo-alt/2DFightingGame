extends SceneTree
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var k := 0
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://") + "tests/shots/")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _run(frames: int) -> void:
	for t in frames:
		var a := _n()
		a["x"] = -1
		var b := _n()
		if k == 3: b["mp"] = true
		if main.p1.state == "blockstun" and main.p1.move_name != "sub_rev":
			a["hp"] = true
			a["hk"] = true
		main.inputs = [a, b]
		main._update_game()
		k += 1
	main.queue_redraw()
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		main.set_physics_process(false)
		Loc.set_lang(1)
		main.training = false
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.p2.pos.x = main.p1.pos.x + 34
		main.p1.meter2 = 100.0
		for t in 30:
			main.inputs = [_n(), _n()]
			main._update_game()
		k = 0
		_run(1)
		for q in 60:
			if main.p1.move_name == "sub_rev": break
			_run(1)
		_run(2)
	elif n == 9:
		_save("sr_a.png")
		_run(5)
	elif n == 13:
		_save("sr_b.png")
		_run(14)
	elif n == 17:
		_save("sr_c.png")
		main.training = true
		main.paused = true
		main.cmdlist.open = true
		main.cmdlist.page = 3
		main.queue_redraw()
	elif n == 21:
		_save("sr_cmd.png")
		main.cmdlist.page = 4
		main.queue_redraw()
	elif n == 25:
		_save("sr_cmd2.png")
		main.cmdlist.page = 2
		main.queue_redraw()
	elif n == 29:
		_save("sr_cmd0.png")
		return true
	return false
func _save(f: String) -> void:
	root.get_texture().get_image().save_png(OUT + f)
