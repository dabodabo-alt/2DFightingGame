extends SceneTree
## キャラクター選択画面を撮る（VS CPU・日本語と英語）: select_<言語>.png
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		main.set_physics_process(false)
		main.vs_cpu = true
		main.training = false
		main.mode = "select"
		Loc.set_lang(1)
		main.queue_redraw()
	elif n == 9:
		root.get_texture().get_image().save_png(OUT + "select_ja.png")
		Loc.set_lang(0)
		main.queue_redraw()
	elif n == 13:
		root.get_texture().get_image().save_png(OUT + "select_en.png")
		return true
	return false
