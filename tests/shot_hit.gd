extends SceneTree
## 当たった瞬間（ヒットストップ中）の絵を、実際のボタン入力で通常技ごとに撮って1枚に並べる: hit_ren.png / hit_tora.png。
## 歩き（前・後ろ）を2フレームごとに並べた walk_ren.png も作る。ウィンドウを出して実行する
## HITPIC <キャラ> <技> <当たった瞬間に出ているコマの名前>（強さや姿勢に対応する p2 のコマなら正しい）
const Sprites = preload("res://scripts/sprites.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
var main
var jobs: Array = []
var cur: Dictionary = {}
var t := 0
var wait := 0
var sheet: Image
var cell := 0
var n := 0


func _neutral(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for c in 2:
		for y in [0, 1]:
			for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
				jobs.append({"c": c, "y": y, "b": b})
	for x in [1, -1]:
		jobs.append({"c": 0, "walk": x})


func _begin() -> void:
	cur = jobs.pop_front()
	t = 0
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(cur["c"], 1 - int(cur["c"]))
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.pos.x = 260.0 - (0.0 if cur.has("walk") else 18.0)
	main.p2.pos.x = 260.0 + (90.0 if cur.has("walk") else 18.0)


func _step(i0: Dictionary) -> void:
	main.inputs = [i0, _neutral()]
	main.frame += 1
	main._update_game()
	main.queue_redraw()
	main._redraw_world()


func _grab(cols: int, rows: int) -> void:
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var s := im.get_width() / 960.0
	var w := Vector2i(int(320 * s), int(270 * s))
	if sheet == null:
		sheet = Image.create(w.x * cols, w.y * rows, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(im, Rect2i(Vector2i(int((320 - (60 if cur.has("walk") else 0)) * s), int(240 * s)), w), Vector2i((cell % cols) * w.x, (cell / cols) * w.y))
	cell += 1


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
			_grab(8 if cur.has("walk") else 6, 2)
			if not cur.has("walk"):
				cur = {}
		return false
	if cur.is_empty():
		if jobs.is_empty():
			sheet.save_png(OUT + "walk_ren.png")
			return true
		if cell == 12 and sheet != null:
			sheet.save_png(OUT + ("hit_ren.png" if jobs[0]["c"] == 1 else "hit_tora.png"))
			sheet = null
			cell = 0
		_begin()
	t += 1
	if cur.has("walk"):
		_step(_neutral(int(cur["walk"])))
		if t >= 8 and t % 2 == 0:
			wait = 3
		if t >= 22:
			cur["last"] = true
		if t > 22:
			wait = 0
			cur = {}
		return false
	var i0 := _neutral(0, int(cur["y"]))
	if t == 20:
		i0[cur["b"]] = true
		i0["p"] = true
	_step(i0)
	if main.hitstop > 0:
		var f = main.p1
		var sh := Sprites.sheet(f.data["name"])
		var pose: PackedVector2Array = f.draw_pose
		if f.has_method("shown_pose"):
			pose = f.shown_pose(pose)
		print("HITPIC %s %s %s" % [f.data["name"], f.move_name, sh["frames"][Sprites.pick(sh, f.pose_name(), pose, f.anim_t)].get("name", "")])
		wait = 3
	elif t > 60:
		print("HITPIC no hit ", cur)
		cur = {}
		cell += 1
	return false
