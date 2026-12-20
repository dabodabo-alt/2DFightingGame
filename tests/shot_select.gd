extends SceneTree
## キャラクター選択画面を撮る: select_ja.png（VS CPU 選択中）、select_en.png（英語）、
## select_cpu.png（VS CPU で1Pが決定した後）、select_2p.png（VS 2P、同じキャラ）
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _shot(f: String) -> void:
	root.get_texture().get_image().save_png(OUT + f)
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
		_shot("select_ja.png")
		Loc.set_lang(0)
		main.queue_redraw()
	elif n == 13:
		_shot("select_en.png")
		Loc.set_lang(1)
		main.sel = [0, 1]
		main.sel_done = [true, true]
		main.queue_redraw()
	elif n == 17:
		_shot("select_cpu.png")
		main.vs_cpu = false
		main.sel = [1, 1]
		main.sel_done = [false, false]
		main.queue_redraw()
	elif n == 21:
		_shot("select_2p.png")
		return true
	return false
