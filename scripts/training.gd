extends RefCounted

## dummy chance rolls (random counter / wakeup); main hands it the match RNG (`sim_rng`)
var rng := RandomNumberGenerator.new()
## Training mode: dummy behaviour, HP recovery, damage info, input history, frame meter,
## hitbox display and the training settings menu.

const PF = preload("res://scripts/pixel_font.gd")
const Loc = preload("res://scripts/loc.gd")
const Fighter = preload("res://scripts/fighter.gd")
const OUTLINE := Color(0.1, 0.06, 0.13)

## DUMMY WAKEUP = SPECIFIC MOVE: the dummy gets up normally and does this move on its first free frame.
## [label, button or special, y (1 = crouching), special strength]
const REVERSAL := [
	["ST.LP", "lp", 0, ""], ["ST.MP", "mp", 0, ""], ["ST.HP", "hp", 0, ""],
	["ST.LK", "lk", 0, ""], ["ST.MK", "mk", 0, ""], ["ST.HK", "hk", 0, ""],
	["CR.LP", "lp", 1, ""], ["CR.MP", "mp", 1, ""], ["CR.HP", "hp", 1, ""],
	["CR.LK", "lk", 1, ""], ["CR.MK", "mk", 1, ""], ["CR.HK", "hk", 1, ""],
	["FIREBALL L", "fireball", 0, "l"], ["FIREBALL M", "fireball", 0, "m"], ["FIREBALL H", "fireball", 0, "h"],
	["UPPER L", "upper", 0, "l"], ["UPPER M", "upper", 0, "m"], ["UPPER H", "upper", 0, "h"],
	["SUPER", "super", 0, "m"],
	["SUPER LV1", "super2", 0, "s"],
	["RESET STRIKE", "sub", 0, ""],
]
const REVERSAL_LABELS := ["ST.LP", "ST.MP", "ST.HP", "ST.LK", "ST.MK", "ST.HK",
	"CR.LP", "CR.MP", "CR.HP", "CR.LK", "CR.MK", "CR.HK",
	"FIREBALL L", "FIREBALL M", "FIREBALL H", "UPPER L", "UPPER M", "UPPER H", "SUPER", "SUPER LV1", "RESET STRIKE"]

## The settings menu is split into pages (PAGES): "home" opens the others.
## Item = [label, setting key, choices]; an empty key is an action, a key ">name" opens that page.
const PAGES := {
	"home": ["TRAINING SETTINGS", [
		["DUMMY SETTINGS", ">dummy", []],
		["DISPLAY SETTINGS", ">display", []],
		["HP / GAUGE / POSITION", ">state", []],
		["RECORD / PLAYBACK", ">record", []],
		["COMMAND LIST", "", []],
		["KEY CONFIG (F3)", "", []],
		["RESET POSITION", "", []],
		["RESUME", "", []],
		["EXIT TO TITLE", "", []],
	]],
	"dummy": ["DUMMY SETTINGS", [
		["DUMMY ACTION", "dummy", ["STAND", "CROUCH", "JUMP"]],
		["DUMMY GUARD", "guard", ["OFF", "GUARD ALL", "JUST GUARD ALL", "GUARD FROM 2ND HIT"]],
		["DUMMY THROW TECH", "tech", ["OFF", "ON"]],
		["DUMMY WAKEUP", "wake", ["NORMAL", "QUICK RISE", "BACK RISE", "FORWARD RISE", "RANDOM", "SPECIFIC MOVE"]],
		["REVERSAL MOVE", "rev_move", REVERSAL_LABELS],
		["COUNTER HIT", "counter", ["OFF", "COUNTER", "SPECIAL COUNTER", "RANDOM"]],
		["BACK", "", []],
	]],
	"display": ["DISPLAY SETTINGS", [
		["DAMAGE INFO", "dmg_pos", ["TOP CENTER", "TOP LEFT", "TOP RIGHT", "OFF"]],
		["INPUT HISTORY", "history", ["OFF", "ON"]],
		["FRAME METER", "frames", ["OFF", "ON"]],
		["HITBOXES", "boxes", ["OFF", "ON"]],
		["BACK", "", []],
	]],
	"state": ["HP / GAUGE / POSITION", [
		["HP RECOVERY", "recover", ["OFF", "ON"]],
		["POWER GAUGE", "meter", ["AUTO REFILL", "ALWAYS MAX", "NORMAL"]],
		["START POSITION", "start_pos", ["CENTER", "DUMMY CORNER R", "DUMMY CORNER L", "PLAYER CORNER L", "PLAYER CORNER R"]],
		["BACK", "", []],
	]],
	"record": ["RECORD / PLAYBACK", [
		["RECORD DUMMY (F1)", "", []],
		["PLAY RECORDING (F2)", "", []],
		["PLAYBACK", "play_mode", ["ONCE", "LOOP"]],
		["BACK", "", []],
	]],
}
const MENU_ROW := 19.0      # row height
const MENU_SPLIT := 4       # "home": a small gap after the settings pages

const LEVEL_INFO := {
	"": ["-", Color(0.7, 0.7, 0.75)],
	"mid": ["HIGH", Color(1, 0.92, 0.45)],        # 上段: any guard
	"high": ["OVERHEAD", Color(1, 0.55, 0.3)],    # 中段: standing guard
	"low": ["LOW", Color(0.5, 0.85, 1.0)],        # 下段: crouching guard
	"throw": ["THROW", Color(1, 0.6, 0.95)],
}
const FM_CELLS := 70
const FM_PITCH := 4.0   # cell spacing; 4 keeps all 70 frames left of the top-right damage panel
const DMG_W := 132.0
const DMG_H := 66.0
const FM_COLORS := [
	Color(0.22, 0.2, 0.28),    # 0 neutral
	Color(0.2, 0.85, 0.6),     # 1 startup
	Color(0.95, 0.3, 0.35),    # 2 active
	Color(0.3, 0.55, 1.0),     # 3 recovery
	Color(0.98, 0.85, 0.25),   # 4 hit/block stun
	Color(0.6, 0.85, 1.0),     # 5 jump
	Color(0.6, 0.42, 0.75),    # 6 knockdown
]

var settings := {"dummy": 0, "guard": 0, "tech": 0, "wake": 0, "rev_move": 15, "counter": 0, "start_pos": 0, "play_mode": 0, "recover": 1, "meter": 0, "dmg_pos": 2, "history": 1, "frames": 1, "boxes": 0}
var menu_page := "home"
var menu_idx := 0
var menu_home := 0   # cursor to come back to on "home"
var dummy_data: Dictionary = {}   # the dummy's character (move names for the REVERSAL MOVE list)

# damage info
var dmg_last := 0.0
var dmg_combo := 0.0
var dmg_max := 0.0
var dmg_hits := 0
var last_lvl := ""   # attack level of the last move that connected (hit or blocked), see LEVEL_INFO
var scaling := 100

# DUMMY GUARD = GUARD FROM 2ND HIT: the first hit lands, then the dummy blocks everything that isn't a true combo.
# It goes back to "not guarding" after GUARD_RESET frames in neutral with no attack coming.
const GUARD_RESET := 60
var guard_armed := false
var guard_calm := 0

# recording: F1 = ready (player 1's controls drive the dummy) -> recording -> stop; F2 = play / stop
const REC_MAX := 600   # 10 seconds
var rec_state := 0     # 0 off, 1 ready, 2 recording
var rec: Array = []    # one input dict per simulated frame; x is relative to the dummy's facing
var rec_pending := {}  # buttons pressed during hitstop, added to the next recorded frame
var play_on := false
var play_i := 0
var wake_pick := ""
var wake_picked := false
var rev_done := true   # reversal already done for this knockdown

# HP recovery timers
var recover_t := [0, 0]
var meter_t := [0, 0]

# input history: newest first, {dir, p, k, n}
var history: Array = []

# frame meter
var fm_rows: Array = [[], []]
var fm_on := false
var fm_idle := 99
var fm_seg_t := 0
var fm_end := [0, 0]
var fm_acted := [false, false]
var fm_startup_cnt := 0
var fm_startup := 0
var fm_total := 0
var fm_adv := 0
var fm_has_adv := false


func reset_stats() -> void:
	dmg_last = 0.0
	dmg_combo = 0.0
	dmg_hits = 0
	last_lvl = ""
	scaling = 100
	history.clear()
	fm_rows = [[], []]
	fm_on = false
	fm_idle = 99
	guard_armed = false
	guard_calm = 0


# ------------------------------------------------------------------ hooks from main

func on_hit(victim_combo: int, dmg: float, scale: float) -> void:
	guard_armed = true
	guard_calm = 0
	if victim_combo <= 1:
		dmg_combo = 0.0
	dmg_last = dmg
	dmg_combo += dmg
	dmg_hits = victim_combo
	dmg_max = maxf(dmg_max, dmg_combo)
	scaling = int(roundf(scale * 100.0))


## COUNTER HIT setting: replaces the natural counter type of the dummy's first hit.
func forced_counter(natural: String) -> String:
	match int(settings["counter"]):
		1:
			return "nc"
		2:
			return "sc"
		3:
			return ["", "nc", "sc"][rng.randi() % 3]
	return natural


## DUMMY WAKEUP setting: chosen once per knockdown.
func _wake_choice(me) -> String:
	if me.state != "down":
		wake_picked = false
		return ""
	if not wake_picked:
		wake_picked = true
		match int(settings["wake"]):
			1:
				wake_pick = "quick"
			2:
				wake_pick = "back"
			3:
				wake_pick = "fwd"
			4:
				wake_pick = ["", "quick", "back", "fwd"][rng.randi() % 4]
			5:
				wake_pick = ""   # specific move: normal getup, then the reversal
			_:
				wake_pick = ""
	return wake_pick


## START POSITION setting -> [p1 x, p1 facing, p2 x, p2 facing]
func start_position(stage_w: float, wall: float) -> Array:
	var l := wall + 4.0
	var r := stage_w - wall - 4.0
	var gap := 60.0
	match int(settings["start_pos"]):
		1:
			return [r - gap, 1, r, -1]     # dummy cornered on the right
		2:
			return [l + gap, -1, l, 1]     # dummy cornered on the left
		3:
			return [l, 1, l + gap, -1]     # player cornered on the left
		4:
			return [r, -1, r - gap, 1]     # player cornered on the right
	return [stage_w * 0.5 - 55.0, 1, stage_w * 0.5 + 55.0, -1]


# ------------------------------------------------------------------ recording

## Returns a message to announce.
func toggle_record() -> String:
	play_on = false
	match rec_state:
		0:
			rec_state = 1
			return "RECORD READY"
		1:
			rec_state = 2
			rec.clear()
			rec_pending = {}
			return "RECORDING"
	rec_state = 0
	return "RECORDED"


func toggle_play() -> String:
	if rec_state != 0:
		return ""
	if rec.is_empty():
		return "NO RECORDING"
	play_on = not play_on
	play_i = 0
	return "PLAY START" if play_on else "PLAYBACK STOP"


## Player 1's input drives the dummy while recording (and while getting ready).
func rec_input(inp: Dictionary, me) -> Dictionary:
	var out := inp.duplicate()
	if rec_state == 2:
		var r := {"x": int(inp["x"]) * int(me.facing), "y": int(inp["y"])}
		for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
			r[b] = bool(inp.get(b, false)) or bool(rec_pending.get(b, false))
			out[b] = r[b]
		rec_pending = {}
		rec.append(r)
		if rec.size() >= REC_MAX:
			rec_state = 0
	return out


## Buttons pressed while the game is frozen by hitstop are kept for the next recorded frame.
func rec_hitstop(inp: Dictionary) -> void:
	if rec_state != 2:
		return
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		if inp.get(b, false):
			rec_pending[b] = true


func play_input(me) -> Dictionary:
	if play_i >= rec.size():
		if int(settings["play_mode"]) == 1 and not rec.is_empty():
			play_i = 0
		else:
			play_on = false
			return {"x": 0, "y": 0, "special": ""}
	var r: Dictionary = rec[play_i]
	play_i += 1
	var out := r.duplicate()
	out["x"] = int(r["x"]) * int(me.facing)
	out["special"] = ""
	return out


## Reversal: press the chosen move during the last getup frames (buffered) and on the first free frame.
func _reversal(me, inp: Dictionary) -> bool:
	if int(settings["wake"]) != 5:
		return false
	if me.state == "down":
		rev_done = false
		return false
	if rev_done:
		return false
	if me.state == "attack":
		rev_done = true
		return false
	var near_end: bool = me.state == "getup" and int(me.state_t) >= Fighter.GETUP_FRAMES - 3
	if not near_end and not me.is_actionable():
		return false
	if me.is_actionable():
		rev_done = true   # one try on the first free frame (e.g. no meter for the super)
	var r: Array = REVERSAL[int(settings["rev_move"])]
	inp["y"] = int(r[2])
	var what: String = r[1]
	if what == "sub":
		inp["hp"] = true
		inp["hk"] = true
	elif what in ["fireball", "upper", "super", "super2"]:
		inp["special"] = what
		inp["str"] = r[3]
		inp["lp"] = true
	else:
		inp[what] = true
	return true


func dummy_input(me, opp) -> Dictionary:
	var inp := {"x": 0, "y": 0, "p": false, "k": false, "special": "", "jg": false}
	var wk := _wake_choice(me)
	if wk != "":
		inp["rise"] = wk
	if _reversal(me, inp):
		return inp
	var fwd := 1 if opp.pos.x >= me.pos.x else -1
	match int(settings["dummy"]):
		1:
			inp["y"] = 1
		2:
			if me.is_actionable():
				inp["y"] = -1
	var threat: bool = (opp.state == "attack" and absf(opp.pos.x - me.pos.x) < 140.0) or opp.projectile_out
	var guard_mode := int(settings["guard"])
	if guard_mode != 3:
		guard_armed = false
	elif guard_armed:
		# disarm once things have been quiet for a while (the player is starting a new exchange)
		if threat or not me.is_actionable():
			guard_calm = 0
		else:
			guard_calm += 1
			if guard_calm >= GUARD_RESET:
				guard_armed = false
	inp["jg"] = guard_mode == 2
	var guarding := guard_mode == 1 or guard_mode == 2 or (guard_mode == 3 and guard_armed)
	if guarding and not me.airborne:
		if threat:
			inp["x"] = -fwd
			var lvl := "mid"
			if opp.state == "attack":
				lvl = opp.move.get("lvl", "mid")
			if lvl == "low":
				inp["y"] = 1
			elif lvl == "high":
				inp["y"] = 0
			elif int(settings["dummy"]) == 2:
				inp["y"] = 0
	return inp


## Called every frame (also during hitstop) to log player 1's inputs.
func record_input(inp: Dictionary, facing: int) -> void:
	var fx: int = int(inp["x"]) * facing
	var dir := 5 + fx
	if int(inp["y"]) > 0:
		dir = 2 + fx
	elif int(inp["y"]) < 0:
		dir = 8 + fx
	var btns: Array = []
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		if inp.get(b, false):
			btns.append(b)
	if history.is_empty() or int(history[0]["dir"]) != dir or not btns.is_empty():
		history.push_front({"dir": dir, "btns": btns, "n": 1})
		if history.size() > 18:
			history.pop_back()
	else:
		history[0]["n"] = mini(int(history[0]["n"]) + 1, 99)


## Called once per simulated frame (hitstop frames are skipped, like most frame meters).
func after_step(p1, p2) -> void:
	# HP recovery once the combo is over and the fighter is back to neutral
	var fs := [p1, p2]
	for i in 2:
		var f = fs[i]
		var max_hp: float = f.max_hp()
		if int(settings["recover"]) == 1 and f.hp < max_hp and f.is_actionable() and f.combo == 0:
			recover_t[i] += 1
			if recover_t[i] >= 60:
				f.hp = max_hp
				f.hp_trail = max_hp
				recover_t[i] = 0
		else:
			recover_t[i] = 0
		# power gauge: 0 = refills to MAX a second after the super is over, 1 = always MAX, 2 = normal
		match int(settings["meter"]):
			0:
				if (f.meter < 100.0 or f.meter2 < 100.0) and f.is_actionable() and not f.projectile_out:
					meter_t[i] += 1
					if meter_t[i] >= 60:
						f.meter = 100.0
						f.meter2 = 100.0
						meter_t[i] = 0
				else:
					meter_t[i] = 0
			1:
				f.meter = 100.0
				f.meter2 = 100.0
	_record_frames(p1.frame_code(), p2.frame_code())


## Gauge at the start of a training session / after a reset.
func start_meter() -> float:
	return 0.0 if int(settings["meter"]) == 2 else 100.0


func _record_frames(c1: int, c2: int) -> void:
	if c1 == 0 and c2 == 0:
		fm_idle += 1
		if fm_on:
			_push_cells(c1, c2)
			if fm_idle >= 6:
				fm_on = false
				fm_has_adv = fm_acted[0] and fm_acted[1]
				fm_adv = int(fm_end[1]) - int(fm_end[0])
		return
	if not fm_on:
		# a new exchange starts: clear the meter
		fm_on = true
		fm_rows = [[], []]
		fm_seg_t = 0
		fm_end = [0, 0]
		fm_acted = [false, false]
		fm_startup_cnt = 0
		fm_startup = 0
		fm_total = 0
		fm_has_adv = false
	fm_idle = 0
	_push_cells(c1, c2)
	fm_seg_t += 1
	if c1 != 0:
		fm_end[0] = fm_seg_t
		fm_acted[0] = true
		fm_total += 1
	if c2 != 0:
		fm_end[1] = fm_seg_t
		fm_acted[1] = true
	if c1 == 1:
		fm_startup_cnt += 1
	elif c1 == 2 and fm_startup == 0 and fm_startup_cnt > 0:
		fm_startup = fm_startup_cnt + 1


func _push_cells(c1: int, c2: int) -> void:
	fm_rows[0].append(c1)
	fm_rows[1].append(c2)
	for r in fm_rows:
		while r.size() > FM_CELLS:
			r.pop_front()


# ------------------------------------------------------------------ settings menu

func open_menu() -> void:
	menu_page = "home"
	menu_idx = menu_home


## One page back; false when already on "home" (the caller closes the menu).
func menu_back() -> bool:
	if menu_page == "home":
		menu_home = menu_idx
		return false
	open_menu()
	return true


## Returns "", "moved" (another page) or the action: "resume", "reset", "record", "play", "cmdlist", "keys", "exit".
func update_menu(inp: Dictionary, confirm: bool) -> String:
	var items: Array = PAGES[menu_page][1]
	if inp["up"]:
		menu_idx = (menu_idx + items.size() - 1) % items.size()
	if inp["down"]:
		menu_idx = (menu_idx + 1) % items.size()
	if menu_page == "home":
		menu_home = menu_idx
	var item: Array = items[menu_idx]
	var key: String = item[1]
	if key.begins_with(">"):
		if confirm:
			menu_page = key.substr(1)
			menu_idx = 0
			return "moved"
		return ""
	if key != "":
		var n: int = (item[2] as Array).size()
		if inp["left"]:
			settings[key] = (int(settings[key]) + n - 1) % n
		if inp["right"] or confirm:
			settings[key] = (int(settings[key]) + 1) % n
		return ""
	if confirm:
		match str(item[0]):
			"BACK":
				open_menu()
				return "moved"
			"RESET POSITION":
				return "reset"
			"RECORD DUMMY (F1)":
				return "record"
			"COMMAND LIST":
				return "cmdlist"
			"KEY CONFIG (F3)":
				return "keys"
			"PLAY RECORDING (F2)":
				return "play"
			"RESUME":
				return "resume"
			"EXIT TO TITLE":
				return "exit"
	return ""


func menu_moved(inp: Dictionary) -> bool:
	return inp["up"] or inp["down"] or inp["left"] or inp["right"]


## Menu text for a choice. Special moves / super in REVERSAL MOVE use the dummy's move names + strength.
func choice_label(key: String, i: int) -> String:
	var item: Array = []
	for pg in PAGES:
		for it in PAGES[pg][1]:
			if str(it[1]) == key:
				item = it
	var label: String = item[2][i]
	if key == "rev_move" and not dummy_data.is_empty():
		var r: Array = REVERSAL[i]
		var what: String = r[1]
		var name_key := {"fireball": "fb_name", "upper": "up_name", "super": "super_name", "super2": "super2_name"}
		if name_key.has(what):
			var nm := Loc.t(str(dummy_data[name_key[what]]))
			if what == "super" or what == "super2":
				return nm
			return nm + Loc.t({"l": " (L)", "m": " (M)", "h": " (H)"}[r[3]])
	return Loc.t(label)


func draw_menu(ci: CanvasItem, W: float, H: float, frame: int) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
	var box := Rect2(W / 2.0 - 165, 20, 330, 230)   # the same size on every page
	ci.draw_rect(box.grow(2), OUTLINE)
	ci.draw_rect(box.grow(1), Color(0.45, 0.38, 0.6))
	ci.draw_rect(box, Color(0.08, 0.05, 0.14, 0.95))
	Loc.draw_centered(ci, W / 2.0, box.position.y + 7, Loc.t(PAGES[menu_page][0]), 2, Color.WHITE, OUTLINE, [])
	var wake_specific := int(settings["wake"]) == 5
	var items: Array = PAGES[menu_page][1]
	for i in items.size():
		var item: Array = items[i]
		var y := box.position.y + 34.0 + i * MENU_ROW + (5.0 if menu_page == "home" and i >= MENU_SPLIT else 0.0)
		var on := i == menu_idx
		if on:
			ci.draw_rect(Rect2(box.position.x + 6, y - 5, box.size.x - 12, 17), Color(0.35, 0.25, 0.55, 0.8))
		var col := Color(1, 0.9, 0.35) if on else Color(0.85, 0.82, 0.95)
		if str(item[1]) == "rev_move" and not wake_specific:
			col = Color(0.5, 0.48, 0.58) if not on else Color(0.75, 0.68, 0.4)   # only used with SPECIFIC MOVE
		var key: String = item[1]
		var label := Loc.t(str(item[0]))
		var txt := ""
		if key.begins_with(">"):
			txt = ">"
		elif key != "":
			var val: String = choice_label(key, int(settings[key]))
			txt = ("< " + val + " >") if on else val
		var z := Loc.fit(Loc.zoom("tr/%s/%d" % [menu_page, i], on, frame), Loc.text_width(label) + Loc.text_width(txt), box.size.x - 36)
		Loc.draw_zoomed(ci, Vector2(box.position.x + 14, y), label, 1, col, OUTLINE, z)
		if txt != "":
			Loc.draw_zoomed(ci, Vector2(box.end.x - 14 - Loc.text_width(txt), y), txt, 1, col, OUTLINE, z, 1.0)
	Loc.draw_centered(ci, W / 2.0, box.end.y - 11, Loc.t("W/S: SELECT   J: OK   ESC: CLOSE" if menu_page == "home" else "W/S: SELECT   A/D: CHANGE   J: OK   ESC: BACK"), 1, Color(0.8, 0.8, 0.8), OUTLINE)


# ------------------------------------------------------------------ HUD overlays

func draw_hud(ci: CanvasItem, W: float, frame: int) -> void:
	var top := 36.0
	var below := top   # first free y under the frame meter
	if int(settings["frames"]) == 1:
		below = top + _draw_frame_meter(ci, top) + 4.0
	var hist_top := below
	var pos := int(settings["dmg_pos"])
	if pos != 3:
		var pw := DMG_W
		var x := W / 2.0 - pw / 2.0
		var y := below
		if pos == 1:
			x = 12.0
		elif pos == 2:
			x = W - 12.0 - pw
			y = top   # top right sits beside the (left-aligned) frame meter
		_draw_damage(ci, Vector2(x, y), pw)
		if pos == 1:
			hist_top = y + 72.0
	if int(settings["history"]) == 1:
		_draw_history(ci, Vector2(12, hist_top))
	var hint := Loc.t("ESC: SETTINGS   R: RESET   F1: REC   F2: PLAY   F3: KEYS")
	Loc.draw_text(ci, Vector2(W - 12 - Loc.text_width(hint), 262), hint, 1, Color(0.85, 0.85, 0.85), OUTLINE)
	_draw_rec_status(ci, W, frame)


## Bottom of the damage panel when it is drawn top right (main moves P2's callouts below it).
func right_panel_bottom() -> float:
	return 36.0 + DMG_H + 4.0 if int(settings["dmg_pos"]) == 2 else 0.0


func _draw_rec_status(ci: CanvasItem, W: float, frame: int) -> void:
	var txt := ""
	var col := Color.WHITE
	if rec_state == 1:
		txt = Loc.t("RECORD READY - YOU CONTROL THE DUMMY - F1: START")
		col = Color(1, 0.85, 0.4) if frame % 40 < 28 else Color(1, 1, 1)
	elif rec_state == 2:
		txt = Loc.t("REC  %.1f / %.1f   F1: STOP") % [rec.size() / 60.0, REC_MAX / 60.0]
		col = Color(1, 0.3, 0.3) if frame % 30 < 20 else Color(1, 0.6, 0.6)
	elif play_on:
		txt = Loc.t("PLAY  %.1f / %.1f%s   F2: STOP") % [play_i / 60.0, rec.size() / 60.0, "  " + Loc.t("LOOP") if int(settings["play_mode"]) == 1 else ""]
		col = Color(0.4, 1, 0.55)
	if txt == "":
		return
	Loc.draw_centered(ci, W / 2.0, 232, txt, 1, col, OUTLINE)


func _panel(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r.grow(1), Color(0, 0, 0, 0.25))
	ci.draw_rect(r, Color(0.08, 0.04, 0.14, 0.28))


func _draw_damage(ci: CanvasItem, p: Vector2, w: float) -> void:
	_panel(ci, Rect2(p, Vector2(w, DMG_H)))
	var rows := [
		["DAMAGE", "%.1f" % dmg_last],
		["COMBO DAMAGE", "%.1f" % dmg_combo],
		["MAX COMBO", "%.1f" % dmg_max],
		["HITS", str(dmg_hits)],
		["SCALING", str(scaling) + "%"],
		["ATTACK LEVEL", Loc.t(LEVEL_INFO[last_lvl][0])],
	]
	for i in rows.size():
		var y := p.y + 4.0 + i * 10.0
		Loc.draw_text(ci, Vector2(p.x + 5, y), Loc.t(rows[i][0]), 1, Color(0.8, 0.85, 1.0), OUTLINE)
		var v: String = rows[i][1]
		Loc.draw_text(ci, Vector2(p.x + w - 5 - Loc.text_width(v), y), v, 1,
			LEVEL_INFO[last_lvl][1] if i == 5 else Color(1, 0.92, 0.45), OUTLINE)


func _draw_history(ci: CanvasItem, p: Vector2) -> void:
	var n := mini(history.size(), int((236.0 - p.y) / 10.0))
	if n <= 0:
		return
	_panel(ci, Rect2(p, Vector2(70, n * 10.0 + 3.0)))
	for i in n:
		var e: Dictionary = history[i]
		var y := p.y + 3.0 + i * 10.0
		var a := 1.0 if i == 0 else 0.85
		var cnt := str(e["n"])
		Loc.draw_text(ci, Vector2(p.x + 16 - Loc.text_width(cnt), y), cnt, 1, Color(0.75, 0.75, 0.8, a), OUTLINE)
		_draw_arrow(ci, Vector2(p.x + 26, y + 3.5), int(e["dir"]))
		var bx := p.x + 34.0
		var btns: Array = e["btns"]
		for b in btns.slice(0, 2):
			var label := str(b).to_upper()
			var col := Color(1, 0.55, 0.45) if str(b).ends_with("p") else Color(0.5, 0.75, 1.0)
			Loc.draw_text(ci, Vector2(bx, y), label, 1, col, OUTLINE)
			bx += 17.0


func _draw_arrow(ci: CanvasItem, c: Vector2, dir: int) -> void:
	var dirs := {1: Vector2(-1, 1), 2: Vector2(0, 1), 3: Vector2(1, 1), 4: Vector2(-1, 0),
		6: Vector2(1, 0), 7: Vector2(-1, -1), 8: Vector2(0, -1), 9: Vector2(1, -1)}
	if not dirs.has(dir):
		ci.draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), Color(0.6, 0.6, 0.65))
		return
	var d: Vector2 = (dirs[dir] as Vector2).normalized()
	var col := Color(1, 1, 1)
	var tip := c + d * 3.2
	ci.draw_line(c - d * 3.2, tip, OUTLINE, 2.0)
	ci.draw_line(c - d * 3.0, tip, col, 1.0)
	var side := Vector2(-d.y, d.x)
	ci.draw_line(tip, tip - d * 2.2 + side * 2.0, col, 1.0)
	ci.draw_line(tip, tip - d * 2.2 - side * 2.0, col, 1.0)


## Draws the meter at the left edge and returns the panel height.
func _draw_frame_meter(ci: CanvasItem, y: float) -> float:
	var pitch := FM_PITCH
	var x0 := 30.0
	var mw := FM_CELLS * pitch
	var adv := "--"
	if fm_has_adv:
		adv = ("+" if fm_adv > 0 else "") + str(fm_adv)
	var st := str(fm_startup) + "F" if fm_startup > 0 else "--"
	var info := Loc.t("STARTUP %s  TOTAL %dF  ADV %s") % [st, fm_total, adv]
	var legend := [["START", 1], ["ACTIVE", 2], ["RECOV", 3], ["STUN", 4]]
	var lw := 0.0
	for e in legend:
		lw += Loc.text_width(Loc.t(e[0])) + 8.0
	# the legend shares the info line when both fit, otherwise it gets its own line
	var wrap := Loc.text_width(info) + 10.0 + lw > mw
	var h := 37.0 if wrap else 28.0
	_panel(ci, Rect2(x0 - 18, y - 2, mw + 22, h))
	for r in 2:
		var row: Array = fm_rows[r]
		var ry := y + r * 8.0
		Loc.draw_text(ci, Vector2(x0 - 16, ry), "P1" if r == 0 else "P2", 1, Color(1, 0.6, 0.6) if r == 0 else Color(0.6, 0.75, 1), OUTLINE)
		for i in FM_CELLS:
			var cx := x0 + i * pitch
			var col := Color(0.12, 0.1, 0.16, 0.45)
			if i < row.size():
				col = FM_COLORS[int(row[i])]
			ci.draw_rect(Rect2(cx, ry, pitch - 1.0, 7.0), col)
	Loc.draw_text(ci, Vector2(x0, y + 17), info, 1, Color(0.95, 0.95, 0.95), OUTLINE)
	var ly := y + 26.0 if wrap else y + 17.0
	var lx := x0 + mw - 4.0
	for i in range(legend.size() - 1, -1, -1):
		var label: String = Loc.t(legend[i][0])
		lx -= Loc.text_width(label) + 8.0
		ci.draw_rect(Rect2(lx, ly + 1, 4, 5), FM_COLORS[int(legend[i][1])])
		Loc.draw_text(ci, Vector2(lx + 6, ly), label, 1, Color(0.8, 0.8, 0.85), OUTLINE)
	return h


## Hitbox overlay, drawn inside main's zoomed world transform.
func draw_boxes(ci: CanvasItem, fighters: Array, projectiles: Array, cx: float, ground_y: float, px: float) -> void:
	for f in fighters:
		_box(ci, f.hurtbox(), cx, ground_y, Color(0.3, 1.0, 0.4), px)
		_box(ci, f.limb_box(), cx, ground_y, Color(0.3, 0.7, 1.0), px)
		_box(ci, f.hitbox(), cx, ground_y, Color(1.0, 0.25, 0.25), px)
		# push box
		_box(ci, Rect2(f.pos.x - 12.0, f.pos.y - 40.0, 24.0, 40.0), cx, ground_y, Color(1, 1, 1, 0.5), px)
	for pr in projectiles:
		var r: float = pr["r"]
		_box(ci, Rect2(float(pr["x"]) - r, float(pr["y"]) - r, r * 2.0, r * 2.0), cx, ground_y, Color(1.0, 0.25, 0.25), px)


func _box(ci: CanvasItem, r: Rect2, cx: float, ground_y: float, col: Color, px: float) -> void:
	if r.size.x <= 0.0:
		return
	var rr := Rect2(r.position.x - cx, ground_y + r.position.y, r.size.x, r.size.y)
	var fill := col
	fill.a = 0.18
	ci.draw_rect(rr, fill)
	ci.draw_rect(rr, col, false, px * 2.0)
