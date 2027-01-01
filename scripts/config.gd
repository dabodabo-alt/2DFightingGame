extends RefCounted
## Global settings (OPTIONS screen + key config), saved to user://settings.cfg together with the language.

const Loc = preload("res://scripts/loc.gd")
const SAVE_PATH := "user://settings.cfg"

const CPU_SKILL := [0.15, 0.4, 0.65, 0.85, 1.0]   # CPU LEVEL 1..5 -> ai.skill (3 = the old fixed strength)
const ROUND_CHOICES := [1, 2, 3]                   # rounds needed to win the match
const TIME_CHOICES := [30, 60, 99, -1]             # -1 = no time limit
const ACTIONS := ["u", "d", "l", "r", "lp", "mp", "hp", "lk", "mk", "hk"]
const ATTACKS := ["lp", "mp", "hp", "lk", "mk", "hk"]
const PAD_LT := 100   # triggers are axes; stored as these pseudo button numbers
const PAD_RT := 101

## Player 1: WASD + U I O / J K L. Player 2: arrows + numpad 4 5 6 / 1 2 3 (or 8 9 0 / , . /).
const DEFAULT_KEYS := [
	{"u": [KEY_W], "d": [KEY_S], "l": [KEY_A], "r": [KEY_D],
		"lp": [KEY_U], "mp": [KEY_I], "hp": [KEY_O], "lk": [KEY_J], "mk": [KEY_K], "hk": [KEY_L]},
	{"u": [KEY_UP], "d": [KEY_DOWN], "l": [KEY_LEFT], "r": [KEY_RIGHT],
		"lp": [KEY_KP_4, KEY_8], "mp": [KEY_KP_5, KEY_9], "hp": [KEY_KP_6, KEY_0],
		"lk": [KEY_KP_1, KEY_COMMA], "mk": [KEY_KP_2, KEY_PERIOD], "hk": [KEY_KP_3, KEY_SLASH]},
]
## Arcade layout: X Y RB = light / medium / heavy punch, A B RT = light / medium / heavy kick.
const DEFAULT_PAD := {"lp": JOY_BUTTON_X, "mp": JOY_BUTTON_Y, "hp": JOY_BUTTON_RIGHT_SHOULDER,
	"lk": JOY_BUTTON_A, "mk": JOY_BUTTON_B, "hk": PAD_RT}

static var cpu_level := 3
static var rounds_idx := 1     # 2 rounds to win
static var time_idx := 2       # 99
static var bgm_vol := 10       # 0..10
static var se_vol := 10
static var pixel_art := true   # GRAPHICS: true = pixel art sprites, false = the drawn parts (looks only)
static var fullscreen := true  # FULLSCREEN: start without the title bar and the taskbar (Alt+Enter / F11 switch it too)
static var keys: Array = []    # per player: action -> Array of physical keycodes
static var pad: Array = []     # per player: attack action -> pad button (or PAD_LT / PAD_RT)
static var pad_dev: Array = [-1, -1]   # -1 = auto (connection order), -2 = none, 0.. = joypad index


static func _static_init() -> void:
	reset_keys(0)
	reset_keys(1)


static func reset_keys(pi: int) -> void:
	while keys.size() < 2:
		keys.append({})
		pad.append({})
	keys[pi] = (DEFAULT_KEYS[pi] as Dictionary).duplicate(true)
	pad[pi] = DEFAULT_PAD.duplicate()
	pad_dev[pi] = -1


static func cpu_skill() -> float:
	return CPU_SKILL[clampi(cpu_level, 1, 5) - 1]


static func rounds_to_win() -> int:
	return ROUND_CHOICES[rounds_idx]


static func round_time() -> int:
	return TIME_CHOICES[time_idx]


## Joypad device used by player pi, or -1 for none.
static func pad_device(pi: int) -> int:
	var pads := Input.get_connected_joypads()
	var d: int = pad_dev[pi]
	if d == -2:
		return -1
	if d == -1:
		return pads[pi] if pi < pads.size() else -1
	return d if d in pads else -1


static func pad_pressed(dev: int, b: int) -> bool:
	if b == PAD_LT:
		return Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.5
	if b == PAD_RT:
		return Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	return Input.is_joy_button_pressed(dev, b)


static func key_name(code: int) -> String:
	var s := OS.get_keycode_string(code).to_upper()
	return s if s != "" else "?"


static func pad_name(b: int) -> String:
	var names := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START", JOY_BUTTON_LEFT_STICK: "LS",
		JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		PAD_LT: "LT", PAD_RT: "RT"}
	return names.get(b, "B" + str(b))


## Earlier names of the game, newest first. user:// follows the project name, so a new name means an empty folder.
const OLD_NAMES := ["SIGRUN BOUT", "DOT FIST"]

## The folder of the newest earlier name that has settings or replays ("" = none).
static func _old_data_dir(base := OS.get_user_data_dir().get_base_dir()) -> String:
	for n in OLD_NAMES:
		var d: String = base.path_join(n)
		if FileAccess.file_exists(d.path_join("settings.cfg")) or DirAccess.dir_exists_absolute(d.path_join("replays")):
			return d
	return ""


## On the first launch under the new name, copy the old settings and replays (the old folder is left alone).
static func import_old_data(old_dir := _old_data_dir(), new_dir := "user://") -> void:
	if old_dir == "":
		return
	var new_replays := new_dir.path_join("replays")
	if FileAccess.file_exists(new_dir.path_join("settings.cfg")) or DirAccess.dir_exists_absolute(new_replays):
		return
	if FileAccess.file_exists(old_dir.path_join("settings.cfg")):
		DirAccess.copy_absolute(old_dir.path_join("settings.cfg"), new_dir.path_join("settings.cfg"))
	var old_replays := old_dir.path_join("replays")
	if DirAccess.dir_exists_absolute(old_replays):
		DirAccess.make_dir_recursive_absolute(new_replays)
		for f in DirAccess.get_files_at(old_replays):
			DirAccess.copy_absolute(old_replays.path_join(f), new_replays.path_join(f))


static func load_all() -> void:
	import_old_data()
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	Loc.set_lang(int(cf.get_value("general", "language", 0)))
	cpu_level = clampi(int(cf.get_value("general", "cpu_level", 3)), 1, 5)
	rounds_idx = clampi(int(cf.get_value("general", "rounds_idx", 1)), 0, ROUND_CHOICES.size() - 1)
	time_idx = clampi(int(cf.get_value("general", "time_idx", 2)), 0, TIME_CHOICES.size() - 1)
	bgm_vol = clampi(int(cf.get_value("general", "bgm_vol", 10)), 0, 10)
	se_vol = clampi(int(cf.get_value("general", "se_vol", 10)), 0, 10)
	pixel_art = bool(cf.get_value("general", "pixel_art", true))
	fullscreen = bool(cf.get_value("general", "fullscreen", true))
	for pi in 2:
		var key := "p%d" % (pi + 1)
		var k = cf.get_value("keys", key) if cf.has_section_key("keys", key) else null
		if k is Dictionary:
			for a in ACTIONS:
				if k.has(a) and k[a] is Array and not (k[a] as Array).is_empty():
					keys[pi][a] = k[a]
		var p = cf.get_value("pad", key) if cf.has_section_key("pad", key) else null
		if p is Dictionary:
			for a in ATTACKS:
				if p.has(a):
					pad[pi][a] = int(p[a])
		pad_dev[pi] = int(cf.get_value("pad", "dev%d" % (pi + 1), -1))


## Saves only the FULLSCREEN setting: it can be switched in the middle of an online match or a replay, when
## the other settings may be the host's or the replay's for the moment.
static func save_fullscreen() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("general", "fullscreen", fullscreen)
	cf.save(SAVE_PATH)


static func save_all() -> void:
	var cf := ConfigFile.new()
	cf.set_value("general", "language", Loc.lang)
	cf.set_value("general", "cpu_level", cpu_level)
	cf.set_value("general", "rounds_idx", rounds_idx)
	cf.set_value("general", "time_idx", time_idx)
	cf.set_value("general", "bgm_vol", bgm_vol)
	cf.set_value("general", "se_vol", se_vol)
	cf.set_value("general", "pixel_art", pixel_art)
	cf.set_value("general", "fullscreen", fullscreen)
	for pi in 2:
		cf.set_value("keys", "p%d" % (pi + 1), keys[pi])
		cf.set_value("pad", "p%d" % (pi + 1), pad[pi])
		cf.set_value("pad", "dev%d" % (pi + 1), pad_dev[pi])
	cf.save(SAVE_PATH)
