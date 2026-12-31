extends SceneTree
## 前歩き・後ろ歩きの速さを実際のレバー入力で測り、歩く様子を2フレームごとに撮る: tests/shots/walk/<番号>.png（960x540）。
## 前歩き FWD_F フレーム → 止まる → 後ろ歩き。ウィンドウを出して実行する
## WALKSPEED <キャラ> <向き> 1Fの移動量 / 60Fの移動量 / 押してから動くまで   （ワールド単位。ステージ幅 520）
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/walk/"
const FWD_F := 90
const REST_F := 20
const BACK_F := 120
var main
var n := 0
var t := 0
var wait := 0
var shot := 0


func _neutral(x: int = 0) -> Dictionary:
	var d := {"x": x, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _begin(c: int, x1: float, x2: float) -> void:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(c, 1 - c)
	main.mode = "fight"
	main.announce_t = 0
	main.ai = [null, null]
	main.p1.pos.x = x1
	main.p2.pos.x = x2


func _step(x: int) -> void:
	main.inputs = [_neutral(x), _neutral()]
	main.frame += 1
	main._update_game()


func _measure() -> void:
	for c in 2:
		for x in [1, -1]:
			_begin(c, 260.0 - 150.0 * x, 260.0 - 150.0 * x + 100.0 + 90.0 * x)
			var first := 0
			var at: Array[float] = [main.p1.pos.x]
			for i in 61:
				_step(x)
				at.append(main.p1.pos.x)
				if first == 0 and at[i + 1] != at[i]:
					first = i + 1
			print("WALKSPEED %s %s %.3f / %.1f / %dF" % [main.p1.data["name"], "fwd" if x > 0 else "back",
				absf(at[31] - at[30]), absf(at[61] - at[1]), first])


func _process(_d: float) -> bool:
	n += 1
	if n < 6:
		return false
	if n == 6:
		main.set_physics_process(false)
		main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
			"back": false, "music": false, "fullscreen": false}
		_measure()
		_begin(0, 90.0, 400.0)
		for i in 60:
			_step(0)
	if wait > 0:
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png(OUT + "%03d.png" % shot)
			shot += 1
		return false
	if t >= FWD_F + REST_F + BACK_F + REST_F:
		return true
	for k in 2:
		_step(1 if t < FWD_F else (-1 if t >= FWD_F + REST_F and t < FWD_F + REST_F + BACK_F else 0))
		t += 1
	main.queue_redraw()
	main._redraw_world()
	wait = 2
	return false
