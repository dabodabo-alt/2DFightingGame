extends SceneTree
## Air hits: normals -> air reset (lands on feet), specials / supers / fireballs -> knockdown.
## Also VS CPU select-screen settings rows.

const Config = preload("res://scripts/config.gd")
var main
var done := false


func _n(x: int = 0, y: int = 0) -> Dictionary:
	var d := {"x": x, "y": y, "p": false, "k": false, "start": false, "up": false, "down": false,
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
	main.p1.meter = 100.0


func _step(i0: Dictionary, i1: Dictionary) -> void:
	main.inputs = [i0, i1]
	main._update_game()


## p2 jumps straight up from close range, p1 presses `btn` (or special) when p2 is at height `h`.
func _case(label: String, btn: String, y: int, special: String, str_: String, gap: float, h: float) -> void:
	_setup()
	var p1 = main.p1
	var p2 = main.p2
	p2.pos.x = p1.pos.x + gap
	var t := 0
	var pressed := false
	var hit_state := ""
	var got := false
	while t < 160:
		var a := _n(0, y)
		var b := _n()
		if t == 0:
			b["up"] = true
			b["y"] = -1
		elif p2.state == "prejump":
			b["y"] = -1
		if not pressed and ((h < 0.0 and t == int(-h)) or (h >= 0.0 and p2.airborne and p2.pos.y <= -h and p2.vel.y < 0)):
			pressed = true
			if special != "":
				a["special"] = special
				a["str"] = str_
				a["lp"] = true
			else:
				a[btn] = true
		_step(a, b)
		t += 1
		if not got and p2.state in ["air_reset", "juggle"]:
			hit_state = p2.state
			got = true
		if got and p2.state in ["idle", "down", "land"]:
			break
	var end: String = p2.state
	var walk := 0
	while got and t < 260 and not p2.is_actionable() and p2.state != "down":
		_step(_n(), _n())
		t += 1
		walk += 1
	print("AIRHIT %-12s -> %-10s then %-6s %s" % [label, hit_state if got else "(no hit)", end, "" if not got else ("actionable after landing %dF" % walk if end == "land" else "")])


func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.gk = {"enter": false, "confirm": false, "reset": false, "esc": false, "pause": false,
		"back": false, "music": false, "fullscreen": false, "rec": false, "play": false, "padback": false}
	_case("st.HP", "hp", 0, "", "", 30.0, 10.0)
	_case("st.HK", "hk", 0, "", "", 30.0, 10.0)
	_case("cr.HP", "hp", 1, "", "", 30.0, 25.0)
	_case("st.LP", "lp", 0, "", "", 30.0, 20.0)
	_case("upper L", "", 0, "upper", "l", 30.0, 20.0)
	_case("upper H", "", 0, "upper", "h", 30.0, 20.0)
	for f in [6, 12, 18, 24]:
		_case("fireball@%d" % f, "", 0, "fireball", "m", 70.0, -float(f))
	for f in [2, 4, 6, 8]:
		_case("st.HP@%d" % f, "hp", 0, "", "", 25.0, -float(f))
	_case("super", "", 0, "super", "m", 60.0, 1.0)
	# air-to-air: both jump, p1 presses j.HP near apex
	_setup()
	var p1 = main.p1
	var p2 = main.p2
	p2.pos.x = p1.pos.x + 45.0
	var t := 0
	var hs := ""
	while t < 120:
		var a := _n()
		var b := _n()
		if t == 0:
			a["up"] = true
			a["y"] = -1
			b["up"] = true
			b["y"] = -1
		elif p1.state == "prejump":
			a["y"] = -1
			b["y"] = -1
		if t == 14:
			a["hp"] = true
		_step(a, b)
		t += 1
		if hs == "" and p2.state in ["air_reset", "juggle"]:
			hs = p2.state
	print("AIRHIT air-to-air j.HP -> %s, p2 now %s" % [hs if hs != "" else "(no hit)", p2.state])
	# select settings rows
	main.vs_cpu = true
	main.training = false
	main.mode = "select"
	main.sel = [0, 1]
	main.sel_done = [false, false]
	main.sel_row = 0
	Config.cpu_level = 3
	var saved := Config.cpu_level
	var d := _n()
	d["down"] = true
	main.inputs = [d, _n()]
	main._update_select()
	var r := _n()
	r["right"] = true
	main.inputs = [r, _n()]
	main._update_select()
	print("SELECT row %d cpu %d sel_done %s" % [main.sel_row, Config.cpu_level, str(main.sel_done)])
	main.inputs = [d, _n()]
	main._update_select()
	var p := _n()
	p["p"] = true
	main.inputs = [p, _n()]
	main._update_select()
	print("SELECT row %d keyconfig open %s sel_done %s" % [main.sel_row, str(main.kc.active), str(main.sel_done)])
	main.kc.active = false
	var u := _n()
	u["up"] = true
	main.inputs = [u, _n()]
	main._update_select()
	main.inputs = [u, _n()]
	main._update_select()
	main.inputs = [p, _n()]
	main._update_select()
	print("SELECT row %d sel_done %s" % [main.sel_row, str(main.sel_done)])
	Config.cpu_level = saved
	return true
