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
	main.world.queue_redraw()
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
		_run(3)
	elif n == 9:
		print("A slowmo=%d gray=%.2f move_t=%d" % [main.slowmo, main.gray, main.p1.move_t])
		_save("slow_a.png")
		_run(12)
	elif n == 13:
		print("B slowmo=%d gray=%.2f move_t=%d" % [main.slowmo, main.gray, main.p1.move_t])
		_save("slow_b.png")
		_run(10)
	elif n == 17:
		print("C slowmo=%d gray=%.2f move_t=%d" % [main.slowmo, main.gray, main.p1.move_t])
		_save("slow_c.png")
		_run(3)
	elif n == 21:
		print("D slowmo=%d gray=%.2f move_t=%d" % [main.slowmo, main.gray, main.p1.move_t])
		_save("slow_d.png")
		return true
	return false
func _save(f: String) -> void:
	root.get_texture().get_image().save_png(OUT + f)
