extends SceneTree
## 全ステージを左端・中央・右端・ジャンプ中で撮る: stage_<番号>_<場所>.png。選択画面 stage_sel_<言語>.png。
## 準備時間と描画時間も表示する（BUILD / DRAW）。ウィンドウを出して実行する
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
	if n < 6:
		return false
	main.set_physics_process(false)
	if n == 6:
		for s in [load("res://scripts/stage_fjord.gd"), load("res://scripts/stage_neon.gd")]:
			var t := Time.get_ticks_usec()
			s.new()
			print("BUILD %d ms" % ((Time.get_ticks_usec() - t) / 1000))
	if n % 4 != 0:
		return false
	var k := n / 4 - 2
	if k > 0:
		var j := k - 1
		var nm := "stage_%d_%s" % [j / 4, ["left", "mid", "right", "jump"][j % 4]] if j < 12 else "stage_sel_%d" % (j - 12)
		root.get_texture().get_image().save_png(OUT + nm + ".png")
		if j % 4 == 1:
			print("DRAW %s draw calls %d" % [nm, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if k == 16:
		return true
	if k < 12:
		if k % 4 == 0:
			main.set_stage(k / 4)
			main._start_match(0, 1)
			main.announce_t = 0
			main.mode = "fight"
		main.frame = 1000 + k * 37
		main._set_zoom(main.Z_MIN if k % 4 == 2 else main.Z_MAX)
		main.stage.excite = 2.0 if k % 4 == 2 else 0.0
		main.cam.x = [0.0, 0.5, 1.0, 0.7][k % 4] * (main.STAGE_W - main.VIS_W)
		main.cam_y = -40.0 if k % 4 == 3 else 0.0
		main.p1.pos = Vector2(main.cam.x + main.VIS_W * 0.35, -70.0 if k % 4 == 3 else 0.0)
		main.p2.pos = Vector2(main.cam.x + main.VIS_W * 0.65, 0.0)
	else:
		Loc.lang = k - 12
		main.mode = "stage"
		main.mode_t = 50
		main.stage_cur = k - 12
		main._stage_preview(k - 12)
	main.queue_redraw()
	main._redraw_world()
	return false
