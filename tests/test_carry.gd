extends SceneTree
var main
var done := false
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	main.vs_cpu = false
	main.training = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.meter = 80.0
	main.p1.meter2 = 60.0
	main.p2.meter = 50.0
	main.p2.meter2 = 33.0
	main.p2.hp = 0.0
	var n := 0
	while main.round_num < 2 and n < 2000:
		main.inputs = [_n(), _n()]
		main._update_game()
		n += 1
	print("CARRY round %d: power p1 %.0f p2 %.0f | SUB p1 %.0f p2 %.0f" % [main.round_num, main.p1.meter, main.p2.meter, main.p1.meter2, main.p2.meter2])
	main.training = true
	main._start_match(0, 1)
	main._training_reset()
	print("CARRY training: power p1 %.0f p2 %.0f" % [main.p1.meter, main.p2.meter])
	return true
