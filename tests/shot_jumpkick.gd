extends SceneTree
## ジャンプ中K・大K を実際のボタン入力で出し、1フレームごとに撮って1枚に並べる: jumpkick.png（上から REN 中K・REN 大K・TORA 大K・従来描画の大K）。
## ウィンドウを出して実行する
const Config = preload("res://scripts/config.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var rows := [[0, "mk", true], [0, "hk", true], [1, "hk", true], [0, "hk", false]]
var row := 0
var t := 0
var wait := 0
var n := 0
var sheet: Image


func _n(y: int = 0, b: String = "") -> Dictionary:
	var d := {"x": 0, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[k] = k == b
	return d


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	n += 1
	if n < 6:
		return false
	if n == 6:
		main.set_physics_process(false)
		main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false}
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			var s := im.get_width() / 960.0
			var w := Vector2i(int(270 * s), int(300 * s))
			if sheet == null:
				sheet = Image.create(w.x * 15, w.y * rows.size(), false, Image.FORMAT_RGBA8)
			var o := Vector2i(int(240 * s), int(60 * s))
			sheet.blit_rect(im, Rect2i(o, w), Vector2i((t - 25) * w.x, row * w.y))
			if t >= 39:
				row += 1
				t = 0
				if row == rows.size():
					Config.pixel_art = true
					sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2, Image.INTERPOLATE_BILINEAR)
					sheet.save_png(OUT + "jumpkick.png")
					return true
		return false
	var r: Array = rows[row]
	if t == 0:
		Config.pixel_art = r[2]
		main._start_match(r[0], 1 - int(r[0]))
		main.mode = "fight"
		main.ai = [null, null]
		main.p1.pos.x = 220.0
		main.p2.pos.x = 282.0
	t += 1
	main.inputs = [_n(-1) if t == 3 else _n(0, r[1] if t == 24 else ""), _n()]
	main.frame += 1
	main._update_game()
	main.queue_redraw()
	main._redraw_world()
	if t >= 25:
		wait = 3
	return false
