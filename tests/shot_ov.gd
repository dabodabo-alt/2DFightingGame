extends SceneTree
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://") + "tests/shots/")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _save(f: String) -> void:
	root.get_texture().get_image().save_png(OUT + f)
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		main.set_physics_process(false)
		Loc.set_lang(1)
		main.training = true
		main.vs_cpu = true
		main._start_match(0, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.tr.settings["dummy"] = 1
		main.p2.pos.x = main.p1.pos.x + 38
		for t in 60: main._update_game()
		_go(16, true)
	elif n == 9:
		_save("ov_a.png")
		_go(12, false)
	elif n == 13:
		_save("ov_b.png")
		main.paused = true
		main.cmdlist.open = true
		main.cmdlist.page = 2
		main.queue_redraw()
	elif n == 17:
		_save("ov_c.png")
		return true
	return false
func _go(k: int, press: bool) -> void:
	for t in k:
		var a := _n()
		if press and t == 0:
			a["mp"] = true
			a["x"] = 1
		main.inputs = [a, _n()]
		main._update_game()
		if main.p1.move_hit: break
	main.queue_redraw()
