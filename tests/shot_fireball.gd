extends SceneTree
## 玉（236+P）を実際のコマンド入力で撃ち、出すところを引く・振り抜く・戻るの10コマを撮って並べる: fireball.png（上 REN / 下 TORA）。ウィンドウを出して実行する
var main
var n := 0
var c := 0
var t := 0
var wait := 0
var cell := 0
var sheet: Image


func _in(x: int, y: int, p: bool) -> Dictionary:
	var d := {"x": x, "y": y, "p": p, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = p and b == "mp"
	return d


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	n += 1
	if n < 6:
		return false
	if n == 6:
		main.set_physics_process(false)
		main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
			"back": false, "music": false, "fullscreen": false}
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			if sheet == null:
				sheet = Image.create(300 * 10, 300 * 2, false, Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(130, 200, 300, 300), Vector2i((cell % 10) * 300, (cell / 10) * 300))
			cell += 1
		return false
	if cell == 20:
		sheet.save_png(ProjectSettings.globalize_path("res://") + "tests/shots/fireball.png")
		return true
	if cell == 10 * c and t == 0 or cell == 10 * (c + 1):
		if cell == 10 * (c + 1):
			c += 1
		main.vs_cpu = false
		main.training = false
		main.demo = false
		main._start_match(c, 1 - c)
		main.mode = "fight"
		main.ai = [null, null]
		main.p1.pos.x = 215.0
		main.p2.pos.x = 390.0
		t = 0
	t += 1
	var i0 := _in(0, 0, false)
	if t in [20, 21, 22]:
		i0 = _in(0, 1, false)
	elif t in [23, 24]:
		i0 = _in(1, 1, false)
	elif t in [25, 26]:
		i0 = _in(1, 0, t == 26)
	main.inputs = [i0, _in(0, 0, false)]
	main.frame += 1
	main._update_game()
	main.queue_redraw()
	main._redraw_world()
	if t - 26 in [2, 5, 8, 11, 13, 16, 20, 26, 34, 44]:
		if t == 28:
			print("FIREBALL ", main.p1.data["name"], " ", main.p1.move_name)
		wait = 3
	return false
