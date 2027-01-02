extends SceneTree
## 自分の目印（体力バーの YOU と頭上の矢印）を撮る: you_<場面>.png
## cpu（開始前）/ fade30・fade61（開始30F・61F後。61 では消えている）/ lowhp（体力が減ったバー）/ jump（高いジャンプ）/ 2p / training / rec（ダミー録画中）/ net2（オンラインの2P側）/ demo / pamuo
## ウィンドウを出して実行する
const Loc = preload("res://scripts/loc.gd")
var OUT := ProjectSettings.globalize_path("res://") + "tests/shots/"
const LIST := ["cpu", "fade30", "fade61", "lowhp", "2p", "training", "rec", "net2", "demo", "pamuo", "jump"]
const WANT := {"cpu": 0, "jump": 0, "fade30": 0, "fade61": 0, "lowhp": 0, "2p": 2, "training": 0, "rec": 1, "net2": 1, "demo": -1, "pamuo": 0}
var main
var n := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _scene(s: String) -> void:
	main.net_on = false
	main.demo = s == "demo"
	main.training = s in ["training", "rec"]
	main.vs_cpu = s != "2p"
	main._start_match(2 if s == "pamuo" else 0, 1)
	main.mode = "fight"
	main.announce_t = 0
	main.tr.rec_state = 2 if s == "rec" else 0
	if s == "net2":
		main.net_on = true
		main.net.side = 1
		main.ai = [null, null]
	for t in 34:
		for i in 2:
			var d: Dictionary = main._neutral()
			d.merge({"start": false, "up": false, "down": false, "left": false, "right": false})
			if i == 0:
				d["y"] = -1 if s == "jump" and t > 6 and t < 12 else 0
			main.inputs[i] = d
		if s != "net2" or t < 30:
			main.ai = [null, null] if s != "demo" else main.ai
		main._update_game()
		if s == "rec":
			main.tr.rec_state = 2
	if s in ["cpu", "jump", "fade30", "fade61", "lowhp", "pamuo"]:
		main.ai = [null, 1]
	if s in ["cpu", "2p", "net2", "pamuo"]:
		main.mode = "intro"   # before the fight: fully visible
	elif s.begins_with("fade"):
		main.mode_t = int(s.trim_prefix("fade"))
	if s == "lowhp":
		main.p1.hp = 30.0
		main.p1.hp_trail = 50.0
	print("YOU %s %s side=%d" % ["OK" if main._my_side() == WANT[s] else "NG", s, main._my_side()])
	main.queue_redraw()
	main._redraw_world()


func _process(_d: float) -> bool:
	n += 1
	if n < 8 or n % 4 != 0:
		return false
	main.set_physics_process(false)
	var k := n / 4 - 2
	if k > 0:
		root.get_texture().get_image().save_png(OUT + "you_%s.png" % LIST[k - 1])
	if k == LIST.size():
		return true
	_scene(LIST[k])
	return false
