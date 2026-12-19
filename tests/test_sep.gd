extends SceneTree
## Tests for the max-distance limit in main.gd (_constrain + camera). Run with --headless --path <project> -s <this file>

var fails := 0

func check(name: String, cond: bool) -> void:
	print(("PASS " if cond else "FAIL ") + name)
	if not cond:
		fails += 1

func near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) < eps

func _init() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._start_match(0, 1)
	var p1 = main.p1
	var p2 = main.p2
	var M: float = main.MAX_SEP
	var E: float = main.EDGE
	print("MAX_SEP = ", M)
	check("MAX_SEP = widest view minus both edges", near(M + E * 2.0, main.W / main.Z_MIN))

	# --- unit checks of _constrain
	p1.pos = Vector2(97.0, 0); p2.pos = Vector2(100.0 + M, 0)
	main._constrain([100.0, 100.0 + M])
	check("p1 backing off is stopped at the limit", near(p1.pos.x, 100.0))
	check("p2 is not dragged when p1 backs off", near(p2.pos.x, 100.0 + M))
	p1.pos = Vector2(100.0, 0); p2.pos = Vector2(104.0 + M, 0)
	main._constrain([100.0, 100.0 + M])
	check("p2 backing off is stopped, p1 not dragged", near(p2.pos.x, 100.0 + M) and near(p1.pos.x, 100.0))

	# --- simulation: p2 stands at 450, p1 walks back 2 units/frame from 300 for 5 seconds
	p1.pos = Vector2(300.0, 0); p2.pos = Vector2(450.0, 0)
	for i in 300:
		var prev := [p1.pos.x, p2.pos.x]
		p1.pos.x -= 2.0
		main._constrain(prev)
		main._update_camera()
		var vis: float = main.VIS_W
		var cam: float = main.cam.x
		for f in [p1, p2]:
			if f.pos.x < cam + E - 0.01 or f.pos.x > cam + vis - E + 0.01:
				check("fighter stays on screen at frame %d" % i, false)
				break
	var cam_x: float = main.cam.x
	var vis_w: float = main.VIS_W
	print("p1=%.2f p2=%.2f cam=%.2f vis=%.2f Z=%.3f" % [p1.pos.x, p2.pos.x, cam_x, vis_w, main.Z])
	check("p2 never moved", near(p2.pos.x, 450.0))
	check("distance stops at the limit", near(p2.pos.x - p1.pos.x, M))
	check("zoom is at its widest", near(main.Z, main.Z_MIN, 0.001))
	check("p1 is at the left screen edge", near(p1.pos.x, cam_x + E, 0.5))
	check("p2 is at the right screen edge", near(p2.pos.x, cam_x + vis_w - E, 0.5))

	# --- mirrored: p1 stands at 70, p2 walks back to the right
	p1.pos = Vector2(70.0, 0); p2.pos = Vector2(200.0, 0)
	for i in 300:
		var prev := [p1.pos.x, p2.pos.x]
		p2.pos.x += 2.0
		main._constrain(prev)
		main._update_camera()
	cam_x = main.cam.x
	vis_w = main.VIS_W
	print("p1=%.2f p2=%.2f cam=%.2f vis=%.2f" % [p1.pos.x, p2.pos.x, cam_x, vis_w])
	check("mirrored: p1 never moved", near(p1.pos.x, 70.0))
	check("mirrored: both at screen edges", near(p1.pos.x, cam_x + E, 0.5) and near(p2.pos.x, cam_x + vis_w - E, 0.5))

	print("RESULT: " + ("ALL PASS" if fails == 0 else str(fails) + " FAILED"))
	quit(fails)
