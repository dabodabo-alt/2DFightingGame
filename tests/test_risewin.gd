extends SceneTree
## Wakeup input windows: press LP (+ LK `gap` frames later) at `off` frames relative to landing.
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


func _setup() -> void:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	main.timer = 99
	main.p2.apply_hit(1, 1.0, 0, 0.0, true)


func _step(i1: Dictionary) -> void:
	main.inputs = [_n(), i1]
	main._update_game()


## returns frames from landing until actionable (50 = no rise, 40 = quick rise)
func _run(land: int, off: int, gap: int) -> int:
	_setup()
	var p2 = main.p2
	var t := 0
	var landed := -1
	while t < 200:
		var i1 := _n()
		if t == land + off:
			i1["lp"] = true
		if t == land + off + gap:
			i1["lk"] = true
		_step(i1)
		if landed < 0 and p2.state == "down":
			landed = t
		if landed >= 0 and p2.is_actionable():
			return t - landed
		t += 1
	return -1


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	_setup()
	var land := 0
	while main.p2.state != "down":
		_step(_n())
		land += 1
	var ok := []
	for off in range(-22, 20):
		if _run(land, off, 0) == 40:
			ok.append(off)
	print("RISEWIN press offsets (rel. to landing frame) that give a quick rise: %d .. %d (%d frames)" % [ok.front(), ok.back(), ok.size()])
	var gaps := []
	for g in range(0, 6):
		gaps.append("%d:%s" % [g, "ok" if _run(land, 2, g) == 40 else "-"])
	print("RISEWIN button gap at +2: %s" % " ".join(gaps))
	return true
