extends SceneTree
## ジャンプキックの届く距離・めくれるか・ジャンプ大K の絵の順番（* は攻撃判定あり）。相手は立ち／しゃがみ
var main
var done := false
func _n(x := 0, y := 0, b := "") -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[k] = k == b
	return d
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done: return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false, "back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	for btn in ["lk", "mk", "hk"]:
		for cy in [0, 1]:
			var far := 0.0
			var front := 0
			var behind := 0
			var most := 0.0
			for gap in range(30, 150, 6):
				for at in range(10, 44, 2):
					main._start_match(0, 1)
					main.mode = "fight"
					main.ai = [null, null]
					main.p2.pos.x = main.p1.pos.x + gap
					for t in 60:
						var a := _n(1, -1) if t == 3 else (_n(0, 0, btn) if t == at else _n())
						main.inputs = [a, _n(0, cy)]
						main._update_game()
						if main.p2.state == "hitstun":
							var dx: float = main.p2.pos.x - main.p1.pos.x
							if dx < 0.0:
								behind += 1
								most = minf(most, dx)
							else:
								front += 1
							far = maxf(far, dx)
							break
						if t > 3 and not main.p1.airborne and main.p1.state == "land": break
			print("JK %s vs %s: front %d behind %d (dx %.1f) farthest %.1f" % [btn, "crouch" if cy else "stand", front, behind, most, far])
	main._start_match(0, 1)
	main.mode = "fight"
	main.ai = [null, null]
	var line := ""
	for t in 50:
		main.inputs = [_n(0, -1) if t == 3 else (_n(0, 0, "hk") if t == 14 else _n()), _n()]
		main._update_game()
		if t >= 14 and main.p1.state == "attack": line += " %d:%s%s" % [t - 13, main.p1.pose_name(), "*" if main.p1.hitbox().size.x > 0 else ""]
	print("JK hk frames", line)
	return true
