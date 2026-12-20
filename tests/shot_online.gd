extends SceneTree
# インターネット対戦の画面（日本語）: メニュー・部屋コード表示・自動で開けなかったとき・コード入力。--headless なしで動かす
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
		main.net_idx = 2
	if n == 15:
		_shot("online_menu_ja")
		main.net_inet = true
		main.mode = "lan_host"
		main.net.upnp_state = "ok"
		main.net.ext_ip = "203.0.113.45"
	if n == 30:
		_shot("online_host_ja")
		main.net.upnp_state = "fail"
		main.net.upnp_err = "NO UPNP ROUTER FOUND"
	if n == 45:
		_shot("online_fail_ja")
		main.net.upnp_state = ""
		main.mode = "lan_ip"
		main.net_ip_text = "J4YEF-K61F3"
	if n == 60:
		_shot("online_code_ja")
		return true
	return false
