extends SceneTree
# LAN 対戦の画面（日本語）: メニュー・部屋待ち・部屋一覧・IP 入力・キャラ選択・試合中・試合後。--headless なしで動かす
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
		_shot("lan_menu_ja")
		main.net.host()
		main.mode = "lan_host"
	if n == 30:
		_shot("lan_host_ja")
		main.net.close()
		main.net.listen_rooms()
		main.mode = "lan_join"
	if n > 30 and n < 45:
		main.net.rooms = {"192.168.1.12": {"name": "DESKTOP-PC", "ms": Time.get_ticks_msec()}, "192.168.1.20": {"name": "NOTE-PC", "ms": Time.get_ticks_msec()}}
	if n == 45:
		_shot("lan_join_ja")
		main.mode = "lan_ip"
		main.net_ip_text = "192.168.1.12"
	if n == 60:
		_shot("lan_ip_ja")
		main.net.close()
		main.mode = "lan_select"
		main.net.side = 0
		main.net_sel = {"c": 0, "col": 0, "ready": true}
		main.net_peer_sel = {"c": 1, "col": 2, "ready": false}
	if n > 60 and n < 75:
		main.mode = "lan_select"
	if n == 75:
		_shot("lan_select_ja")
		main.vs_cpu = false
		main._start_match(0, 1, 0, 2)
		main.ai = [null, null]
		main.net_on = true
		main.net.ping_ms = 23
		main.set_physics_process(false)
	if n > 75 and n < 200:
		main.mode_t += 0
		main._update_game()
		main.queue_redraw()
		main._redraw_world()
	if n == 200:
		_shot("lan_match_ja")
		main.p1.wins = 2
		main.mode = "matchend"
		main.mode_t = 100
		main.net_peer_end = 0
		main.queue_redraw()
	if n == 210:
		_shot("lan_end_ja")
		main.net_on = false
		return true
	return false
