extends SceneTree
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
func _n(x: int = 0, b: String = "") -> Dictionary:
	var d := {"x": x, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://") + "tests/shots/")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _go(k: int, a: Dictionary = {}) -> void:
	for t in k:
		main.inputs = [a if not a.is_empty() else _n(), _n()]
		main._update_game()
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
		_go(30)
		main.p2.pos.x = main.p1.pos.x + 36
		main.p1.meter2 = 100.0
		_go(1, _n(0, "mp"))
		for t in 20:
			if main.p1.move_hit: break
			_go(1)
		var a := _n(); a["hp"] = true; a["hk"] = true
		_go(1, a)
		_go(10)
	elif n == 9:
		root.get_texture().get_image().save_png(OUT + "ts_flash.png")
		_go(45)
	elif n == 13:
		root.get_texture().get_image().save_png(OUT + "ts_stop.png")
		return true
	return false
