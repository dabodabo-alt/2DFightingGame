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
func _go(k: int) -> void:
	for t in k:
		main.inputs = [_n(), _n()]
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
		main.p2.pos.x = main.p1.pos.x + 40
		main.p1.meter2 = 100.0
		var a := _n(); a["mp"] = true; a["mk"] = true
		main.inputs = [a, _n()]
		main._update_game()
		_go(8)
	elif n == 9:
		root.get_texture().get_image().save_png(OUT + "qs_a.png")
		main.training = true
		main.paused = true
		main.cmdlist.open = true
		main.cmdlist.page = 3
		main.queue_redraw()
	elif n == 13:
		root.get_texture().get_image().save_png(OUT + "qs_cmd.png")
		return true
	return false
