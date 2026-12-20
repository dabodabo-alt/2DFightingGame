extends SceneTree
# 試合後の再戦メニュー（REMATCH / CHARACTER SELECT / TITLE）を確かめる
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _finish_match() -> void:
	main.p1.wins = 2
	main.mode = "matchend"
	main.mode_t = 0
func _press(key: String, side: int = 0) -> bool:
	main._poll()
	if key != "":
		main.inputs[side][key] = true
	return main._update_end_menu()
func _run_end(frames: int) -> void:
	main._poll()
	for i in frames:
		main._update_game()
func _desc() -> String:
	return "mode=%s vs_cpu=%s sel=%s ai=[%s,%s] round=%d wins=%d-%d" % [main.mode, main.vs_cpu, main.sel,
		main.ai[0] != null, main.ai[1] != null, main.round_num, main.p1.wins, main.p2.wins]
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	# VS CPU: REN vs TORA
	main.vs_cpu = true
	main.training = false
	main.demo = false
	main.sel = [0, 1]
	main._start_match(0, 1)
	_finish_match()
	_run_end(60)
	main.inputs[0]["p"] = true
	print("REMATCH early press ignored: %s" % _desc())
	_run_end(40)
	print("REMATCH menu: idx=%d" % main.end_idx)
	print("REMATCH vs cpu: left=%s %s" % [_press("p"), _desc()])
	# VS 2P: rematch, then character select via 2P's input
	main.vs_cpu = false
	main.sel = [1, 1]
	main._start_match(1, 1)
	_finish_match()
	main.mode_t = 100
	print("REMATCH 2p rematch: left=%s %s" % [_press("p", 1), _desc()])
	_finish_match()
	main.mode_t = 100
	_press("down", 1)
	print("REMATCH 2p charsel: left=%s %s sel_done=%s" % [_press("p", 1), _desc(), main.sel_done])
	# VS CPU: character select keeps VS CPU
	main.vs_cpu = true
	main._start_match(0, 1)
	_finish_match()
	main.mode_t = 100
	_press("down")
	print("REMATCH cpu charsel: left=%s %s" % [_press("p"), _desc()])
	# title (up wraps to the last row)
	main.vs_cpu = false
	main._start_match(0, 0)
	_finish_match()
	main.mode_t = 100
	_press("up")
	print("REMATCH title: idx=%d left=%s mode=%s" % [main.end_idx, _press("p"), main.mode])
	return true
