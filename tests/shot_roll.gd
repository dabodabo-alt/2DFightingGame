extends SceneTree
## Captures a forward roll and a back roll every 3 frames into one contact sheet per roll.

var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var n := 0
var kind := 0      # 0 fwd, 1 back
var t := -1
var frames: Array = []


func _n(x: int = 0) -> Dictionary:
	var d := {"x": x, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://") + "tests/shots/")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _begin() -> void:
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false}
	main.vs_cpu = false
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.pos = Vector2(230, 0)
	main.p2.pos = Vector2(262, 0)
	main.p2.apply_hit(1, 1.0, 0, 0.0, true)
	main.inputs = [_n(), _n()]
	var g := 0
	while main.p2.state != "down" and g < 200:
		main._update_game()
		g += 1
	t = 0


func _process(_d: float) -> bool:
	n += 1
	if n < 4:
		return false
	if t < 0:
		_begin()
		return false
	# one simulated frame per rendered frame; grab the previous render
	if t > 2 and t % 3 == 0 and t <= 36:
		frames.append([root.get_texture().get_image(), int((main.p2.pos.x - main.cam.x) * main.Z * 2.0)])
	if t > 38:
		var w := 300
		var sheet := Image.create(w * 6, 220 * 2, false, Image.FORMAT_RGBA8)
		for i in mini(frames.size(), 12):
			var img: Image = frames[i][0]
			var cx: int = clampi(int(frames[i][1]) - w / 2, 0, 960 - w)
			sheet.blit_rect(img, Rect2i(cx, 280, w, 220), Vector2i((i % 6) * w, (i / 6) * 220))
		sheet.save_png(OUT + "roll_%s.png" % ("fwd" if kind == 0 else "back"))
		frames.clear()
		kind += 1
		if kind > 1:
			return true
		t = -1
		return false
	var i1 := _n()
	if t == 2:
		i1 = _n(-1 if kind == 0 else 1)
		i1["lp"] = true
	main.inputs = [_n(), i1]
	main._update_game()
	main.queue_redraw()
	t += 1
	return false
