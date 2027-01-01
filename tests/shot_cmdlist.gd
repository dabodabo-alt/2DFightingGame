extends SceneTree
## コマンド表（2ページ）を4言語で撮る（左 KINTANA・右 TORA）: cmdlist_<言語>_<ページ>.png
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var k := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		main.set_physics_process(false)
		main.training = true
		main.vs_cpu = true
		main._start_match(2, 1)
		main.mode = "fight"
		main.ai = [null, null]
		main.paused = true
		main.cmdlist.open = true
	if n >= 6 and n % 3 == 0:
		if k > 0:
			root.get_texture().get_image().save_png(OUT + "cmdlist_%d_%d.png" % [(k - 1) / 2, (k - 1) % 2])
		if k == 8:
			return true
		Loc.set_lang(k / 2)
		main.cmdlist.page = k % 2
		main.queue_redraw()
		k += 1
	return false
