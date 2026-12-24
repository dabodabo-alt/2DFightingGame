extends SceneTree
## キャラ選択の手順（キャラ → カラー → ボタン確認 → 決定）を実際の入力で確かめる
var main
var n := 0
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "b": false, "start": false, "up": false, "down": false,
		"left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _gk() -> Dictionary:
	var g := {}
	for k in ["enter", "confirm", "reset", "esc", "pause", "back", "padback", "music", "fullscreen", "rec", "play"]: g[k] = false
	return g
## one frame with the given inputs for P1 / P2 and keys
func _step(a: Dictionary = {}, b: Dictionary = {}, g: Dictionary = {}) -> void:
	var i1 := _n(); i1.merge(a, true)
	var i2 := _n(); i2.merge(b, true)
	var gg := _gk(); gg.merge(g, true)
	main.inputs = [i1, i2]
	main.gk = gg
	main._update_select()
	main.frame += 1
func _begin(cpu: bool, tr: bool) -> void:
	main.mode = "select"
	main.vs_cpu = cpu
	main.training = tr
	main.sel = [0, 1]
	main.sel_done = [false, false]
	main.sel_step = [0, 0]
	main.sel_col = [0, 1]
	main.sel_row = 0
	main.select_wait = 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	main.set_physics_process(false)
	# --- VS CPU: REN, colour 3, OK
	_begin(true, false)
	_step({"p": true})                    # character
	print("SEL step after char: ", main.sel_step[0], " col ", main.sel_col[0])
	_step({"right": true}); _step({"right": true})
	_step({"p": true})                    # colour
	print("SEL step after color: ", main.sel_step[0], " col ", main.sel_col[0], " done ", main.sel_done[0])
	_step({"down": true}); _step({"up": true})
	_step({"p": true})                    # OK
	print("SEL done: ", main.sel_done, " cpu ", main.sel[1], "/", main.sel_col[1])
	for t in 50: _step()
	print("SEL then the stage select: ", main.mode)
	main._update_stage_select()
	main.inputs[0]["p"] = true
	main._update_stage_select()
	print("SEL mode ", main.mode, " p1 gi ", main.p1.pal["gi"].to_html(false), " expect ", main.chars[0]["pals"][2]["gi"].to_html(false))
	# --- back steps
	_begin(true, false)
	_step({"p": true}); _step({"right": true}); _step({"p": true})
	_step({}, {}, {"esc": true})
	print("BACK esc from buttons -> step ", main.sel_step[0])
	_step({}, {}, {"esc": true})
	print("BACK esc from color -> step ", main.sel_step[0])
	_step({}, {}, {"esc": true})
	print("BACK esc from char -> mode ", main.mode)
	# --- VS 2P mirror: P1 TORA colour 0 settled, P2 TORA cannot take colour 0
	_begin(false, false)
	main.sel = [1, 1]
	_step({"p": true}); _step({"p": true})   # P1 char, colour 0 -> step 2
	_step({}, {"p": true})                   # P2 char
	print("MIRROR P2 first colour: ", main.sel_col[1], " (P1 has ", main.sel_col[0], ")")
	_step({}, {"left": true})                # P2 left: 8, not 0
	_step({}, {"left": true}); _step({}, {"left": true}); _step({}, {"left": true})
	_step({}, {"left": true}); _step({}, {"left": true}); _step({}, {"left": true}); _step({}, {"left": true})
	print("MIRROR P2 after 8 lefts: ", main.sel_col[1])
	_step({"p": true}, {"p": true}); _step({"p": true}, {"p": true})
	print("MIRROR done ", main.sel_done)
	# --- BUTTON SETTINGS opens the key config for that player
	_begin(false, false)
	_step({}, {"p": true}); _step({}, {"p": true}); _step({}, {"down": true}); _step({}, {"p": true})
	print("KC active ", main.kc.active, " player ", main.kc.player, " cursor back on OK ", main.sel_btn[1] == 0)
	main.kc.active = false   # close without Config.save_all (it would overwrite the real settings file)
	# --- training: P1 3 steps, dummy 2 steps
	_begin(false, true)
	_step({"p": true}); _step({"p": true}); _step({"p": true})
	_step(); _step({"right": true}); _step({"p": true})
	_step({"right": true}); _step({"p": true})
	print("TRAIN done ", main.sel_done, " dummy col ", main.sel_col[1], " step ", main.sel_step)
	return true
