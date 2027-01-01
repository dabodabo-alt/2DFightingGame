extends SceneTree
## KINTANA: 全技の発生・有利・ダメージ（直接出す）、実際のコマンド入力で出るか、突進停止、超必殺の全ヒット・ガード、吸い込み、玉くぐり、体力
## 実行: Godot --headless --path . -s tests/test_kintana.gd -- part=1〜4（1 フレーム・コマンド / 2 リーチ・連打・キャンセル / 3・4 2技の交互ループ 中央・画面端。なし = 1と2）
var main
var n := 0
const BTN := ["lp", "mp", "hp", "lk", "mk", "hk"]


func _n(x: int = 0, y: int = 0, b := "") -> Dictionary:
	var d := {"x": x, "y": y, "p": b != "", "k": false, "start": false, "up": false, "down": false, "left": false, "right": false, "special": ""}
	for k in BTN:
		d[k] = k == b
	return d


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _begin(dist: float, c1 := 2, c2 := 0) -> void:
	main.vs_cpu = false
	main.training = false
	main.demo = false
	main._start_match(c1, c2)
	main.mode = "fight"
	main.ai = [null, null]
	main.p1.pos = Vector2(260.0 - dist / 2.0, 0)
	main.p2.pos = Vector2(260.0 + dist / 2.0, 0)
	for k in 6:
		_go(_n(), _n())


func _go(a: Dictionary, b: Dictionary) -> void:
	main.inputs = [a, b]
	main._update_game()


func _free(f) -> bool:
	return f.is_actionable()


## [発生, 有利, ダメージ, ヒット数]
func _measure(m: String, block: bool, dist := 30.0) -> Array:
	_begin(dist)
	var p1 = main.p1
	var p2 = main.p2
	p1.meter = 100.0
	var low: bool = p1.move_data(m).get("lvl", "") == "low"
	var i2 := _n(1 if block else 0, 1 if block and low else 0)
	for k in 8:
		_go(_n(), i2)
	p2.pos.x = p1.pos.x + dist
	var hp0: float = p2.hp
	p1.move_str = m.right(1)
	p1._start_move(m)
	var st := -1
	var t := 0
	var f1 := -1
	var f2 := -1
	var kd := false
	var hits := 0
	var game := 1
	while t < 400:
		t += 1
		var wait: bool = main.freeze > 0 or main.hitstop > 0
		var h: float = p2.hp
		_go(_n(), i2)
		if not wait:
			game += 1
		if p2.state in ["hitstun", "blockstun", "juggle"] and st < 0:
			st = game
		if p2.hp < h - 0.01 or (block and not wait and p2.state == "blockstun" and p2.state_t == 0):
			hits += 1
		if p2.state in ["juggle", "down"]:
			kd = true
		if f1 < 0 and _free(p1):
			f1 = game
		if st > 0 and f2 < 0 and _free(p2):
			f2 = game
		if f1 > 0 and (f2 > 0 or kd or st < 0):
			break
	return [st, "KD" if kd else (str(f2 - f1 - 1) if st > 0 else "-"), hp0 - p2.hp, hits, f1 - 1]


func _reach(m: String, c: int, crouch := false) -> float:
	var best := 0.0
	for d in range(28, 200, 2):
		_begin(float(d), c)
		main.p1.meter = 100.0
		main.p1.move_str = m.right(1)
		main.p2.pos.x = main.p1.pos.x + d
		main.p1._start_move(m)
		var hit := false
		for t in 110:
			_go(_n(), _n(0, 1 if crouch else 0))
			if main.p2.state in ["hitstun", "juggle"]:
				hit = true
				break
		if not hit:
			break
		best = d
	return best


func _cmd(seq: Array, btn: String) -> String:
	_begin(200.0)
	main.p1.meter = 100.0
	for d in seq:
		for k in 2:
			_go(_n([0, -1, 0, 1, -1, 0, 1, -1, 0, 1][d], 1 if d <= 3 else 0), _n())
	var last: int = seq[-1]
	_go(_n([0, -1, 0, 1, -1, 0, 1, -1, 0, 1][last], 1 if last <= 3 else 0, btn), _n())
	var out: String = main.p1.move_name if main.p1.state == "attack" else main.p1.state
	return out


## 同じ通常技を押し続けて、途切れずに何ヒットするか（wall = 相手が画面端）
func _loop(c: int, y: int, b: String, wall: bool) -> int:
	_begin(30.0, c, 0)
	if wall:
		main.p2.pos.x = 500.0
		main.p1.pos.x = 470.0
	var hits := 0
	for t in 500:
		var h: float = main.p2.hp
		_go(_n(0, y, b if t % 2 == 0 else ""), _n())
		if main.p2.hp < h:
			hits += 1
		elif hits > 0 and main.p2.state != "hitstun":
			break
	return hits


## a と b を交互に最速で出し続けて何ヒットつながるか（永久コンボがないことの確認。最大 30 で打ち切り）
func _pair(c: int, a: Array, b: Array, wall: bool) -> int:
	_begin(30.0, c, 0)
	if wall:
		main.p2.pos.x = 500.0
		main.p1.pos.x = 470.0
	var hits := 0
	var k := 0
	var last := -1
	for t in 900:
		var h: float = main.p2.hp
		var p = main.p1
		if p.state == "attack" and p.move_serial != last:
			last = p.move_serial
			k += 1
		var m: Array = b if k % 2 else a
		_go(_n(0, m[0], m[1] if t % 2 == 0 else ""), _n())
		if main.p2.hp < h:
			hits += 1
			main.p2.hp = 100.0
		elif hits > 0 and main.p2.state != "hitstun":
			break
		if hits >= 30:
			break
	return hits


## 通常技 → 必殺技のキャンセルが途切れずにつながるか
func _cancel_m(m: String, sp: Array) -> String:
	return _cancel(m, sp[0], sp[1], 36.0)


func _cancel(m: String, sp: String, strength: String, dist: float) -> String:
	_begin(dist)
	main.p1.meter = 100.0
	main.p1._start_move(m)
	var hits := 0
	var sent := false
	for t in 120:
		var h: float = main.p2.hp
		var i := _n()
		if hits == 1 and not sent and main.hitstop == 0:
			i["special"] = sp
			i["str"] = strength
			sent = true
		_go(i, _n())
		if main.p2.hp < h:
			hits += 1
		elif hits == 1 and main.p2.state == "idle":
			return "no"
		if hits == 2:
			return "combo"
	return "whiff(%d)" % hits


func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	main.set_physics_process(false)
	main.gk = {}
	for k in ["enter", "confirm", "reset", "esc", "pause", "back", "padback", "music", "fullscreen", "rec", "play"]:
		main.gk[k] = false
	var moves: Array = main.chars[2]["moves"].keys()
	var part := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = int(a.substr(5))
	if part in [0, 1]:
		for m in moves:
			var mv: Dictionary = main.chars[2]["moves"][m]
			if m.begins_with("j_") or m in ["rush_stop", "star2", "star3", "star4", "star5", "gulp2"]:
				continue
			var h := _measure(m, false)
			var b := _measure(m, true)
			print("KIN %s startup %d(table %d) hit %s block %s dmg %.1f hits %d chip %.1f blocked %d total %d" % [m, h[0], int(mv["s"]) + 2, h[1], b[1], h[2], h[3], b[2], b[3], b[4]])
		for c in [[[2, 3, 6], "lp"], [[2, 3, 6], "hp"], [[2, 3, 6], "lk"], [[2, 3, 6], "hk"], [[6, 2, 3], "mp"], [[2, 1, 4], "mk"], [[2, 1, 4], "lp"],
				[[2, 3, 6, 2, 3, 6], "hp"], [[2, 3, 6, 2, 3, 6], "lk"], [[6], "mp"], [[5], "hk"], [[2], "hk"]]:
			print("KINCMD %s+%s -> %s" % [str(c[0]), c[1], _cmd(c[0], c[1])])
		# 突進中に K で停止
		_begin(200.0)
		main.p1.move_str = "m"
		main.p1._start_move("rush_m")
		for t in 8:
			_go(_n(), _n())
		_go(_n(0, 0, "lk"), _n())
		var t1 := 0
		print("KINSTOP state ", main.p1.move_name, " moved ", snappedf(main.p1.pos.x - 160.0, 0.1))
		while not main.p1.is_actionable() and t1 < 60:
			t1 += 1
			_go(_n(), _n())
		print("KINSTOP free after ", t1)
	if part == 3 or part == 4:
		var all := [[0, "lp"], [0, "mp"], [0, "hp"], [0, "lk"], [0, "mk"], [0, "hk"], [1, "lp"], [1, "mp"], [1, "lk"], [1, "mk"]]
		for c in [0, 2]:
			var top := []
			for a in all:
				for b in all:
					top.append([_pair(c, a, b, part == 4), "%s%s>%s%s" % ["cr_" if a[0] else "st_", a[1], "cr_" if b[0] else "st_", b[1]]])
			top.sort_custom(func(x, y): return x[0] > y[0])
			print("KINPAIR %s %s longest: %s" % [main.chars[c]["name"], "corner" if part == 4 else "midscreen", str(top.slice(0, 6))])
		return true
	if part != 1:
		for c in [0, 2]:
			for m in ["st_lp", "st_mp", "st_hp", "st_lk", "st_mk", "st_hk", "cr_lp", "cr_mp", "cr_lk", "cr_mk", "cr_hk"]:
				print("KINREACH %s %s %.0f" % [main.chars[c]["name"], m, _reach(m, c)])
		for m in ["rush_l", "rush_m", "rush_h", "slide_l", "slide_m", "slide_h", "flip_l", "flip_m", "flip_h", "breach_h", "gulp1", "star1"]:
			print("KINREACH KINTANA %s %.0f" % [m, _reach(m, 2)])
		# すべり込みで玉をくぐる
		for m in ["slide_m", "rush_m"]:
			_begin(150.0)
			main.p2.move_str = "m"
			main.p2._start_move("fireball")
			for t in 22:
				_go(_n(), _n())
			main.p1.move_str = "m"
			main.p1._start_move(m)
			var got := false
			for t in 45:
				_go(_n(), _n())
				got = got or main.p1.state == "hitstun"
			print("KINUNDER %s hit by fireball: %s" % [m, got])
		# めくり: 中K は通り過ぎた相手に当たる、大K は当たらない
		for m in ["j_mk", "j_hk"]:
			var crossed := 0
			for d in range(20, 90, 4):
				_begin(float(d))
				for t in 90:
					var p = main.p1
					_go(_n(1 if t < 8 else 0, -1 if t < 8 else 0, m.substr(2) if t > 20 and p.state == "air" and not p.air_attacked and absf(p.pos.x - main.p2.pos.x) < 14.0 else ""), _n())
					if main.p2.state == "hitstun" and p.pos.x > main.p2.pos.x:
						crossed += 1
						break
			print("KINCROSS %s cross-up hits %d" % [m, crossed])
		for c in [0, 2]:
			for k in [[0, "lp"], [0, "mp"], [0, "hp"], [0, "lk"], [0, "mk"], [1, "lp"], [1, "mp"], [1, "lk"]]:
				print("KINLOOP %s %s%s midscreen %d corner %d" % [main.chars[c]["name"], "cr_" if k[0] else "st_", k[1], _loop(c, k[0], k[1], false), _loop(c, k[0], k[1], true)])
		for m in ["st_lp", "cr_lp", "st_lk", "cr_lk", "st_mp", "cr_mp", "st_mk", "cr_mk", "st_hp", "st_hk"]:
			var line := ""
			for sp in [["fireball", "l"], ["fireball", "m"], ["fireball", "h"], ["slide", "l"], ["slide", "m"], ["upper", "l"], ["super", "h"], ["super2", "h"]]:
				line += " %s_%s=%s" % [sp[0], sp[1], _cancel_m(m, sp)]
			print("KINCANCEL ", m, line)
		_begin(60.0)
		print("KINHP ", main.p1.hp, "/", main.p1.max_hp(), " vs ", main.p2.hp)
	return true
