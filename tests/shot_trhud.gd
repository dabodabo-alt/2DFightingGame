extends SceneTree
## トレーニングの HUD（フレームメーター・ダメージ表示・入力履歴）の配置を撮る
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var lang := 0
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _save(f: String) -> void:
	root.get_texture().get_image().save_png(OUT + f)
func _setup(l: int) -> void:
	main.set_physics_process(false)
	Loc.set_lang(l)
	main.training = true
	main.vs_cpu = true
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p2.pos.x = main.p1.pos.x + 36
	for t in 40:
		var a := _n()
		a["mp"] = t == 3
		a["x"] = 1 if t < 2 else 0
		main.inputs = [a, _n()]
		main._update_game()
	main.queue_redraw()
func _process(_d: float) -> bool:
	n += 1
	if n == 5: _setup(0)
	elif n == 9: _save("trhud_en.png"); _setup(1)
	elif n == 13: _save("trhud_ja.png"); main.tr.settings["frames"] = 0; main.queue_redraw()
	elif n == 17: _save("trhud_ja_nofm.png"); return true
	return false
