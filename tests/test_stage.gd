extends SceneTree
## ステージ選択：移動・ランダム・戻る・試合への反映、リプレイへの記録と再生、
## どのステージでも試合の結果が同じこと（見た目だけの違いであること）
const Replay = preload("res://scripts/replay.gd")
var main
var n := 0
func _n() -> Dictionary:
	var d := {"x": 0, "y": 0, "p": false, "k": false, "b": false, "start": false, "up": false, "down": false,
		"up_rep": false, "down_rep": false, "left": false, "right": false, "special": ""}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]: d[b] = false
	return d
func _step(a: Dictionary = {}, g: Dictionary = {}, b: Dictionary = {}) -> void:
	var i1 := _n(); i1.merge(a, true)
	var i2 := _n(); i2.merge(b, true)
	main.inputs = [i1, i2]
	for k in main.gk: main.gk[k] = g.get(k, false)
	main._update_stage_select()
func _begin(cpu: bool, tr: bool) -> void:
	main.mode = "stage"
	main.mode_t = 0
	main.vs_cpu = cpu
	main.training = tr
	main.demo = false
	main.sel_done = [true, true]
	main.sel_step = [2, 1 if tr else 2]
	main.sel_col = [0, 1]
	main.stage_cur = 0
func _initialize() -> void:
	Replay.DIR = "user://test_replays"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _demo(st: int) -> int:
	main.demo = true
	main.vs_cpu = true
	main.training = false
	main.next_seed = 77
	main.set_stage(st)
	main._start_match(0, 1)
	for t in 1500:
		main.inputs = [_n(), _n()]
		main._update_game()
	return main.state_hash(main.save_state())
func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	main.set_physics_process(false)
	_begin(true, false)
	_step({"right": true})
	print("STAGE right -> ", main.stage_cur, " shown ", main.stage_i)
	_step({"left": true}); _step({"left": true})
	print("STAGE left x2 -> ", main.stage_cur, " (3 = random)")
	_step({}, {"esc": true})
	print("STAGE esc (cpu) -> ", main.mode, " done ", main.sel_done, " step ", main.sel_step, " stage ", main.stage_i)
	_begin(false, false)
	_step({}, {"esc": true})
	print("STAGE esc (2p) -> ", main.mode, " done ", main.sel_done, " step ", main.sel_step)
	_begin(true, true)
	_step({}, {"esc": true})
	print("STAGE esc (training) -> ", main.mode, " done ", main.sel_done, " step ", main.sel_step)
	_begin(false, false)
	_step({}, {}, {"right": true}); _step({}, {}, {"right": true}); _step({}, {}, {"p": true})
	print("STAGE 2p picked by P2 -> ", main.mode, " stage ", main.stage_i, " replay head ", main.rp_head["stage"])
	var h: Dictionary = main.rp_head.duplicate()
	h["n"] = 0; h["frames"] = ""
	# REMATCH keeps the stage, the title goes back to the first one
	main.mode = "matchend"
	main.end_idx = 0
	main.inputs = [_n(), _n()]
	main.inputs[0]["p"] = true
	main._update_end_menu()
	print("STAGE after rematch ", main.stage_i)
	main._to_title()
	print("STAGE on the title ", main.stage_i)
	main.start_replay(h)
	print("STAGE in the replay ", main.stage_i)
	h.erase("stage")
	main._to_title()
	main.start_replay(h)
	print("STAGE in an old replay ", main.stage_i)
	main._to_title()
	_begin(true, false)
	var seen := {}
	for t in 40:
		main.stage_cur = 3
		main.mode = "stage"
		_step({"p": true})
		seen[main.stage_i] = true
	print("STAGE random gives ", seen.size(), " different stages")
	var a := _demo(0)
	print("STAGE same match on every stage: ", a == _demo(1), " ", a == _demo(2))
	return true
