extends SceneTree
## タイトルの階層メニューを4言語で撮る: title_<言語>_<ページ>.png
const Loc = preload("res://scripts/loc.gd")
const PAGES := ["home", "battle", "offline", "training"]
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n % 4 != 0 or n < 8:
		return false
	main.set_physics_process(false)
	var k := n / 4 - 2
	if k > 0:
		root.get_texture().get_image().save_png(OUT + "title_%d_%s.png" % [(k - 1) / 4, PAGES[(k - 1) % 4]])
	if k == 16:
		return true
	Loc.lang = k / 4
	main.menu_page = PAGES[k % 4]
	main.menu_idx = 1 if k % 4 == 3 else 0
	main.frame = 0
	main.queue_redraw()
	return false
