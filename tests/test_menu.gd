extends SceneTree
## タイトルの階層メニュー（対戦／トレーニング／オプション）を実際の入力でたどり、行き先と戻り先を確かめる
const Replay = preload("res://scripts/replay.gd")
var main
var n := 0
func _step(key := "") -> void:
	for i in 2:
		var d: Dictionary = main._neutral()
		for k in ["b", "start", "up", "down", "left", "right", "up_rep", "down_rep", "srhold"]: d[k] = false
		main.inputs[i] = d
	for k in main.gk: main.gk[k] = false
	if key in ["up", "down", "p"]: main.inputs[0][key] = true
	elif key != "": main.gk[key] = true
	match main.mode:
		"title": main._update_title()
		"options": main._update_options()
		"select": main._update_select()
		"replays": main._update_replays()
		"lan": main._update_lan()
		_: main._update_game()
func _go(keys: Array) -> void:
	for k in keys: _step(k)
func _at() -> String:
	if main.mode != "title":
		return "%s cpu=%s tr=%s demo=%s" % [main.mode, main.vs_cpu, main.training, main.demo]
	return "title/%s > %s" % [main.menu_page, main.MENUS[main.menu_page][main.menu_idx]]
func _expect(what: String, want: String) -> void:
	print("MENU %s %s: %s" % ["OK" if _at() == want else "NG (want %s)" % want, what, _at()])
func _initialize() -> void:
	Replay.DIR = "user://test_replays_menu"   # empty list; never touch the player's own replays
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	_expect("first screen", "title/start > GAME START")
	_step("esc"); _expect("esc on the first screen", "title/start > GAME START")
	_go(["up", "down"]); _expect("up / down on the first screen", "title/start > GAME START")
	_step("enter"); _expect("enter: modes", "title/home > BATTLE")
	_step("esc"); _expect("esc at home", "title/start > GAME START")
	_step("padback"); _expect("pad back on the first screen", "title/start > GAME START")
	_step("p"); _expect("x button: modes", "title/home > BATTLE")
	_step("p"); _expect("battle", "title/battle > OFFLINE")
	_step("p"); _expect("offline", "title/offline > VS CPU")
	_step("p"); _expect("vs cpu", "select cpu=true tr=false demo=false")
	_step("esc"); _expect("back from select", "title/offline > VS CPU")
	_go(["down", "p"]); _expect("vs 2p", "select cpu=false tr=false demo=false")
	_step("padback"); _expect("back from 2p select", "title/offline > VS 2P")
	_go(["down", "p"]); _expect("demo", "intro cpu=true tr=false demo=true")
	_step("enter"); _expect("demo enter", "title/home > BATTLE")
	_go(["p", "down", "p"]); _expect("online", "lan cpu=true tr=false demo=false")
	_step("esc"); _expect("back from online", "title/battle > ONLINE")
	_go(["down", "p"]); _expect("BACK row", "title/home > BATTLE")
	_go(["down", "p"]); _expect("training", "title/training > TRAINING")
	_step("p"); _expect("training select", "select cpu=true tr=true demo=false")
	_step("back"); _expect("back from training select", "title/training > TRAINING")
	_go(["down", "p"]); _expect("combo dojo stays", "title/training > COMBO DOJO")
	_go(["down", "p"]); _expect("replay", "replays cpu=true tr=false demo=false")
	_step("esc"); _expect("back from replay", "title/training > REPLAY")
	_step("esc"); _expect("training esc", "title/home > TRAINING")
	_go(["down", "p"]); _expect("options", "options cpu=true tr=false demo=false")
	main._to_menu("home")   # leaving OPTIONS for real would save the settings file
	_expect("back from options", "title/home > OPTIONS")
	return true
