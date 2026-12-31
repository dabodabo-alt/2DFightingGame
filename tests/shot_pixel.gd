extends SceneTree
## ドット絵のキャラを撮る: pixel_fight_<n>.png（CPU同士の試合を約0.7秒ごと）、pixel_sel / pixel_opt / pixel_classic.png。
## ウィンドウを出して実行する
const Config = preload("res://scripts/config.gd")
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var k := 0
var tick := -1
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _save(nm: String) -> void:
	root.get_texture().get_image().save_png(OUT + nm + ".png")
func _process(_d: float) -> bool:
	if Engine.get_physics_frames() == tick:
		return false   # 描画だけが先に進んだときは数えない
	tick = Engine.get_physics_frames()
	n += 1
	if n < 6:
		return false
	if n == 6:
		Loc.lang = 1
		main.next_seed = 77
		main.demo = true
		main._start_match(0, 1, 0, 0)
		return false
	if n > 150 and n % 42 == 0 and k < 24:
		_save("pixel_fight_%02d" % k)
		k += 1
		return false
	if k == 24:
		k = 25
		n = 5000
		Config.pixel_art = false
	if n == 5030:
		_save("pixel_classic")
		Config.pixel_art = true
		main.demo = false
		main._to_menu("home")
		main.mode = "options"
		main.opt_idx = 6
	if n == 5080:
		_save("pixel_opt")
		main.sel = [0, 1]
		main.sel_done = [false, false]
		main.mode = "select"
	if n == 5130:
		_save("pixel_sel")
		return true
	return false
