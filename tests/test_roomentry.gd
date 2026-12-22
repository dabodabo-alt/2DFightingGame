extends SceneTree
# ルームコードの入力画面: 小文字で打っても大文字になる、余計な文字は入らない、BackSpace、間違ったコードは断る、正しいコードで接続画面へ、Esc で戻る
const Netplay = preload("res://scripts/netplay.gd")
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _key(code: int, uni := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.unicode = uni if down else 0
		e.pressed = down
		main._input(e)
func _type(t: String) -> void:
	for ch in t:
		_key(ch.to_upper().unicode_at(0), ch.unicode_at(0))
func _confirm(k: String) -> void:
	main.gk[k] = true
	main._update_lan()
	main.gk[k] = false
func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	main.set_physics_process(false)
	for k in main.gk:
		main.gk[k] = false
	print("ROOMENTRY menu: %s" % str(main.LAN_ITEMS))
	main.mode = "lan_code"
	main.net_code_text = ""
	_type("j4yef!-k61m")
	_key(KEY_BACKSPACE)
	print("ROOMENTRY typed: %s (J4YEF-K61)" % main.net_code_text)
	_confirm("confirm")
	print("ROOMENTRY short code: mode %s, %s" % [main.mode, main.net_msg])
	_type("f3")
	_confirm("confirm")
	print("ROOMENTRY full code: mode %s, looking for %s" % [main.mode, main.net.peer_ip])
	_confirm("esc")
	print("ROOMENTRY esc: mode %s, text kept %s, role '%s'" % [main.mode, main.net_code_text, main.net.role])
	quit()
	return true
