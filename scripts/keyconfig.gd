extends RefCounted
## Key config overlay. Opened with F3 from anywhere (title, options, select, fights, training),
## or from the OPTIONS screen / training menu. Driven by raw input events so it always works:
## arrows / W S = move, A D / left right = change, Enter / Space / pad A = select, Esc / pad B = back.
## Selecting an action waits for the next key (keyboard) or pad button (attack buttons only); Esc cancels.

const PF = preload("res://scripts/pixel_font.gd")
const Loc = preload("res://scripts/loc.gd")
const Config = preload("res://scripts/config.gd")
const OUTLINE := Color(0.1, 0.06, 0.13)

const ACTION_NAMES := {"u": "UP", "d": "DOWN", "l": "LEFT", "r": "RIGHT",
	"lp": "LIGHT PUNCH", "mp": "MEDIUM PUNCH", "hp": "HEAVY PUNCH",
	"lk": "LIGHT KICK", "mk": "MEDIUM KICK", "hk": "HEAVY KICK"}

var active := false
var player := 0
var idx := 0
var waiting := false
var wait_t := 0
var moved := false   # for the select sound


## Rows: 0 player, 1 controller, 2..11 actions, 12 reset, 13 back
func row_count() -> int:
	return 2 + Config.ACTIONS.size() + 2


func open() -> void:
	active = true
	idx = 0
	waiting = false


func close() -> void:
	active = false
	waiting = false
	Config.save_all()


func update(inputs: Array = []) -> void:
	if waiting:
		wait_t += 1
		return
	# holding up/down for 0.5 seconds auto-repeats (the first press comes from on_event)
	for inp in inputs:
		if inp.get("up_rep", false):
			idx = (idx + row_count() - 1) % row_count()
			moved = true
			break
		if inp.get("down_rep", false):
			idx = (idx + 1) % row_count()
			moved = true
			break


func _dev_choices() -> Array:
	return [-1, 0, 1, 2, 3, -2]


func _change(step: int) -> void:
	if idx == 0:
		player = 1 - player
	elif idx == 1:
		var ch := _dev_choices()
		var i := ch.find(int(Config.pad_dev[player]))
		Config.pad_dev[player] = ch[(maxi(i, 0) + step + ch.size()) % ch.size()]
	moved = true


func _confirm() -> void:
	if idx <= 1:
		_change(1)
	elif idx < 2 + Config.ACTIONS.size():
		waiting = true
		wait_t = 0
	elif idx == row_count() - 2:
		Config.reset_keys(player)
	else:
		close()


## Returns true when the event was used (main ignores it then).
func on_event(e: InputEvent) -> bool:
	if not active:
		return false
	if waiting:
		if wait_t < 2:
			return true   # ignore the press that opened the wait
		var act: String = Config.ACTIONS[idx - 2]
		if e is InputEventKey and e.pressed and not e.echo:
			var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			if code == KEY_ESCAPE:
				waiting = false
				return true
			Config.keys[player][act] = [code]
			waiting = false
			return true
		if e is InputEventJoypadButton and e.pressed and act in Config.ATTACKS:
			Config.pad[player][act] = e.button_index
			waiting = false
			return true
		if e is InputEventJoypadMotion and act in Config.ATTACKS and absf(e.axis_value) > 0.6:
			if e.axis == JOY_AXIS_TRIGGER_LEFT:
				Config.pad[player][act] = Config.PAD_LT
				waiting = false
			elif e.axis == JOY_AXIS_TRIGGER_RIGHT:
				Config.pad[player][act] = Config.PAD_RT
				waiting = false
		return true
	var nav := ""
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_UP, KEY_W:
				nav = "up"
			KEY_DOWN, KEY_S:
				nav = "down"
			KEY_LEFT, KEY_A:
				nav = "left"
			KEY_RIGHT, KEY_D:
				nav = "right"
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				nav = "ok"
			KEY_ESCAPE, KEY_BACKSPACE, KEY_F3:
				nav = "back"
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP:
				nav = "up"
			JOY_BUTTON_DPAD_DOWN:
				nav = "down"
			JOY_BUTTON_DPAD_LEFT:
				nav = "left"
			JOY_BUTTON_DPAD_RIGHT:
				nav = "right"
			JOY_BUTTON_A:
				nav = "ok"
			JOY_BUTTON_B, JOY_BUTTON_START:
				nav = "back"
	match nav:
		"up":
			idx = (idx + row_count() - 1) % row_count()
			moved = true
		"down":
			idx = (idx + 1) % row_count()
			moved = true
		"left":
			_change(-1)
		"right":
			_change(1)
		"ok":
			_confirm()
			moved = true
		"back":
			close()
			moved = true
	return true


func _dev_label(d: int) -> String:
	if d == -1:
		return Loc.t("AUTO")
	if d == -2:
		return Loc.t("NONE")
	return Loc.t("PAD %d") % (d + 1)


func draw(ci: CanvasItem, W: float, H: float, frame: int) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	var box := Rect2(W / 2.0 - 170, 14, 340, 244)
	ci.draw_rect(box.grow(2), OUTLINE)
	ci.draw_rect(box.grow(1), Color(0.45, 0.38, 0.6))
	ci.draw_rect(box, Color(0.08, 0.05, 0.14, 0.96))
	Loc.draw_centered(ci, W / 2.0, 20, Loc.t("KEY CONFIG"), 2, Color.WHITE, OUTLINE)
	var xl := box.position.x + 12
	var xk := box.position.x + 196
	var xp := box.end.x - 12
	Loc.draw_text(ci, Vector2(xk, 38), Loc.t("KEYBOARD"), 1, Color(0.7, 0.75, 0.9), OUTLINE)
	var ph := Loc.t("CONTROLLER")
	Loc.draw_text(ci, Vector2(xp - Loc.text_width(ph), 38), ph, 1, Color(0.7, 0.75, 0.9), OUTLINE)
	for i in row_count():
		var y := 50.0 + i * 13.0
		if i >= 2:
			y += 4.0
		if i >= row_count() - 2:
			y += 4.0
		var on := i == idx
		if on:
			ci.draw_rect(Rect2(box.position.x + 6, y - 2, box.size.x - 12, 12), Color(0.35, 0.25, 0.55, 0.8))
		var col := Color(1, 0.9, 0.35) if on else Color(0.85, 0.82, 0.95)
		var label := ""
		var kv := ""
		var pv := ""
		if i == 0:
			label = Loc.t("PLAYER")
			pv = ("< P%d >" if on else "P%d") % (player + 1)
		elif i == 1:
			label = Loc.t("CONTROLLER")
			var d := _dev_label(int(Config.pad_dev[player]))
			pv = ("< " + d + " >") if on else d
		elif i < 2 + Config.ACTIONS.size():
			var act: String = Config.ACTIONS[i - 2]
			label = Loc.t(ACTION_NAMES[act])
			var names: Array = []
			for c in Config.keys[player][act]:
				names.append(Config.key_name(int(c)))
			kv = " / ".join(names)
			pv = Config.pad_name(int(Config.pad[player][act])) if act in Config.ATTACKS else Loc.t("D-PAD / STICK")
			if on and waiting and frame % 30 < 20:
				kv = Loc.t("PRESS A KEY")
				pv = Loc.t("OR A BUTTON") if act in Config.ATTACKS else ""
		elif i == row_count() - 2:
			label = Loc.t("RESET TO DEFAULT")
		else:
			label = Loc.t("BACK")
		var z := Loc.zoom("keys%d" % i, on, frame)
		Loc.draw_zoomed(ci, Vector2(xl, y), label, 1, col, OUTLINE, z)
		z = Loc.fit(z, Loc.text_width(kv) + Loc.text_width(pv), xp - xk - 6.0)
		if kv != "":
			Loc.draw_zoomed(ci, Vector2(xk, y), kv, 1, col, OUTLINE, z)
		if pv != "":
			Loc.draw_zoomed(ci, Vector2(xp - Loc.text_width(pv), y), pv, 1, col, OUTLINE, z, 1.0)
	var hint := Loc.t("ESC: CANCEL") if waiting else Loc.t("W/S: SELECT   A/D: CHANGE   ENTER: SET   ESC: BACK")
	Loc.draw_centered(ci, W / 2.0, 246, hint, 1, Color(0.8, 0.8, 0.8), OUTLINE)
