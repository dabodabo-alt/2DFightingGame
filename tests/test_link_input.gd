extends SceneTree
## Link window measured through real button inputs (not _start_move):
## cr.LP, then st.LP pressed at frame T after the first press. Prints which T values combo.

var main
var done := false


func _neutral(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = false
	return d


func _press(btn: String, y: int = 0) -> Dictionary:
	var d := _neutral(0, y)
	d[btn] = true
	if btn.ends_with("p"):
		d["p"] = true
	else:
		d["k"] = true
	return d


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.set_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false}
	for pair in [["lp", 1, "lp", 0], ["lp", 0, "lp", 0], ["mp", 1, "lp", 0], ["lp", 1, "lk", 0]]:
		var ok: Array = []
		for t in range(6, 40):
			if _try(pair[0], pair[1], pair[2], pair[3], t):
				ok.append(t)
		print("LINKIN %s%s -> %s%s : combo when 2nd pressed at frames %s (window %d)" % [
			"cr." if pair[1] == 1 else "st.", pair[0], "cr." if pair[3] == 1 else "st.", pair[2], str(ok), ok.size()])
	return true


func _try(b1: String, y1: int, b2: String, y2: int, t2: int) -> bool:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	var p1 = main.p1
	var p2 = main.p2
	p1.pos = Vector2(-13, 0)
	p2.pos = Vector2(13, 0)
	p1.facing = 1
	p2.facing = -1
	main.inputs = [_neutral(), _neutral()]
	for k in 10:
		main._update_game()
	var max_combo := 0
	for t in range(1, 120):
		var inp := _neutral(0, y1 if t < t2 else y2)
		if t == 1:
			inp = _press(b1, y1)
		elif t == t2:
			inp = _press(b2, y2)
		main.inputs = [inp, _neutral()]
		main._update_game()
		max_combo = maxi(max_combo, p2.combo)
	return max_combo >= 2
