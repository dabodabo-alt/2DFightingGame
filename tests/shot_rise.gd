extends SceneTree
## REN の対空技（623+P）の風を拡大して撮る: rise.png（上 右向き・弱 / 中 左向き・強・氷の入り江 / 下 TORA＝風なし）。ウィンドウを出して実行する
var main
var n := 0
var row := 0
var c := 0
var sheet: Image
const AT := [3, 2, 2, 2, 2, 2, 2, 2, 3, 6]   # 前の絵から進めるフレーム数


func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		sheet = Image.create(AT.size() * 260, 3 * 470, false, Image.FORMAT_RGBA8)
	if n < 5:
		return false
	if n == 5:
		main.set_physics_process(false)
	var side := 1 if row == 1 else 0
	var f
	if (n - 5) % 4 == 0:
		if c == 0:
			main.set_stage(1 if row == 1 else 0)
			main.vs_cpu = false
			main.demo = false
			main.training = false
			main._start_match(1 if row > 0 else 0, 0 if row > 0 else 1)
			main.mode = "fight"
			main.ai = [null, null]
			main.p1.pos.x = 190.0
			main.p2.pos.x = 330.0
			f = main.fighters[side]
			f.move_str = ["l", "h", "m"][row]
			f._start_move("upper_" + f.move_str)
		for k in AT[c]:
			main.inputs = [main._idle_input(), main._idle_input()]
			main._update_game()
		main._redraw_all()
	if (n - 5) % 4 == 3:
		f = main.fighters[side]
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		var k := im.get_width() / 960.0
		var feet: Vector2 = Vector2(f.pos.x - main.cam.x, main.GROUND_Y + f.pos.y + main.cam_y) * main.Z * 2.0 * k
		var w := Vector2i(int(260 * k), int(470 * k))
		var at := Vector2i(int(feet.x) - w.x / 2, int(30 * k))
		var cell := im.get_region(Rect2i(at, w))
		cell.resize(260, 470, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(cell, Rect2i(0, 0, 260, 470), Vector2i(c * 260, row * 470))
		c += 1
		if c == AT.size():
			c = 0
			row += 1
			if row == 3:
				sheet.save_png(ProjectSettings.globalize_path("res://") + "tests/shots/rise.png")
				return true
	return false
