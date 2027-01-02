extends SceneTree
## 選んでいる項目の文字がズームする動きを撮る（ウィンドウを出して実行）: zoom_<画面>_<日 1 / 英 0>.png、
## 途中の動き: zoom_step_<フレーム>.png（タイトルで1行目 → 2行目に移した後）
## ズームの値（0→1.25→1.0 がなめらか、9F で終わる）も調べる（全行 OK）
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
const SCR := ["title", "options", "tr", "keys", "select", "button", "stage", "end", "lan", "replay"]
const STEPS := [1, 3, 5, 7, 9, 12]
const HOLD := 14
var main
var n := 0
var phase := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var vals := []
	for f in 30:
		vals.append(Loc.zoom("test", f < 15, 1000 + f))
	var ok := true
	for f in range(1, 30):
		if absf(vals[f] - vals[f - 1]) > 0.06 or (f < 15 and vals[f] < vals[f - 1]) or (f >= 15 and vals[f] > vals[f - 1]):
			ok = false
	print("ZOOM %s smooth up and down" % ("OK" if ok else "NG"))
	print("ZOOM %s full size after 9F, back to 1 after 9F" % ("OK" if is_equal_approx(vals[8], 1.25) and vals[7] < 1.25 and is_equal_approx(vals[23], 1.0) and vals[22] > 1.0 else "NG"))


func _scene(s: String) -> void:
	main.paused = false
	main.training = false
	main.vs_cpu = true
	main.kc.active = false
	main.sel_done = [false, false]
	main.sel_step = [0, 0]
	main.sel_row = 0
	match s:
		"title":
			main.mode = "title"
			main.menu_page = "home"
			main.menu_idx = 1
		"options":
			main.mode = "options"
			main.opt_idx = 1
		"tr":
			main.training = true
			main._start_match(0, 1)
			main.paused = true
			main.tr.menu_page = "dummy"
			main.tr.menu_idx = 1
			main.tr.settings["guard"] = 3
		"keys":
			main.mode = "title"
			main.kc.active = true
			main.kc.idx = 5
		"select":
			main.mode = "select"
			main.sel_row = 2
		"button":
			main.mode = "select"
			main.vs_cpu = false
			main.sel_step = [2, 0]
			main.sel_btn = [1, 0]
		"stage":
			main.mode = "stage"
			main.stage_cur = 0
		"end":
			main._start_match(0, 1)
			main.p1.wins = 2
			main.mode = "matchend"
			main.mode_t = 200
			main.end_idx = 1
		"lan":
			main.mode = "lan"
			main.net_idx = 1
		"replay":
			main.mode = "replays"
			main.rp_list = []
			for i in 5:
				main.rp_list.append({"date": "2027-01-02 18:0%d" % i, "mode": "demo", "names": ["PAMUO", "PAMUO"], "wins": [2, 1]})
			main.rp_idx = 2


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	main.set_physics_process(false)
	main.frame += 1
	var total := SCR.size() * 2
	if phase < total:
		if (n - 5) % HOLD == 0:
			Loc.lang = 1 - phase / SCR.size()
			_scene(SCR[phase % SCR.size()])
		elif (n - 5) % HOLD == HOLD - 1:
			root.get_texture().get_image().save_png(OUT + "zoom_%s_%d.png" % [SCR[phase % SCR.size()], 1 - phase / SCR.size()])
			phase += 1
			if phase == total:
				n = 1000
				Loc.lang = 1
				_scene("title")
				main.menu_idx = 0
	else:
		if n == 1020:
			main.menu_idx = 1
		if n - 1021 in STEPS:
			root.get_texture().get_image().save_png(OUT + "zoom_step_%d.png" % (n - 1021))
		if n > 1040:
			return true
	main.queue_redraw()
	main._redraw_world()
	return false
