extends SceneTree
# オンライン（ルームマッチ）の画面（日本語）: メニュー・コード表示・同じネットワーク専用の警告・コード入力・キャラ選択・試合後。--headless なしで動かす
# UPnP は実際には使わない（ルーターの設定を変えないように、状態だけ書き換える）
const Loc = preload("res://scripts/loc.gd")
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
		Loc.lang = 1
		main.mode = "lan"
		main.net_idx = 0
	if n == 15:
		_shot("online_menu_ja")
		main.mode = "lan_host"
		main.net.upnp_state = "ok"
		main.net.room_code = "J4YEF-K61F3"
	if n == 30:
		_shot("online_host_ja")
		main.net.upnp_state = "fail"
		main.net.upnp_err = "NO UPNP ROUTER FOUND"
	if n == 45:
		_shot("online_fail_ja")
		main.net.upnp_state = ""
		main.mode = "lan_code"
		main.net_code_text = "J4YEF-K61"
	if n == 60:
		_shot("online_code_ja")
		main.mode = "lan_select"
		main.net.side = 0
		main.net_sel = {"c": 0, "col": 0, "ready": true}
		main.net_peer_sel = {"c": 1, "col": 2, "ready": false}
	if n == 75:
		_shot("online_select_ja")
		main.net_sel["ready"] = false
		main.net_stage_step = true
		main.stage_cur = 2
	if n == 80:
		_shot("online_stage_ja")
		main._start_match(0, 1, 0, 2)
		main.ai = [null, null]
		main.net_on = true
		main.net.ping_ms = 23
		main.set_physics_process(false)
		main.p1.wins = 2
		main.mode = "matchend"
		main.mode_t = 100
		main.net_peer_end = 0
		main.queue_redraw()
	if n == 95:
		_shot("online_end_ja")
		return true
	return false
