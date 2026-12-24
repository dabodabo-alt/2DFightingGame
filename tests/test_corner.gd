extends SceneTree
## Jumping at an opponent who stands still in (or near) the corner: who ends up on which side?
## Real inputs. Run: Godot --headless --path <project> -s <this file>
## CORNER <case> | start distance: S = same side, X = swapped, (n) = how far the standing fighter was moved

var main
var done := false


func _neutral(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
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
	main.set_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false}
	for right in [true, false]:
		for jumper in [0, 1]:
			for ch in [0]:
				for off in [0, 4, 8, 12, 16, 20, 24, 28, 40, 100]:
					var line := ""
					for dist in [24, 30, 40, 50, 60, 70, 80, 90, 100, 120]:
						line += " %d:%s" % [dist, _run(right, jumper, ch, float(off), float(dist))]
					print("CORNER %s P%d jumps char%d gap%d |%s" % ["R" if right else "L", jumper + 1, ch, off, line])
	# at the wall: jump attacks, and an opponent who does something (moving out must still get past)
	for right in [true, false]:
		for act in ["stand", "guard", "crouch", "nj", "down", "walk", "fj"]:
			for btn in ["", "mk", "hp"]:
				var line := ""
				for dist in [24, 40, 60, 80, 100]:
					line += " %d:%s" % [dist, _run(right, 0, 0, 0.0, float(dist), act, btn)]
				print("CORNERACT %s %s j_%s |%s" % ["R" if right else "L", act, btn, line])
	print("CORNERSTEP biggest 1-frame move of a jumper = %.1f" % big)
	return true


var big := 0.0


func _run(right: bool, j: int, ch: int, off: float, dist: float, act := "stand", btn := "") -> String:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(ch, ch)
	main.mode = "fight"
	main.ai = [null, null]
	var a = main.fighters[j]
	var v = main.fighters[1 - j]
	var dir := 1 if right else -1
	var wall: float = main.STAGE_W - main.WALL if right else main.WALL
	v.pos = Vector2(wall - dir * off, 0)
	a.pos = Vector2(v.pos.x - dir * dist, 0)
	a.facing = dir
	v.facing = -dir
	for k in 60:
		main.inputs = [_neutral(), _neutral()]
		main._update_game()
	if act == "down":
		v._start_down() if v.has_method("_start_down") else v.set_state("down")
	var x0: float = v.pos.x
	var worst := 0.0
	for t in 90:
		var inp := [_neutral(), _neutral()]
		if t < 6:
			inp[j] = _neutral(dir, -1)
		if t == 26 and btn != "":
			inp[j][btn] = true
		match act:
			"guard": inp[1 - j] = _neutral(dir, 0)
			"crouch": inp[1 - j] = _neutral(0, 1)
			"nj": inp[1 - j] = _neutral(0, -1 if t < 6 else 0)
			"walk": inp[1 - j] = _neutral(-dir if t < 40 else 0, 0)
			"fj": inp[1 - j] = _neutral(-dir, -1) if t < 6 else _neutral()
		var ax: float = a.pos.x
		main.inputs = inp
		main._update_game()
		if a.airborne and off == 0.0:
			big = maxf(big, absf(a.pos.x - ax))
		worst = maxf(worst, absf(v.pos.x - x0))
	var same: bool = signf(v.pos.x - a.pos.x) == float(dir)
	return ("S" if same else "X") + ("(%d)" % roundi(worst) if worst > 0.5 else "")
