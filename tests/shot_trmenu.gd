extends SceneTree
## トレーニング設定の全ページ × 4言語: trmenu_<言語>_<ページ>.png（ウィンドウを出して実行）
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
const PG := ["home", "dummy", "display", "state", "record"]
var main
var n := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	n += 1
	if n < 8 or n % 4 != 0:
		return false
	var k := n / 4 - 2
	if k == 0:
		main.set_physics_process(false)
		main.training = true
		main.vs_cpu = true
		main._start_match(0, 1)
		main.paused = true
		main.tr.dummy_data = main.chars[1]
		main.tr.settings["wake"] = 5
	else:
		root.get_texture().get_image().save_png(OUT + "trmenu_%d_%s.png" % [(k - 1) / PG.size(), PG[(k - 1) % PG.size()]])
	if k == PG.size() * 4:
		return true
	Loc.lang = k / PG.size()
	main.tr.menu_page = PG[k % PG.size()]
	main.tr.menu_idx = 1
	main.queue_redraw()
	main._redraw_world()
	return false
