extends SceneTree
# タイトルの REPLAY・リプレイ一覧・再生中の画面（日本語）。--headless なしで動かす。保存先は user://test_replays
const Loc = preload("res://scripts/loc.gd")
const Replay = preload("res://scripts/replay.gd")
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://tests/shots/%s.png" % name)
func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		Replay.DIR = "user://test_replays"
		DirAccess.make_dir_recursive_absolute(Replay.DIR)
		for f in DirAccess.get_files_at(Replay.DIR):
			DirAccess.remove_absolute(Replay.DIR + "/" + f)
		var rows := [["cpu", "REN", "TORA", 2, 1], ["2p", "TORA", "TORA", 0, 2], ["demo", "REN", "TORA", 2, 0], ["cpu", "TORA", "REN", 2, 0]]
		for i in rows.size():
			var r: Array = rows[i]
			Replay.save({"mode": r[0], "c": [0, 1], "col": [0, 1], "rounds_idx": 1, "time_idx": 2, "seed": 5 + i,
				"skill": [0.65, 0.65], "names": [r[1], r[2]], "wins": [r[3], r[4]], "date": "12/20 1%d:2%d" % [i, i]}, PackedByteArray())
		Loc.lang = 1
		main.menu_page = "training"
		main.menu_idx = 2
	if n == 20:
		_shot("replay_title_ja")
		main._open_replays()
		main.rp_idx = 2
	if n == 40:
		_shot("replay_list_ja")
		main.start_replay(main.rp_list[2])
	if n == 400:
		main.frame = 0
		_shot("replay_play_ja")
		main.rp_paused = true
	if n == 420:
		_shot("replay_pause_ja")
		main._end_replay()
		for f in DirAccess.get_files_at(Replay.DIR):
			DirAccess.remove_absolute(Replay.DIR + "/" + f)
		return true
	return false
