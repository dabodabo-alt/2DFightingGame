extends SceneTree
# 10ビット入力（main の pack_input / unpack_input）を確かめる
const Config = preload("res://scripts/config.gd")
const Main = preload("res://scripts/main.gd")
var main
var n := 0
const NAMES := ["l", "r", "u", "d", "lp", "mp", "hp", "lk", "mk", "hk"]
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _raw_of(bits: int) -> Dictionary:
	var r := {}
	for k in NAMES.size():
		r[NAMES[k]] = (bits >> k) & 1 == 1
	return r
## the fighter fields as _poll built them before the 10-bit change
func _old(raw: Dictionary, pr: Dictionary) -> Dictionary:
	var o := {"x": int(raw["r"]) - int(raw["l"]), "y": int(raw["d"]) - int(raw["u"]), "special": "",
		"srhold": raw["hp"] and raw["hk"]}
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		o[b] = raw[b] and not pr.get(b, false)
	return o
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
	# every 10-bit value against a spread of previous values: round trip and same result as the old _poll
	var bad := 0
	var checked := 0
	for bits in 1024:
		var raw := _raw_of(bits)
		if Main.pack_input(raw) != bits:
			bad += 1
		for prev in [0, 1023, bits, bits ^ 0x3F0, (bits * 7) & 1023, (bits >> 1) | 16]:
			checked += 1
			if Main.unpack_input(bits, prev) != _old(raw, _raw_of(prev)):
				bad += 1
	print("BITS all values: %d checked, %d mismatches" % [checked, bad])
	# through the real keys: hold D + O, then add L (HP+HK held), release O
	var k: Dictionary = Config.keys[0]
	main._poll()
	_key(int(k["r"][0]), true)
	_key(int(k["hp"][0]), true)
	main._poll()
	var a := "bits=%d x=%d hp=%s srhold=%s" % [main.in_bits[0], main.inputs[0]["x"], main.inputs[0]["hp"], main.inputs[0]["srhold"]]
	_key(int(k["hk"][0]), true)
	main._poll()
	var b := "bits=%d hp=%s hk=%s srhold=%s" % [main.in_bits[0], main.inputs[0]["hp"], main.inputs[0]["hk"], main.inputs[0]["srhold"]]
	_key(int(k["hp"][0]), false)
	main._poll()
	var c := "bits=%d prev=%d srhold=%s p=%s" % [main.in_bits[0], main.prev_bits[0], main.inputs[0]["srhold"], main.inputs[0]["p"]]
	print("BITS keys: [D+HP] %s / [+HK] %s / [HP up] %s" % [a, b, c])
	for code in [k["r"][0], k["hk"][0]]:
		_key(int(code), false)
	return true
