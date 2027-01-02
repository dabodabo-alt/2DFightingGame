extends SceneTree
## トレーニング設定のページ分け: 全ページに入れて戻れる、全項目に文言がある、値が変わる、ESC / ○ で1段階戻る、動作項目の行き先
## 実行: --headless --path . -s tests/test_trmenu.gd（全行 OK）
const Loc = preload("res://scripts/loc.gd")
var main
var ng := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		ng += 1
	print("TRMENU %s %s" % ["OK" if ok else "NG", what])


func _press(key := "") -> void:
	var d: Dictionary = main._neutral()
	d.merge({"start": false, "up": false, "down": false, "left": false, "right": false, "p": false}, true)
	if key in ["up", "down", "left", "right", "p"]:
		d[key] = true
	for g in main.gk:
		main.gk[g] = false
	if key in ["pause", "padback"]:
		main.gk[key] = true
	main.inputs = [d, main._neutral()]
	main._update_game()
	for g in main.gk:
		main.gk[g] = false


func _open(page: String) -> void:
	main.tr.menu_home = 0
	if main.paused:
		main.paused = false
	_press("pause")
	var i := 0
	for it in main.tr.PAGES["home"][1]:
		if it[1] == ">" + page:
			break
		i += 1
	for k in i:
		_press("down")
	_press("p")


func _process(_d: float) -> bool:
	if main == null:
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		return false
	main.set_physics_process(false)
	main.training = true
	main.vs_cpu = true
	main._start_match(0, 1)
	_press()
	var tr = main.tr
	var seen := {}
	for pg in tr.PAGES:
		var miss := []
		for s in [tr.PAGES[pg][0]] + tr.PAGES[pg][1].map(func(it): return it[0]):
			if not Loc.T.has(s):
				miss.append(s)
		_check(miss.is_empty(), "%s words translated %s" % [pg, miss])
		for it in tr.PAGES[pg][1]:
			if it[1] != "" and not it[1].begins_with(">"):
				seen[it[1]] = seen.get(it[1], 0) + 1
	_check(seen.size() == tr.settings.size() and seen.values().max() == 1, "every setting is on exactly one page (%d / %d)" % [seen.size(), tr.settings.size()])
	for pg in ["dummy", "display", "state", "record"]:
		_open(pg)
		_check(main.paused and tr.menu_page == pg and tr.menu_idx == 0, "open " + pg)
		var items: Array = tr.PAGES[pg][1]
		var bad := []
		for i in items.size():
			var key: String = items[i][1]
			if key != "":
				var was: int = tr.settings[key]
				_press("right")
				if tr.settings[key] != (was + 1) % items[i][2].size():
					bad.append(key)
				_press("left")
				if tr.settings[key] != was:
					bad.append(key)
			if i < items.size() - 1:
				_press("down")
		_check(bad.is_empty(), "%s values change %s" % [pg, bad])
		_press("p")   # the last row is BACK
		_check(main.paused and tr.menu_page == "home" and tr.PAGES["home"][1][tr.menu_idx][1] == ">" + pg, pg + " BACK -> home, cursor kept")
		for k in ["pause", "padback"]:
			_open(pg)
			_press(k)
			_check(main.paused and tr.menu_page == "home", "%s %s -> home" % [pg, k])
			_press(k)
			_check(not main.paused, "home %s -> closed" % k)
	_open("record")
	_press("p")
	_check(not main.paused and tr.rec_state == 1, "RECORD DUMMY starts")
	tr.rec_state = 0
	_press("pause")
	_check(tr.menu_page == "home", "opens on home again")
	tr.menu_idx = 4
	_press("p")
	_check(main.cmdlist.open, "COMMAND LIST")
	_press("pause")
	_check(not main.cmdlist.open and main.paused and tr.menu_page == "home", "command list -> menu")
	tr.menu_idx = 7
	_press("p")
	_check(not main.paused, "RESUME")
	_press("pause")
	tr.menu_idx = 8
	_press("p")
	_check(main.mode == "title" and not main.training, "EXIT TO TITLE")
	print("TRMENU done, NG = %d" % ng)
	return true
