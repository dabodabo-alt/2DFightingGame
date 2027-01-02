extends SceneTree
## Renders title / options / select / training menu / fight HUD in each language and saves PNGs.

const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var shots := []


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	DirAccess.make_dir_recursive_absolute(OUT)
	for l in 4:
		for scr in ["fight"]:
			shots.append([l, scr])


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	var i := (n - 5) / 8
	var phase := (n - 5) % 8
	if i >= shots.size():
		return true
	var l: int = shots[i][0]
	var scr: String = shots[i][1]
	if phase == 0:
		main.set_physics_process(false)
		Loc.set_lang(l)
		main.paused = false
		main.training = false
		main.kc.active = false
		match scr:
			"cmd":
				main.training = true
				main.vs_cpu = true
				main._start_match(0, 1)
				main.paused = true
				main.cmdlist.open = true
				main.cmdlist.page = 0
			"keycfg":
				main.mode = "title"
				main.kc.open()
				main.kc.idx = 6
			"title":
				main.mode = "title"
				main.menu_page = "home"
				main.menu_idx = 0
			"options":
				main.mode = "options"
				main.opt_idx = 4
			"select":
				main.vs_cpu = true
				main.mode = "select"
				main.sel_done = [false, false]
				main.sel_row = 1
			"tmenu":
				main.training = true
				main.vs_cpu = true
				main._start_match(0, 1)
				main.paused = true
				main.tr.menu_page = "dummy"
				main.tr.menu_idx = 4
				main.tr.settings["wake"] = 5
			"fight":
				main.vs_cpu = false
				main._start_match(0, 1)
				main.p1.meter = 75.0
				main.p1.meter2 = 50.0
				main.p2.meter = 100.0
				main.p2.meter2 = 80.0
				main.counter_disp[0] = {"k": "sc", "t": 60}
				main.combo_disp[0] = {"n": 3, "t": 60}
				main._announce("THROW TECH", 60, 2, 70.0)
		main.queue_redraw()
	elif phase == 6:
		var img := root.get_texture().get_image()
		img.save_png(OUT + "%d_%s.png" % [l, scr])
	return false
