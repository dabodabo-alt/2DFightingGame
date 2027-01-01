extends SceneTree
## KINTANA の技を1本ずつ出し、途中の8コマを撮って並べる: kintana_<番号>.png。引数: -- part=0〜3。ウィンドウを出して実行する
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
const PARTS := [
	["st_lp", "st_mp", "st_hp", "st_lk", "st_mk", "st_hk"],
	["ov_mp", "cr_lp", "cr_mp", "cr_hp", "cr_lk", "cr_mk", "cr_hk"],
	["rush_l", "slide_m", "breach_m", "flip_m", "gulp1", "star1"],
	["j_lp", "j_mp", "j_hp", "j_lk", "j_mk", "j_hk", "throw"],
]
var main
var part := 0
var row := 0
var t := 0
var shot := 0
var times: Array = []
var wait := 0
var n := 0
var sheet: Image


func _n(y: int = 0, b := "") -> Dictionary:
	var d := {"x": 0, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[k] = k == b or (b == "throw" and k in ["lp", "lk"])
	return d


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = int(a.substr(5))


func _process(_d: float) -> bool:
	n += 1
	if n < 6:
		return false
	var names: Array = PARTS[part]
	if n == 6:
		main.set_physics_process(false)
		main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false}
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			var s := im.get_width() / 960.0
			var w := Vector2i(int(440 * s), int(330 * s))
			if sheet == null:
				sheet = Image.create(w.x * 8, w.y * names.size(), false, Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i(int(260 * s), int(160 * s)), w), Vector2i(shot * w.x, row * w.y))
			shot += 1
			if shot == 8:
				shot = 0
				row += 1
				t = 0
				if row == names.size():
					sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2, Image.INTERPOLATE_BILINEAR)
					sheet.save_png(OUT + "kintana_%d.png" % part)
					return true
		return false
	var m: String = names[row]
	var air := m.begins_with("j_")
	if t == 0:
		main._start_match(2, 0)
		main.mode = "fight"
		main.ai = [null, null]
		var far: bool = m in ["rush_l", "slide_m", "flip_m", "gulp1", "star1"]
		main.p1.pos.x = 225.0 if far else 240.0
		main.p2.pos.x = 300.0 if far else (286.0 if not air else 290.0)
		main.p1.meter = 100.0
		var mv: Dictionary = main.p1.move_data(m)
		var s := int(mv["s"])
		times = [1, int(s * 0.35) + 1, int(s * 0.7) + 1, s + 1, s + 2, s + 5, s + 12, s + 20]
		if m in ["gulp1", "star1", "throw"]:
			times = [4, 9, 14, 20, 26, 34, 44, 54]
	t += 1
	var inp := _n()
	if air:
		if t == 1:
			inp = _n(-1)
		elif t == 24:
			inp = _n(0, m.substr(2))
	elif m == "throw" and t == 1:
		inp = _n(0, "throw")
	elif t == 1:
		main.p1.move_str = m.right(1)
		main.p1._start_move(m)
	main.inputs = [inp, _n()]
	main.frame += 1
	main._update_game()
	while main.freeze > 0 or (main.hitstop > 0 and shot != 4):
		main.inputs = [_n(), _n()]
		main._update_game()
	main.queue_redraw()
	main._redraw_world()
	if shot < 8 and t >= int(times[shot]) + (24 if air else 0):
		wait = 3
	return false
