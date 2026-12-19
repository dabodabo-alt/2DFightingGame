extends SceneTree
const Config = preload("res://scripts/config.gd")
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _key(code: int, p: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = p
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	var hp: int = Config.keys[0]["hp"][0]
	var hk: int = Config.keys[0]["hk"][0]
	main._poll()
	_key(hp, true)
	main._poll()
	var a: bool = main.inputs[0]["srhold"]
	_key(hk, true)
	main._poll()
	var b: bool = main.inputs[0]["srhold"]
	main._poll()
	var c: bool = main.inputs[0]["srhold"]
	_key(hp, false)
	main._poll()
	print("POLL srhold: HP only %s, HP+HK %s, still held %s, HP released %s" % [a, b, c, main.inputs[0]["srhold"]])
	_key(hk, false)
	return true
