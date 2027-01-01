extends SceneTree
# リプレイ: 試合を記録して保存し、再生した試合が全フレーム同じになるかを確かめる。
# 保存先は user://test_replays（プレイヤーのリプレイには触らない）。人間の入力はでたらめなボタン操作。
const Config = preload("res://scripts/config.gd")
const Replay = preload("res://scripts/replay.gd")
var main
var n := 0
var rng := RandomNumberGenerator.new()
var dir_x := 0
var dir_y := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _state() -> String:
	var s := "%s %d %d %d|" % [main.mode, main.round_num, main.timer, main.projectiles.size()]
	for f in [main.p1, main.p2]:
		s += "%s %s %d %.4f,%.4f %.3f %.3f %.3f %d|" % [f.state, f.move_name, f.move_t, f.pos.x, f.pos.y,
			f.hp, f.meter, f.meter2, f.wins]
	return s
func _quiet_gk() -> void:
	for k in main.gk:
		main.gk[k] = false
## a mashing player: holds a direction for a while, presses buttons now and then (HP+HK together sometimes)
func _mash() -> Dictionary:
	var d: Dictionary = main._idle_input()
	if rng.randf() < 0.08:
		dir_x = rng.randi_range(-1, 1)
		dir_y = [0, 0, 0, 1, -1][rng.randi_range(0, 4)]
	d["x"] = dir_x
	d["y"] = dir_y
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		d[b] = rng.randf() < 0.03
	if rng.randf() < 0.01:
		d["hp"] = true
		d["hk"] = true
		d["srhold"] = true
	return d
## live match: humans mash; pause_at > 0 pauses for 20 frames there (paused frames are not game frames)
func _live(mode: String, pause_at: int) -> Array:
	main.demo = mode == "demo"
	main.vs_cpu = mode != "2p"
	main.training = false
	var lo := 1 if "pamuo" in OS.get_cmdline_user_args() else 0   # `-- pamuo` = PAMUO 入り
	main._start_match(rng.randi_range(lo, lo + 1), rng.randi_range(lo, lo + 1), 0, 1)
	var out := []
	var t := 0
	while main.mode != "matchend" and t < 20000:
		t += 1
		main._poll()
		_quiet_gk()
		if pause_at > 0 and t >= pause_at and t < pause_at + 20 and (main.mode == "fight" or main.paused):
			# ESC on the first and last of these frames (pause / resume), held buttons in between
			main.gk["pause"] = t == pause_at or t == pause_at + 19
			main.inputs = [_mash(), _mash()]
			main._update_game()
			continue
		main.inputs = [_mash(), _mash()]
		main._update_game()
		out.append(_state().hash())
	return out
func _play(d: Dictionary) -> Array:
	main.start_replay(d)
	var out := []
	var t := 0
	while main.mode != "matchend" and t < 20000:
		t += 1
		main._poll()
		_quiet_gk()
		main.inputs = [main._idle_input(), main._idle_input()]
		main._update_replay_play()
		out.append(_state().hash())
	return out
func _first_diff(a: Array, b: Array) -> int:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return i
	return -1 if a.size() == b.size() else mini(a.size(), b.size())
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	Replay.DIR = "user://test_replays"
	DirAccess.make_dir_recursive_absolute(Replay.DIR)
	for f in DirAccess.get_files_at(Replay.DIR):
		DirAccess.remove_absolute(Replay.DIR + "/" + f)
	var cfg := [Config.rounds_idx, Config.time_idx]
	Config.rounds_idx = 1   # 2 rounds to win
	Config.time_idx = 0     # 30 count
	rng.seed = 777
	for c in [["2p", 0], ["cpu", 0], ["demo", 0], ["2p", 400]]:
		var live := _live(c[0], c[1])
		var lst: Array = Replay.list()
		var d: Dictionary = lst[0]
		Config.rounds_idx = 0   # playback must use the recorded settings, not these
		Config.time_idx = 2
		var play := _play(d)
		var used: bool = Config.rounds_idx == 1 and Config.time_idx == 0
		for i in 200:   # let the playback end by itself and go back to the list
			main._poll()
			_quiet_gk()
			main._update_replay_play()
		var restored: bool = used and Config.rounds_idx == 0 and Config.time_idx == 2 and main.mode == "replays"
		print("REPLAY %s%s: %d frames, %s %d-%d %s, file %d bytes, first diff = %d, settings used + restored + back to list %s" % [c[0],
			" (paused at %d)" % c[1] if c[1] > 0 else "", live.size(), d["names"][0], int(d["wins"][0]), int(d["wins"][1]), d["names"][1],
			FileAccess.get_file_as_bytes(d["path"]).size(), _first_diff(live, play), restored])
		Config.rounds_idx = 1
		Config.time_idx = 0
	# keeps only the newest KEEP (and KEEP_DEMO demos)
	for i in 12:
		Replay.save({"mode": "2p" if i % 4 else "demo", "names": ["A", "B"], "wins": [i, 0]}, PackedByteArray([0, 0, 0, 0]))
	var kinds := {"demo": 0, "other": 0}
	for d in Replay.list():
		kinds["demo" if d["mode"] == "demo" else "other"] += 1
	print("REPLAY kept: %s (limits %d / %d)" % [kinds, Replay.KEEP, Replay.KEEP_DEMO])
	DirAccess.make_dir_recursive_absolute(Replay.DIR)
	for f in DirAccess.get_files_at(Replay.DIR):
		DirAccess.remove_absolute(Replay.DIR + "/" + f)
	Config.rounds_idx = cfg[0]
	Config.time_idx = cfg[1]
	return true
