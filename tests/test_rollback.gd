extends SceneTree
# 状態の保存と巻き戻し（main.save_state / load_state）の同期テスト。
# 毎フレーム「ROLL フレーム前の状態に戻して、同じ入力でやり直す」をしながら試合を最後まで進め、
# (1) やり直した後の状態が、戻る前の状態と同じか  (2) 試合全体が巻き戻しなしの試合と全フレーム同じか を見る。
# 効果音が二重に鳴らないこと（巻き戻してやり直した分は鳴らさない）も数える。
# 最後に、オンラインと同じく「2P の入力が DELAY フレーム遅れて届く（それまでは予測で進め、届いたら巻き戻して直す）」試合も見る。
const DELAY := 4
const Config = preload("res://scripts/config.gd")
const ROLL := 8
var main
var n := 0
var rng := RandomNumberGenerator.new()
var dir_x := [0, 0]
var dir_y := [0, 0]
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _plain(v):
	if v is Object:
		if v == main.p1: return "<P1>"
		if v == main.p2: return "<P2>"
		return "<obj>"
	if v is Array:
		return v.map(func(x): return _plain(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _plain(v[k])
		return d
	return v
func _flat(v, path: String, out: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			_flat(v[k], path + "/" + str(k), out)
	elif v is Array:
		for i in v.size():
			_flat(v[i], path + "/" + str(i), out)
	else:
		out[path] = var_to_str(v)
func _snap_flat() -> Dictionary:
	var s: Dictionary = main.save_state()
	var out := {}
	_flat(_plain(s), "", out)
	return out
func _diff(a: Dictionary, b: Dictionary) -> String:
	var r := []
	for k in a:
		if not b.has(k) or a[k] != b[k]:
			r.append("%s: %s vs %s" % [k, a[k], b.get(k, "-")])
	for k in b:
		if not a.has(k):
			r.append("%s: - vs %s" % [k, b[k]])
	return ", ".join(r.slice(0, 8))
var dbg_ref0 := {}
func _hash() -> int:
	return var_to_str(_plain(main.save_state())).hash()
func _mash(side: int) -> Dictionary:
	var d: Dictionary = main._idle_input()
	if rng.randf() < 0.08:
		dir_x[side] = rng.randi_range(-1, 1)
		dir_y[side] = [0, 0, 0, 1, -1][rng.randi_range(0, 4)]
	d["x"] = dir_x[side]
	d["y"] = dir_y[side]
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = rng.randf() < 0.03
	if rng.randf() < 0.01:
		d["hp"] = true
		d["hk"] = true
		d["srhold"] = true
	return d
func _begin(mode: String, c1: int, c2: int, sd: int) -> void:
	main.demo = mode == "demo"
	main.vs_cpu = mode != "2p"
	main.training = false
	main.next_seed = sd
	main._start_match(c1, c2, 0, 1)
	main.rp_recording = false
	main._poll()
	for k in main.gk:
		main.gk[k] = false
## player 2's input arrives DELAY frames late: until then repeat its last known direction (no button presses),
## and when the real input of frame c arrives, go back to c and play c .. now again.
func _guess(ins: Array, f: int, known: int) -> Array:
	if f <= known:
		return ins[f]
	var g: Dictionary = main._idle_input()
	if known >= 0:
		g["x"] = ins[known][1]["x"]
		g["y"] = ins[known][1]["y"]
	return [ins[f][0], g]
func _predicted(c: Array, sd: int, ins: Array, ref: Array, ref_snd: int) -> void:
	_begin(c[0], c[1], c[2], sd)
	var snd0: int = main.sfx.played
	var states := []
	var first_diff := -1
	var t := 0
	var fixes := 0
	while main.mode != "matchend" and t < 20000:
		states.append(main.save_state())
		_step(_guess(ins, t, t - DELAY))
		var c_f := t - DELAY + 1   # this frame's input of player 2 has just arrived
		if c_f >= 0:
			if ins[c_f][1] != _guess(ins, c_f, c_f - 1)[1]:
				fixes += 1
				main.load_state(states[c_f])
				for f in range(c_f, t + 1):
					states[f] = main.save_state()   # the states after c_f change too
					_step(_guess(ins, f, c_f))
					if f == c_f and _hash() != ref[c_f] and first_diff < 0:
						first_diff = c_f
		t += 1
	# the end of the match is final everywhere
	if _hash() != ref[mini(t, ref.size()) - 1] and first_diff < 0:
		first_diff = t - 1
	print("ROLLBACK 2p, P2 input %d frames late: %d frames (ref %d), %d corrections, differs from the real match at %d, sounds %d (real match %d; extra = sounds of guessed frames that didn't happen)" % [DELAY,
		t, ref.size(), fixes, first_diff, main.sfx.played - snd0, ref_snd])
func _step(inp: Array) -> void:
	main.inputs = [inp[0].duplicate(), inp[1].duplicate()]
	main._update_game()
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	var cfg := [Config.rounds_idx, Config.time_idx]
	Config.rounds_idx = 1
	Config.time_idx = 0
	rng.seed = 4242
	# 引数なし = REN / TORA、`-- pamuo` = PAMUO 入り
	var pamuo := "pamuo" in OS.get_cmdline_user_args()
	var cases: Array = ([["2p", 2, 1], ["cpu", 0, 2], ["demo", 2, 2]] if pamuo else [["2p", 0, 1], ["cpu", 1, 0], ["demo", 0, 0]])
	# `only=0〜2` で1種類だけ（分けて同時に動かすと早い）
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			cases = [cases[int(arg.substr(5))]]
	for c in cases:
		# the inputs for the whole match, made up front so both runs get the same ones
		var ins := []
		for t in 20000:
			ins.append([_mash(0), _mash(1)])
		var sd := rng.randi()
		_begin(c[0], c[1], c[2], sd)
		var ref := []
		var t := 0
		var snd0: int = main.sfx.played
		while main.mode != "matchend" and t < 20000:
			_step(ins[t])
			ref.append(_hash())
			if t == 0:
				dbg_ref0 = _snap_flat()
			t += 1
		var ref_snd: int = main.sfx.played - snd0
		_begin(c[0], c[1], c[2], sd)
		snd0 = main.sfx.played
		var states := []
		var bad_roll := -1
		var first_diff := -1
		var save_us := 0
		var load_us := 0
		var step_us := 0
		var rolls := 0
		t = 0
		while main.mode != "matchend" and t < 20000:
			var u := Time.get_ticks_usec()
			states.append(main.save_state())   # states[t] = before frame t
			save_us += Time.get_ticks_usec() - u
			u = Time.get_ticks_usec()
			_step(ins[t])
			step_us += Time.get_ticks_usec() - u
			var h := _hash()
			if t == 0 and _hash() != ref[0]:
				print("DBG frame0 vs ref: ", _diff(dbg_ref0, _snap_flat()))
			var before := _snap_flat() if bad_roll < 0 else {}
			if t >= ROLL - 1:
				var from := t - ROLL + 1
				u = Time.get_ticks_usec()
				main.load_state(states[from])
				load_us += Time.get_ticks_usec() - u
				rolls += 1
				for f in range(from, t + 1):
					_step(ins[f])
				if _hash() != h and bad_roll < 0:
					bad_roll = t
					print("DBG roll at %d: " % t, _diff(before, _snap_flat()))
			if t < ref.size() and _hash() != ref[t] and first_diff < 0:
				first_diff = t
			if states.size() > ROLL:
				states[states.size() - ROLL - 1] = null   # keep only the last ROLL states
			t += 1
		var roll_snd: int = main.sfx.played - snd0
		print("ROLLBACK %s sounds: %d without rollback, %d with (same inputs: must be equal)" % [c[0], ref_snd, roll_snd])
		if c[0] == "2p":
			_predicted(c, sd, ins, ref, ref_snd)
		var size := var_to_bytes(_plain(main.save_state())).size()
		print("ROLLBACK %s: %d frames (ref %d), %s %d-%d %s, rollback mismatch at %d, differs from no-rollback run at %d" % [c[0], t, ref.size(),
			main.p1.data["name"], main.p1.wins, main.p2.wins, main.p2.data["name"], bad_roll, first_diff])
		print("ROLLBACK %s cost: save %.1f us, load %.1f us, one game frame %.1f us, state ~%d bytes, %d rollbacks of %d frames" % [c[0],
			float(save_us) / t, float(load_us) / rolls, float(step_us) / t, size, rolls, ROLL])
	Config.rounds_idx = cfg[0]
	Config.time_idx = cfg[1]
	return true
