extends SceneTree
## キャラクター選択画面を撮る:
## select_ja / select_en（VS CPU キャラ選択中）、select_color（カラー選択）、select_buttons（ボタン確認）、
## select_cpu（VS CPU で決定後）、select_2p（VS 2P 同キャラ: 1P ボタン確認・2P カラー選択で1Pの色が×）
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var shots := []
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _setup(cpu: bool, sel: Array, done: Array, step: Array, col: Array, lang: int) -> void:
	main.set_physics_process(false)
	main.vs_cpu = cpu
	main.training = false
	main.mode = "select"
	main.sel = sel
	main.sel_done = done
	main.sel_step = step
	main.sel_col = col
	main.sel_btn = [0, 0]
	Loc.set_lang(lang)
	main.queue_redraw()
func _process(_d: float) -> bool:
	n += 1
	var states := [
		["select_ja.png", true, [0, 1], [false, false], [0, 0], [0, 1], 1],
		["select_en.png", true, [0, 1], [false, false], [0, 0], [0, 1], 0],
		["select_color.png", true, [0, 1], [false, false], [1, 0], [3, 1], 1],
		["select_buttons.png", true, [0, 1], [false, false], [2, 0], [3, 1], 1],
		["select_cpu.png", true, [0, 1], [true, true], [2, 0], [3, 5], 1],
		["select_2p.png", false, [1, 1], [false, false], [2, 1], [0, 2], 1],
	]
	var k := n / 4 - 1
	if n % 4 == 0 and k >= 0:
		if k > 0:
			root.get_texture().get_image().save_png(OUT + str(states[k - 1][0]))
		if k == states.size():
			return true
		var s: Array = states[k]
		_setup(s[1], s[2], s[3], s[4], s[5], s[6])
	return false
