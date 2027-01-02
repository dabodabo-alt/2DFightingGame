extends Node2D
## SIGRUN FIGHT - game manager: menus, rounds, input, collisions, camera, effects and HUD.

const Fighter = preload("res://scripts/fighter.gd")
const Pamuo = preload("res://scripts/pamuo.gd")
const PF = preload("res://scripts/pixel_font.gd")
const Loc = preload("res://scripts/loc.gd")
const Sprites = preload("res://scripts/sprites.gd")
const Config = preload("res://scripts/config.gd")
const KeyConfig = preload("res://scripts/keyconfig.gd")
const Sfx = preload("res://scripts/sfx.gd")
const AI = preload("res://scripts/ai.gd")
const Stage = preload("res://scripts/stage.gd")
const StageFjord = preload("res://scripts/stage_fjord.gd")
const StageNeon = preload("res://scripts/stage_neon.gd")
const Training = preload("res://scripts/training.gd")
const CmdList = preload("res://scripts/cmdlist.gd")
const Replay = preload("res://scripts/replay.gd")
const Snapshot = preload("res://scripts/snapshot.gd")
const Netplay = preload("res://scripts/netplay.gd")

const W := 480          # logical screen size (game units)
const H := 270
const RS := 2.0         # render scale: 1 logical unit = 2 screen pixels (960x540 viewport)
const Z_MAX := 1.7      # zoom when fighters are close (fighters ~42% of screen height)
const Z_MIN := 1.2      # zoom when fighters are far apart (~30% of screen height)
const ZOOM_MARGIN := 140.0   # extra world units kept visible around the two fighters
const GROUND_Y := 240   # legacy logical ground line used by draw helpers
const GROUND_SCREEN := 242.0   # where the ground sits on screen (logical units)
const STAGE_W := 520.0
const WALL := 16.0
## How far each fighter's centre is kept from the screen edge (half a body plus a little room).
const EDGE := 22.0
## Max distance between the fighters: at the widest zoom (Z_MIN) both stand right at the screen edges.
## A fighter who keeps backing off stops at the edge; the opponent is never dragged along.
const MAX_SEP := W / Z_MIN - EDGE * 2.0
const CORNER_TOP := 68.0  # height at which a jumper may hang right above a cornered opponent (_hold_corner_side)
const MIN_SEP := 24.0
const DOWN_PUSH_RATE := 0.45   # pushing a downed fighter moves at 45% of the pusher's walk speed
const LINK_LENIENCY := 1       # extra hitstun frames on grounded normals (makes links 1 frame easier on hit)
const CROSS_DRIFT := 0.0      # jumper's forward speed kept after a cross-up connects
const CROSS_PUSH := 0.5       # push multiplier for a cross-up (hit and block)
const HIT_PUSH_SCALE := 0.6    # hit pushback distance multiplier (block pushback stays 1.0)
## Counter hits (on hit only). "nc" = normal counter: the victim was in the startup or active frames of an attack.
## "sc" = special counter: the victim was in recovery (attack recovery, landing lag after an attack, a caught roll).
## Advantage grows normal hit < normal counter (+2F) < special counter (+4F).
const COUNTER_HS := {"nc": 2, "sc": 4}
const COUNTER_STOP := {"nc": 2, "sc": 4}       # extra hitstop (feel only; both sides freeze)
const COUNTER_DMG := 1.2
const COUNTER_METER := {"nc": 0.0, "sc": 5.0}  # extra power gauge for the attacker
const COUNTER_TEXT := {"nc": "COUNTER", "sc": "SPECIAL COUNTER", "catch": "ROLL CATCH", "jg": "JUST GUARD", "sr": "RESET STRIKE", "ps": "PHANTOM STEP"}
const OUTLINE := Color(0.1, 0.06, 0.13)

## Key bindings live in config.gd (editable in the key config, F3).

var gold_rows: Array = [Color(1, 1, 0.9), Color(1, 0.95, 0.6), Color(1, 0.85, 0.3), Color(1, 0.7, 0.2),
	Color(1, 0.55, 0.2), Color(0.92, 0.3, 0.2), Color(0.7, 0.15, 0.25)]

var chars: Array = []
var previews: Array = []
var sfx: Node
var stage           # the current stage (one of stage_objs)
## Stages. Looks only: nothing here changes a match. The first is built at start-up, the others on a thread.
const STAGE_NAMES := ["SUNSET TEMPLE", "FROZEN FJORD", "NEON ROOFTOP"]
var stage_objs: Array = [null, null, null]
var stage_thread: Thread = null
var stage_i := 0
var stage_cur := 0  # stage select cursor; STAGE_NAMES.size() = RANDOM
var mode := "title"   # title, options, select, intro, fight, ko, roundend, matchend
var opt_idx := 0
var kc = KeyConfig.new()
var kc_hold := 0   # frames to keep the game frozen after the key config closes (so its Esc / Enter don't leak)
var vs_cpu := true
var demo := false
var training := false
var tr = Training.new()
var cmdlist = CmdList.new()   # COMMAND LIST screen, opened from the training settings menu
# title menu (2026-12-24): "home" branches into sub menus; leaving a screen returns to the page it was opened from
const MENUS := {
	"start": ["GAME START"],   # the first screen: no modes yet, Enter / × goes on to "home"
	"home": ["BATTLE", "TRAINING", "OPTIONS"],
	"battle": ["OFFLINE", "ONLINE", "BACK"],
	"offline": ["VS CPU", "VS 2P", "CPU VS CPU", "BACK"],
	"training": ["TRAINING", "COMBO DOJO", "REPLAY", "BACK"],
}
const MENU_PARENT := {"home": "start", "battle": "home", "offline": "battle", "training": "home"}
const MENU_HEAD := {"battle": "BATTLE", "offline": "OFFLINE", "training": "TRAINING"}
const MENU_SOON := ["COMBO DOJO"]   # planned, cannot be opened yet
var menu_page := "start"
var menu_idx := 0
var menu_pos := {}         # page -> the row the cursor was on when it was left
# after a match (VS CPU / VS 2P): 0 REMATCH, 1 CHARACTER SELECT, 2 TITLE
const END_ITEMS := ["REMATCH", "CHARACTER SELECT", "TITLE"]
const END_MENU_T := 90   # frames after "matchend" before the menu takes input
var end_idx := 0
# replays (scripts/replay.gd): every VS CPU / VS 2P / CPU VS CPU match is recorded and saved when it ends
const RP_END_T := 180      # playback returns to the list this many frames after "matchend"
var rp_recording := false  # the current match is being recorded
var rp_head := {}          # settings of the match being recorded / played
var rp_frames := PackedByteArray()
var rp_on := false         # playing a replay (the match runs from rp_head and rp_frames)
var rp_f := 0              # next game frame to play
var rp_paused := false
var rp_fast := false
var rp_list: Array = []    # the replay list screen (newest first)
var rp_idx := 0
var rp_cfg: Array = []     # ROUNDS / TIME LIMIT to put back when the playback ends
# Online room match (scripts/netplay.gd): modes "lan" (menu) / "lan_host" (my room code) / "lan_code" (typing a
# code) / "lan_join" (connecting) / "lan_select", then a rollback match with net_on. The host is player 1 and
# its ROUNDS / TIME LIMIT are used.
const LAN_ITEMS := ["CREATE ROOM", "ENTER ROOM CODE", "BACK"]
const END_NET_ITEMS := ["REMATCH", "CHARACTER SELECT", "LEAVE"]
var net = Netplay.new()
var net_on := false        # a LAN match is running (main loop: _update_net_match)
var net_idx := 0           # cursor on the LAN screens
var net_msg := ""          # status line on the LAN screens (already translated text or a Loc key)
var net_code_text := ""    # the room code being typed
var net_join_t := 0        # frames spent looking for the room
var net_sel := {"c": 0, "col": 0, "ready": false}   # my character select
var net_stage_step := false   # host: choosing the stage (between the character and READY)
var net_peer_sel := {}                               # the peer's (as last received)
var net_id := 0            # match number: both sides play match net_id
var net_start_msg := {}    # host: the start message, sent again until the joiner's inputs arrive
var net_cfg: Array = []    # my ROUNDS / TIME LIMIT while the host's are used
var net_end := -1          # my choice after the match (END_NET_ITEMS), -1 = none yet
var net_peer_end := -1
var net_quit_t := 0        # ESC pressed once: press again within this many frames to leave
var net_bot := false       # tests: this side plays by itself (--net-bot)
var net_bot_rng := RandomNumberGenerator.new()
var net_bot_bits := 0
var net_bot_done := 0
var sel: Array = [0, 1]
var sel_done: Array = [false, false]
## Character select steps per player (2026-12-20): 0 character, 1 colour, 2 button check (OK / BUTTON SETTINGS).
## sel_done becomes true after the last step (the training dummy has no button step).
var sel_step: Array = [0, 0]
var sel_col: Array = [0, 1]   # colour index into chars[c]["pals"]
var sel_btn: Array = [0, 0]   # button step cursor: 0 OK, 1 BUTTON SETTINGS
const COLORS := 9
var sel_row := 0   # VS CPU select: 0 characters, 1 CPU LEVEL, 2 KEY CONFIG (optional, reached with S)
var select_wait := 0
var sel_frame := -1
var p1 = null
var p2 = null
var fighters: Array = []
var ai: Array = [null, null]
var projectiles: Array = []
var proj_id := 0
var effects: Array = []
var petals: Array = []
var cam := Vector2.ZERO
var cam_y := 0.0    # vertical camera offset in world units (negative = looking up)
## Match RNG: every chance roll that changes the match (CPU, CPU / dummy throw breaks, dummy settings) uses this,
## seeded at the start of each match, so the same seed and inputs replay the same match. Cosmetic randomness
## (screen shake, effects, petals, sounds) keeps using the global randf() / randi() and never touches it.
var sim_rng := RandomNumberGenerator.new()
var match_f := 0   # game frames simulated in this match (sounds use it to avoid playing twice after a rollback)
var match_seed := 0
var next_seed := -1   # >= 0: the next match uses this seed (replays / tests); -1 = a fresh random seed
var tech_at := -1   # frame at which a CPU / dummy breaks the current throw (-1 = never)
var Z := Z_MAX      # current world zoom (changes with the distance between fighters)
var VIS_W := W / Z_MAX   # current visible world width
var shake := 0.0
var hitstop := 0
var slowmo := 0   # RESET STRIKE slow motion: real frames left; the game steps once every SLOW_STEP of them
const TS_FRAMES := 60   # TIME STOP: the opponent is frozen this many game frames (after the activation flash)
const TS_FLASH := 30
const TS_DMG := 0.8     # damage multiplier on a frozen opponent
var tstop := 0
var tstop_victim = null
const SUB_SLOW := 24    # the windup (2 game frames) is shown over 24 real frames; the blow itself is at normal speed
const SLOW_STEP := 12
const SLOW_ANIM := 0.12 # pose blending speed during the slow motion (1 = normal)
var gray := 0.0         # 0..1: how grey the world layer is (RESET STRIKE slow motion, TIME STOP); the HUD keeps its colours
var world_shake := Vector2.ZERO
var fg: Node2D          # TIME STOP only: fighters, projectiles and effects drawn above `gray_rect` so they keep their colours
var world: Node2D       # draws the stage, fighters and effects (below main's own HUD drawing)
var gray_rect: ColorRect
const GRAY_SHADER := """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount = 1.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(c, vec3(g), amount), 1.0);
}
"""
var super_hitter = null   # set while a super resolves: _gain() gives its user nothing
var freeze := 0
var mode_t := 0
var round_num := 1
var round_winner = null
var timer := 99
var timer_frames := 0
var frame := 0
var paused := false
var music_on := true
var announce_text := ""
var announce_t := 0
var announce_total := 1
var announce_scale := 4
var announce_y := 96.0
var combo_disp: Array = [{"n": 0, "t": 0}, {"n": 0, "t": 0}]
var counter_disp: Array = [{"k": "", "t": 0}, {"k": "", "t": 0}]
var inputs: Array = [{}, {}]
var prev_raw: Array = [{}, {}]
## Fight input as 10 bits per player and frame (held directions and buttons, see IN_BITS). This is what a
## replay records and what netplay will send; the fighter's input (x, y, button presses, srhold) is rebuilt
## from this frame's and last frame's bits by unpack_input(), so the same bits always give the same fight.
const IN_BITS := ["l", "r", "u", "d", "lp", "mp", "hp", "lk", "mk", "hk"]
var in_bits: Array = [0, 0]
var prev_bits: Array = [0, 0]
# menu auto-repeat: holding up/down for 0.5 seconds keeps moving the cursor (every REPEAT_RATE frames)
const REPEAT_DELAY := 30
const REPEAT_RATE := 6
var hold_t: Array = [{"u": 0, "d": 0}, {"u": 0, "d": 0}]
var prev_keys := {}
var gk := {}
var shot_dir := ""
var shot_end := 0


func _ready() -> void:
	randomize()
	Config.load_all()
	# the exported game opens in full screen from its first picture (project.godot, window/size/mode.template)
	if _player_launch():
		_set_fullscreen(Config.fullscreen)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	scale = Vector2(RS, RS)
	_init_chars()
	sfx = Sfx.new()
	add_child(sfx)
	sfx.set_volumes(Config.bgm_vol, Config.se_vol)
	stage = Stage.new()
	stage_objs[0] = stage
	stage_thread = Thread.new()
	stage_thread.start(func(): return [StageFjord.new(), StageNeon.new()])
	# world layer (z -1: drawn before main's own _draw, which is the HUD), then the greyscale filter over it
	world = Node2D.new()
	world.z_index = -1
	world.draw.connect(_draw_world)
	add_child(world)
	gray_rect = ColorRect.new()
	gray_rect.z_index = -1
	gray_rect.size = Vector2(W, H)
	gray_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GRAY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	gray_rect.material = mat
	gray_rect.visible = false
	add_child(gray_rect)
	fg = Node2D.new()
	fg.z_index = -1
	fg.draw.connect(_draw_fg)
	add_child(fg)
	for i in 36:
		petals.append(_new_petal(true))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		# debug launches (--demo, --training, --shots ...) keep their replays apart from the player's
		Replay.DIR = "user://debug_replays"
	for a in args:
		if a.begins_with("--shots="):
			shot_dir = a.substr(8)
			shot_end = 1800
	for a in args:
		if a.begins_with("--stage="):
			stage_cur = clampi(int(a.substr(8)), 0, STAGE_NAMES.size())   # debug: 0-2, 3 = RANDOM
			set_stage(stage_cur)
	if "--training" in args:
		# debug: jump straight into training (with "--bot" player 1 is CPU-controlled)
		training = true
		vs_cpu = true
		_start_match(0, 1)
		if "--bot" in args:
			ai[0] = _new_ai()
		if "--boxes" in args:
			tr.settings["boxes"] = 1
		if "--menu" in args:
			paused = true
		for a in args:
			# debug: --cmdlist=PAGE (0-1) opens the command list; --lang=N shows it in language N (not saved)
			if a.begins_with("--cmdlist="):
				paused = true
				cmdlist.open = true
				cmdlist.page = int(a.substr(10))
			if a.begins_with("--lang="):
				Loc.lang = int(a.substr(7))
	elif "--demo" in args:
		demo = true
		vs_cpu = true
		_start_match(0, 1)
	elif "--select" in args:
		mode = "select"
	# tests: --net-host makes a room without touching the router (its code is for --net-ip=IP, default 127.0.0.1;
	# --net-inet: open the router port like the real menu), --net-join=CODE enters one; --net-bot plays by itself (and quits after one match),
	# --net-lag=N holds outgoing packets N frames, --net-drop=0.2 drops that share of them, --net-quick: 1 round, 30 s
	net_bot = "--net-bot" in args
	for a in args:
		if a.begins_with("--net-lag="):
			net.lag_frames = int(a.substr(10))
		if a.begins_with("--net-drop="):
			net.drop_rate = float(a.substr(11))
	if "--net-quick" in args:
		Config.rounds_idx = 0
		Config.time_idx = 0
	if "--net-host" in args:
		mode = "lan_host"
		net.host()
		if "--net-inet" in args:
			net.open_port()
		else:
			var ip := "127.0.0.1"
			for a in args:
				if a.begins_with("--net-ip="):
					ip = a.substr(9)
			net.room_code = Netplay.make_code(ip)
			net.upnp_state = "ok"
	for a in args:
		if a.begins_with("--net-join="):
			mode = "lan_join"
			print("NET joining %s: %s" % [a.substr(11), net.join_code(a.substr(11))])
	net_bot_rng.seed = 1 if "--net-host" in args else 2
	_poll()


func _init_chars() -> void:
	chars = [
		{"name": "REN", "poses": "ren", "ball": "wind", "rise": "wind",   # poses / anims / ball: how his 236P looks, rise: his 623P (drawing only)
			"anims": {"fireball": [[4, "wind1"], [9, "wind2"], [12, "wind3"], [21, "wind4"], [30, "wind5"], [99, "wind6"]],
				# 623P: one full turn with the fist up, 2 frames per eighth (RISE_TURN)
				"upper_l": [[1, "crouch"], [3, "up2"], [5, "rise1"], [7, "rise2"], [9, "rise3"], [11, "rise4"], [13, "rise5"], [15, "rise6"], [17, "rise7"], [99, "up2"]],
				"upper_m": [[2, "crouch"], [4, "up2"], [6, "rise1"], [8, "rise2"], [10, "rise3"], [12, "rise4"], [14, "rise5"], [16, "rise6"], [18, "rise7"], [99, "up2"]],
				"upper_h": [[3, "crouch"], [5, "up2"], [7, "rise1"], [9, "rise2"], [11, "rise3"], [13, "rise4"], [15, "rise5"], [17, "rise6"], [19, "rise7"], [99, "up2"]]},
			"walk": 2.3, "power": 0.95, "fb_speed": 3.8, "sleeves": true, "hair": "short",
			"style": "SPEED", "fb_name": "WIND WAVE", "up_name": "SKY FIST", "super_name": "STORM BLAST", "super2_name": "HEAVEN FIST",
			"pals": [
				_pal("3d6fe0", "2a4aa0", "f2bd94", "c98e6a", "2b1a14", "e83a3a", "1a1a24", "6fe0ff", "ffffff"),
				_pal("e4e4ec", "9a9ab0", "f2bd94", "c98e6a", "6a3a1a", "3a8ae8", "1a1a24", "b0ff6f", "ffffff"),
				_pal("d83a3a", "98262a", "f2bd94", "c98e6a", "2b1a14", "f2f2f2", "1a1a24", "ff8a5a", "ffffff"),
				_pal("3a3a46", "22222a", "f2bd94", "c98e6a", "1a1a1a", "e8c83a", "a8261a", "c86aff", "ffffff"),
				_pal("3aa860", "267a42", "f2bd94", "c98e6a", "3a2414", "f2d23a", "1a1a24", "8aff6a", "ffffff"),
				_pal("8a4ad8", "5a2a98", "f2bd94", "c98e6a", "f2f2f2", "3ae8d8", "1a1a24", "d86aff", "ffffff"),
				_pal("e8c83a", "a88a1a", "f2bd94", "c98e6a", "2b1a14", "3a3ae8", "2a1a10", "fff06a", "ffffff"),
				_pal("f28ac8", "b05a8a", "f2bd94", "c98e6a", "6a3a1a", "ffffff", "1a1a24", "ff9ae0", "ffffff"),
				_pal("1a2a5a", "101838", "f2bd94", "c98e6a", "c8a03a", "e8c83a", "e8c83a", "ffd86a", "ffffff")]},
		{"name": "TORA", "walk": 1.95, "power": 1.12, "fb_speed": 2.9, "sleeves": false, "hair": "spiky",
			"style": "POWER", "fb_name": "TIGER FLARE", "up_name": "TIGER RISE", "super_name": "TIGER CANNON", "super2_name": "TIGER FANG",
			"pals": [
				_pal("437049", "2a4a33", "f8ba8a", "c98762", "343238", "36343a", "eba424", "ffb02a", "fff0a0"),
				_pal("e8682a", "a8461a", "f8ba8a", "c98762", "3a2414", "ececf2", "3a2a20", "ff5ad2", "ffe0f8"),
				_pal("3a6ae8", "264aa8", "f8ba8a", "c98762", "e8e8e8", "26304e", "eba424", "6ad8ff", "e0f8ff"),
				_pal("2e2e36", "1c1c22", "f8ba8a", "c98762", "e8e8e8", "b8302e", "d8d8e0", "ff4a4a", "ffe0e0"),
				_pal("c8302a", "88201a", "f8ba8a", "c98762", "2a2a2a", "2e2c34", "f2d23a", "ff8a2a", "fff0a0"),
				_pal("7a3ac8", "52268a", "f8ba8a", "c98762", "f25ab0", "2c2838", "eba424", "c86aff", "f8e0ff"),
				_pal("ececf2", "a0a0b4", "f8ba8a", "c98762", "3a2414", "b83028", "2a1a10", "ffb02a", "fff0a0"),
				_pal("2aa8a0", "1a7a74", "f8ba8a", "c98762", "f2d23a", "24345c", "f0f0f4", "6affe0", "e0fff8"),
				_pal("e8b82a", "a8801a", "f8ba8a", "c98762", "2a1a10", "6e2a1c", "3a2414", "fff06a", "ffffff")]},
		# whale shark beastman: own move table and poses (pamuo.gd, poses_pamuo.gd), pixel art only.
		# palette: gi = shorts, skin = back, hair = inside of the mouth, band = belly and spots, belt = wraps, sash and gills
		{"name": "PAMUO", "walk": 2.5, "power": 1.0, "hp": 92.0, "fb_speed": 3.0, "sleeves": false, "hair": "short", "sprite_only": true,
			"poses": "pamuo", "moves": Pamuo.MOVES, "specials": Pamuo.SPECIALS, "cmds": "pamuo",
			"style": "RUSH", "fb_name": "TIDE RUSH", "up_name": "SKY BREACH", "super_name": "STAR TIDE", "super2_name": "DEEP GULP",
			"slide_name": "REEF GLIDE", "flip_name": "TAIL WHEEL",
			"pals": [
				_pal("252c56", "161a38", "2a86e0", "1a52ac", "f093b4", "f8f5ea", "35c4d6", "7fe0ff", "ffffff"),
				_pal("e4e4ec", "9a9ab0", "3c4150", "262936", "f093b4", "f2f2f2", "d8323a", "ff7a7a", "ffffff"),
				_pal("5a2436", "3a1626", "b85a68", "84384c", "f093b4", "f8ece0", "f2c83a", "ff9ab0", "ffffff"),
				_pal("23402f", "152a20", "4f9a86", "2f6a62", "f093b4", "f0f4e0", "f2b23a", "8affd0", "ffffff"),
				_pal("3a2a58", "241a3c", "8a72c8", "5c4898", "f093b4", "f4eefc", "3ae0d0", "c89aff", "ffffff"),
				_pal("6a3a1e", "462412", "d0a060", "9a7040", "f093b4", "fff6e0", "2a8aa8", "ffe08a", "ffffff"),
				_pal("20242e", "12141c", "c8d0dc", "8c98ac", "f093b4", "5a6c8c", "3a6ae8", "d8f0ff", "ffffff"),
				_pal("f0f0f4", "a8a8bc", "e88ab0", "b45a84", "f093b4", "fff4f8", "5a4ad8", "ffa8e0", "ffffff"),
				_pal("7a1e22", "4e1216", "2c4878", "1a2c54", "f093b4", "ffe08a", "f2d23a", "ffd86a", "ffffff")]},
	]
	previews = []
	for i in chars.size():
		var f = Fighter.new()
		f.setup(i, chars[i], chars[i]["pals"][0])
		f.reset_round(0.0, -1 if i == 1 else 1)
		previews.append(f)


func _pal(gi: String, gid: String, skin: String, skind: String, hair: String, band: String,
		belt: String, fx: String, fx2: String) -> Dictionary:
	return {"gi": Color(gi), "gi_dark": Color(gid), "skin": Color(skin), "skin_dark": Color(skind),
		"hair": Color(hair), "band": Color(band), "belt": Color(belt), "fx": Color(fx), "fx2": Color(fx2)}


func _neutral() -> Dictionary:
	return {"x": 0, "y": 0, "p": false, "k": false, "special": "",
		"lp": false, "mp": false, "hp": false, "lk": false, "mk": false, "hk": false}


# ------------------------------------------------------------------ input

func _raw(pi: int) -> Dictionary:
	# in VS CPU player 1 can also use player 2's keys
	var sets: Array = [Config.keys[pi]]
	if pi == 0 and vs_cpu:
		sets.append(Config.keys[1])
	var r := {"l": false, "r": false, "u": false, "d": false, "start": false,
		"lp": false, "mp": false, "hp": false, "lk": false, "mk": false, "hk": false}
	for s in sets:
		for key in Config.ACTIONS:
			if r[key]:
				continue
			for code in s[key]:
				if Input.is_physical_key_pressed(int(code)):
					r[key] = true
					break
	# menus: any keyboard attack key confirms; on a controller only × (bottom face button) confirms
	# and ○ (right face button) goes back / cancels (PS5 layout), whatever the fight button mapping
	var kb_any: bool = r["lp"] or r["mp"] or r["hp"] or r["lk"] or r["mk"] or r["hk"]
	var pad_ok := false
	var pad_back := false
	var dev := Config.pad_device(pi)
	if dev >= 0:
		pad_ok = Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
		pad_back = Input.is_joy_button_pressed(dev, JOY_BUTTON_B)
		var ax := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		r["l"] = r["l"] or ax < -0.5 or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)
		r["r"] = r["r"] or ax > 0.5 or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)
		r["u"] = r["u"] or ay < -0.5 or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)
		r["d"] = r["d"] or ay > 0.5 or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)
		for b in Config.ATTACKS:
			r[b] = r[b] or Config.pad_pressed(dev, int(Config.pad[pi][b]))
		r["start"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_START)
	r["k"] = r["lk"] or r["mk"] or r["hk"]
	r["p"] = kb_any or pad_ok     # menu confirm
	r["b"] = pad_back             # menu back / cancel (keyboard uses Esc / Backspace)
	return r


## Held directions / buttons (a _raw() dictionary) -> 10-bit fight input.
static func pack_input(raw: Dictionary) -> int:
	var bits := 0
	for n in IN_BITS.size():
		if raw.get(IN_BITS[n], false):
			bits |= 1 << n
	return bits


## 10-bit fight input of this frame and the last one -> the fighter's input: x / y from the held directions,
## lp..hk true on the frame a button goes down, srhold while HP and HK are both held.
static func unpack_input(bits: int, prev: int) -> Dictionary:
	var r := {
		"x": int(_held(bits, "r")) - int(_held(bits, "l")),
		"y": int(_held(bits, "d")) - int(_held(bits, "u")),
		"special": "",
		"srhold": _held(bits, "hp") and _held(bits, "hk"),   # RESET STRIKE fires while both are held
	}
	for btn in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		r[btn] = _held(bits, btn) and not _held(prev, btn)
	return r


static func _held(bits: int, name: String) -> bool:
	return (bits >> IN_BITS.find(name)) & 1 == 1


func _poll() -> void:
	for i in 2:
		var raw := _raw(i)
		prev_bits[i] = in_bits[i]
		in_bits[i] = pack_input(raw)
		var pr: Dictionary = prev_raw[i]
		var rep := {}
		for dk in ["u", "d"]:
			hold_t[i][dk] = int(hold_t[i][dk]) + 1 if raw[dk] else 0
			var t: int = hold_t[i][dk]
			rep[dk] = t >= REPEAT_DELAY and (t - REPEAT_DELAY) % REPEAT_RATE == 0
		# fight fields (x, y, lp..hk, srhold, special) come from the 10 bits; the rest are for menus
		inputs[i] = unpack_input(in_bits[i], prev_bits[i])
		inputs[i].merge({
			"p": raw["p"] and not pr.get("p", false),
			"k": raw["k"] and not pr.get("k", false),
			"b": raw["b"] and not pr.get("b", false),
			"start": raw["start"] and not pr.get("start", false),
			"up": (raw["u"] and not pr.get("u", false)) or rep["u"],
			"down": (raw["d"] and not pr.get("d", false)) or rep["d"],
			"up_rep": rep["u"],
			"down_rep": rep["d"],
			"left": raw["l"] and not pr.get("l", false),
			"right": raw["r"] and not pr.get("r", false),
		})
		prev_raw[i] = raw
	var e := {}
	var alt := Input.is_physical_key_pressed(KEY_ALT)   # Alt+Enter switches the full screen (_input), it confirms nothing
	for k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_BACKSPACE, KEY_M, KEY_R, KEY_F1, KEY_F2]:
		var now := Input.is_physical_key_pressed(k)
		e[k] = now and not prev_keys.get(k, false) and not (alt and k in [KEY_ENTER, KEY_KP_ENTER])
		prev_keys[k] = now
	var start: bool = inputs[0]["start"] or inputs[1]["start"]
	gk = {
		"enter": e[KEY_ENTER] or e[KEY_KP_ENTER] or e[KEY_SPACE] or start,
		"confirm": e[KEY_ENTER] or e[KEY_KP_ENTER] or e[KEY_SPACE],
		"reset": e[KEY_R],
		"esc": e[KEY_ESCAPE],
		"pause": e[KEY_ESCAPE] or start,
		"back": e[KEY_BACKSPACE],
		"padback": inputs[0].get("b", false) or inputs[1].get("b", false),   # controller ○
		"music": e[KEY_M],
		"rec": e[KEY_F1],
		"play": e[KEY_F2],
	}


# ------------------------------------------------------------------ main loop

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_F11 \
			or (e.alt_pressed and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER])):
		# many laptops use F11 for something else (airplane mode ...), so Alt+Enter does the same
		_set_fullscreen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)
		if _player_launch():
			Config.save_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if kc.active:
		kc.on_event(e)
		if kc.moved:
			kc.moved = false
			sfx.play("select")
		get_viewport().set_input_as_handled()
		return
	if mode == "lan_code" and e is InputEventKey and e.pressed:
		var typed := String.chr(e.unicode) if e.unicode > 0 else ""
		if e.ctrl_pressed and e.physical_keycode == KEY_V:
			typed = DisplayServer.clipboard_get().strip_edges()
		if e.physical_keycode == KEY_BACKSPACE:
			net_code_text = net_code_text.substr(0, maxi(0, net_code_text.length() - 1))
		else:
			for c in typed.to_upper():
				if c in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-.:" and net_code_text.length() < 21:
					net_code_text += c
	if mode == "lan_host" and e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_C and net.room_code != "":
			DisplayServer.clipboard_set(net.room_code)
			net_msg = "THE CODE WAS COPIED"
			sfx.play("confirm")
		elif e.physical_keycode == KEY_R and net.upnp_state == "fail":
			net.open_port()
			net_msg = ""
	var open: bool = (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3) \
		or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK)
	if open:
		open_key_config()
		get_viewport().set_input_as_handled()


## Started by a player: not a test script, not a debug launch with options, not inside the editor's game view.
func _player_launch() -> bool:
	return get_tree().get_script() == null and OS.get_cmdline_user_args().is_empty() and not Engine.is_embedded_in_editor()


func _set_fullscreen(on: bool) -> void:
	Config.fullscreen = on
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func _exit_tree() -> void:
	_stage_wait()
	net.close()   # gives the router port back (internet room)


func open_key_config() -> void:
	kc.open()
	sfx.play("confirm")


## Asks for a new picture. Not while the window is minimized: nothing is shown then, and the graphics driver keeps
## everything that is drawn until the window comes back (it grew by about 1 GB per second). The game itself goes on.
func _redraw_all() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
		return
	queue_redraw()
	_redraw_world()


func _physics_process(_delta: float) -> void:
	frame += 1
	_poll()
	if kc.active or kc_hold > 0:
		# the whole game waits while the key config is open (and for a moment after it closes)
		if kc.active:
			kc.update(inputs)
			kc_hold = 2
		else:
			kc_hold -= 1
		_redraw_all()
		return
	if frame == 3 and music_on:
		sfx.play_music()
	sfx.want_tune(_stage_tune())
	if gk["music"] and mode != "lan_code":   # M is a letter of the room code there
		music_on = not music_on
		if music_on:
			sfx.play_music()
		else:
			sfx.stop_music()
	match mode:
		"title":
			_update_title()
		"options":
			_update_options()
		"select":
			_update_select()
		"stage":
			_update_stage_select()
		"replays":
			_update_replays()
		"lan", "lan_host", "lan_join", "lan_code", "lan_select":
			_update_lan()
		_:
			if net_on:
				_update_net_match()
			elif rp_on:
				_update_replay_play()
			else:
				_update_game()
	_update_petals()
	_redraw_all()
	_debug_shots()


func _debug_shots() -> void:
	if shot_dir == "":
		return
	if frame % 60 == 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot_dir.path_join("shot_%05d.png" % frame))
	if frame >= shot_end:
		get_tree().quit()


func _update_title() -> void:
	stage.update()
	_set_zoom(Z_MAX)
	cam.x = (sin(frame * 0.004) * 0.5 + 0.5) * (STAGE_W - VIS_W)
	cam_y = 0.0
	var up: bool = inputs[0]["up"] or inputs[1]["up"]
	var dn: bool = inputs[0]["down"] or inputs[1]["down"]
	var items: Array = MENUS[menu_page]
	var n := items.size()
	if up and n > 1:
		menu_idx = (menu_idx + n - 1) % n
		sfx.play("select")
	if dn and n > 1:
		menu_idx = (menu_idx + 1) % n
		sfx.play("select")
	if (gk["esc"] or gk["back"] or gk["padback"]) and menu_page != "start":
		sfx.play("select")
		_to_menu(MENU_PARENT[menu_page])
		return
	if gk["enter"] or inputs[0]["p"] or inputs[1]["p"]:
		_menu_confirm(items[menu_idx])


## Shows a page of the title menu with the cursor where it was left (or on its first row).
func _to_menu(page: String, first := false) -> void:
	set_stage(0)
	if mode == "title":
		menu_pos[menu_page] = menu_idx
	mode = "title"
	training = false
	demo = false
	menu_page = page
	menu_idx = 0 if first else int(menu_pos.get(page, 0))


func _menu_confirm(item: String) -> void:
	if item in MENU_SOON:
		sfx.play("select")
		return
	if item == "BACK":
		sfx.play("select")
		_to_menu(MENU_PARENT[menu_page])
		return
	sfx.play("confirm")
	if item == "GAME START":
		_to_menu("home")
		return
	if menu_page == "home" and item in ["BATTLE", "TRAINING"]:
		_to_menu(item.to_lower(), true)
		return
	if item == "OFFLINE":
		_to_menu("offline", true)
		return
	menu_pos[menu_page] = menu_idx
	match item:
		"OPTIONS":
			mode = "options"
			opt_idx = 0
		"REPLAY":
			_open_replays()
		"ONLINE":
			mode = "lan"
			net_idx = 0
			net_msg = ""
		_:
			vs_cpu = item != "VS 2P"
			training = item == "TRAINING"
			demo = item == "CPU VS CPU"
			if demo:
				set_stage(randi() % STAGE_NAMES.size())
				_start_match(randi() % chars.size(), randi() % chars.size())
			else:
				mode = "select"
				mode_t = 0
				sel = [0, 1]
				sel_done = [false, false]
				sel_step = [0, 0]
				sel_col = [0, 1]
				sel_row = 0
				select_wait = 0


## OPTIONS rows (left / right changes the value). Saved to user://settings.cfg when leaving.
const OPT_ROWS := ["LANGUAGE", "CPU LEVEL", "ROUNDS", "TIME LIMIT", "BGM VOLUME", "SE VOLUME", "GRAPHICS", "FULLSCREEN", "KEY CONFIG", "BACK"]


func _update_options() -> void:
	stage.update()
	cam_y = 0.0
	var n := OPT_ROWS.size()
	if inputs[0]["up"] or inputs[1]["up"]:
		opt_idx = (opt_idx + n - 1) % n
		sfx.play("select")
	if inputs[0]["down"] or inputs[1]["down"]:
		opt_idx = (opt_idx + 1) % n
		sfx.play("select")
	var lr := int(inputs[0]["right"] or inputs[1]["right"]) - int(inputs[0]["left"] or inputs[1]["left"])
	var ok: bool = gk["enter"] or inputs[0]["p"] or inputs[1]["p"]
	var row: String = OPT_ROWS[opt_idx]
	if gk["esc"] or gk["back"] or gk["padback"] or (row == "BACK" and ok):
		Config.save_all()
		sfx.play("confirm")
		_to_menu("home")
		return
	if row == "KEY CONFIG":
		if ok:
			open_key_config()
		return
	var step := lr if lr != 0 else (1 if ok else 0)
	if step == 0:
		return
	match row:
		"LANGUAGE":
			Loc.set_lang((Loc.lang + step + Loc.LANG_NAMES.size()) % Loc.LANG_NAMES.size())
		"CPU LEVEL":
			Config.cpu_level = (Config.cpu_level - 1 + step + 5) % 5 + 1
		"ROUNDS":
			Config.rounds_idx = (Config.rounds_idx + step + Config.ROUND_CHOICES.size()) % Config.ROUND_CHOICES.size()
		"TIME LIMIT":
			Config.time_idx = (Config.time_idx + step + Config.TIME_CHOICES.size()) % Config.TIME_CHOICES.size()
		"BGM VOLUME":
			Config.bgm_vol = clampi(Config.bgm_vol + step, 0, 10)
		"SE VOLUME":
			Config.se_vol = clampi(Config.se_vol + step, 0, 10)
		"GRAPHICS":
			Config.pixel_art = not Config.pixel_art
		"FULLSCREEN":
			_set_fullscreen(not Config.fullscreen)
	sfx.set_volumes(Config.bgm_vol, Config.se_vol)
	sfx.play("select")


func _opt_value(row: String) -> String:
	match row:
		"LANGUAGE":
			return Loc.LANG_NAMES[Loc.lang]
		"CPU LEVEL":
			return str(Config.cpu_level)
		"ROUNDS":
			return Loc.t("%d TO WIN") % Config.rounds_to_win()
		"TIME LIMIT":
			var t := Config.round_time()
			return Loc.t("NONE") if t < 0 else str(t)
		"BGM VOLUME":
			return str(Config.bgm_vol)
		"SE VOLUME":
			return str(Config.se_vol)
		"GRAPHICS":
			return Loc.t("PIXEL ART") if Config.pixel_art else Loc.t("CLASSIC")
		"FULLSCREEN":
			return Loc.t("ON") if Config.fullscreen else Loc.t("OFF")
	return ""


func _update_select() -> void:
	mode_t += 1
	stage.update()
	for f in previews:
		f.anim_t += 1
	for f in sel_big:
		if f != null:
			f.anim_t += 1
	var back_key: bool = gk["esc"] or gk["back"]
	if back_key or gk["padback"]:
		# undo the last step (Esc / Backspace / controller ○); with nothing to undo, back to the title
		var undone := false
		if training:
			undone = (sel_done[0] and _sel_undo(1)) or _sel_undo(0)
		elif vs_cpu:
			if sel_done[0]:
				sel_done = [false, false]   # the CPU's pick goes with it
				undone = true
			else:
				undone = _sel_undo(0)
		else:
			for i in 2:
				if inputs[i]["b"]:
					undone = _sel_undo(i) or undone
			if back_key:
				undone = _sel_undo(0) or _sel_undo(1)
		if not undone:
			_to_menu("training" if training else "offline")
			return
		select_wait = 0
		sfx.play("select")
		return
	if _select_settings():
		return
	for i in 2:
		if i == 1 and vs_cpu and not training:
			continue
		if sel_done[i]:
			continue
		if i == 1 and training and not sel_done[0]:
			continue
		# in training, player 1 also picks the dummy
		var inp: Dictionary = inputs[0] if training else inputs[i]
		if i == 1 and training and sel_frame == frame:
			continue
		var ok: bool = inp["p"] or ((i == 0 or training) and gk["enter"])
		match int(sel_step[i]):
			0:   # character
				if inp["left"] or inp["right"]:
					sel[i] = posmod(int(sel[i]) + (1 if inp["right"] else -1), chars.size())
					sfx.play("select")
				if ok:
					sel_step[i] = 1
					sel_col[i] = _sel_free_col(i, 0, 1)
					sel_frame = frame
					sfx.play("confirm")
			1:   # colour
				if inp["left"] or inp["right"]:
					var d := 1 if inp["right"] else -1
					sel_col[i] = _sel_free_col(i, (int(sel_col[i]) + d + COLORS) % COLORS, d)
					sfx.play("select")
				if ok and not _sel_col_taken(i, int(sel_col[i])):
					sel_frame = frame
					sfx.play("confirm")
					if i == 1 and training:
						sel_done[i] = true   # the dummy has no buttons to check
					else:
						sel_step[i] = 2
						sel_btn[i] = 0
			2:   # button check
				if inp["up"] or inp["down"]:
					sel_btn[i] = 1 - int(sel_btn[i])
					sfx.play("select")
				if ok:
					sel_frame = frame
					if int(sel_btn[i]) == 0:
						sel_done[i] = true
						sfx.play("confirm")
					else:
						sel_btn[i] = 0   # back on OK after the key config closes
						open_key_config()
						kc.player = i
	if vs_cpu and not training and sel_done[0] and not sel_done[1]:
		sel[1] = randi() % chars.size()
		sel_col[1] = randi() % COLORS
		if int(sel[1]) == int(sel[0]) and int(sel_col[1]) == int(sel_col[0]):
			sel_col[1] = (int(sel_col[1]) + 1) % COLORS
		sel_done[1] = true
	if sel_done[0] and sel_done[1]:
		select_wait += 1
		if select_wait > 30:
			mode = "stage"
			mode_t = 0
			_set_zoom(Z_MAX)
			_stage_preview(stage_cur)


## The tune to play: the stage's own. While RANDOM shows the stages in turn, the tune stays as it is.
func _stage_tune() -> int:
	if (mode == "stage" and stage_cur == STAGE_NAMES.size()) or (mode == "lan_select" and _net_stage() == STAGE_NAMES.size()):
		return sfx.tune
	return stage_i


func _stage_wait() -> void:
	if stage_thread != null:
		var made: Array = stage_thread.wait_to_finish()
		stage_objs[1] = made[0]
		stage_objs[2] = made[1]
		stage_thread = null


func set_stage(i: int) -> void:
	i = clampi(i, 0, STAGE_NAMES.size() - 1)
	if i > 0:
		_stage_wait()
	stage_i = i
	stage = stage_objs[i]


## Shows the stage under the cursor; on RANDOM the stages take turns.
func _stage_preview(cur: int) -> void:
	set_stage(cur if cur < STAGE_NAMES.size() else mode_t / 40 % STAGE_NAMES.size())


## Stage select: after the characters, for every offline match. The stage itself is the preview.
func _update_stage_select() -> void:
	mode_t += 1
	stage.update()
	cam_y = 0.0
	cam.x = (STAGE_W - VIS_W) * (0.5 + 0.5 * sin(mode_t * 0.008))
	var n := STAGE_NAMES.size() + 1
	if gk["esc"] or gk["back"] or gk["padback"]:
		# back to the last step of the character select
		sfx.play("select")
		mode = "select"
		set_stage(0)
		select_wait = 0
		if vs_cpu and not training:
			sel_done = [false, false]
		elif training:
			_sel_undo(1)
		else:
			_sel_undo(0)
			_sel_undo(1)
		return
	var d := int(inputs[0]["right"] or inputs[1]["right"]) - int(inputs[0]["left"] or inputs[1]["left"])
	if d != 0:
		stage_cur = (stage_cur + d + n) % n
		sfx.play("select")
	_stage_preview(stage_cur)
	if gk["enter"] or inputs[0]["p"] or inputs[1]["p"]:
		sfx.play("confirm")
		set_stage(stage_cur if stage_cur < STAGE_NAMES.size() else randi() % STAGE_NAMES.size())
		_start_match(sel[0], sel[1], sel_col[0], sel_col[1])


## Steps one player's selection back. Returns false when there was nothing to undo.
func _sel_undo(i: int) -> bool:
	if sel_done[i]:
		sel_done[i] = false
		return true
	if int(sel_step[i]) > 0:
		sel_step[i] = int(sel_step[i]) - 1
		return true
	return false


## True when the other player already settled the same character in this colour.
func _sel_col_taken(i: int, col: int) -> bool:
	var o := 1 - i
	return int(sel[o]) == int(sel[i]) and (sel_done[o] or int(sel_step[o]) >= 2) and int(sel_col[o]) == col


## First colour from `start` (moving by dir) that the other player has not taken.
func _sel_free_col(i: int, start: int, dir: int) -> int:
	var c := start
	for k in COLORS:
		if not _sel_col_taken(i, c):
			return c
		c = (c + dir + COLORS) % COLORS
	return start


## VS CPU only: optional CPU LEVEL / KEY CONFIG rows below the character choice (S / W to move).
## Returns true while the cursor is on one of them (the character choice then ignores the input).
func _select_settings() -> bool:
	if not vs_cpu or training or sel_done[0] or int(sel_step[0]) > 0:
		return false
	var inp: Dictionary = inputs[0]
	if inp["down"] and sel_row < 2:
		sel_row += 1
		sfx.play("select")
		return true
	if inp["up"] and sel_row > 0:
		sel_row -= 1
		sfx.play("select")
		return true
	match sel_row:
		1:
			if inp["left"] or inp["right"]:
				Config.cpu_level = clampi(Config.cpu_level + (1 if inp["right"] else -1), 1, 5)
				Config.save_all()
				sfx.play("select")
			if inp["p"] or gk["enter"]:
				sel_row = 0
				sfx.play("select")
			return true
		2:
			if inp["p"] or gk["enter"]:
				sfx.play("confirm")
				open_key_config()
			return true
	return false


## Menu shown after a VS CPU / VS 2P match. Either player moves the cursor and confirms.
## Returns true when the match was left (rematch, character select or title).
func _update_end_menu() -> bool:
	var n := END_ITEMS.size()
	if inputs[0]["up"] or inputs[1]["up"]:
		end_idx = (end_idx + n - 1) % n
		sfx.play("select")
	if inputs[0]["down"] or inputs[1]["down"]:
		end_idx = (end_idx + 1) % n
		sfx.play("select")
	if gk["esc"] or gk["padback"]:
		sfx.play("confirm")
		_to_title()
		return true
	if not (gk["enter"] or inputs[0]["p"] or inputs[1]["p"]):
		return false
	sfx.play("confirm")
	match end_idx:
		0:
			# same characters (the CPU keeps the one it drew); settings are read again
			_start_match(int(sel[0]), int(sel[1]), int(sel_col[0]), int(sel_col[1]))
		1:
			# back to character select with the last picks under the cursors
			_to_title()
			mode = "select"
			vs_cpu = ai[1] != null
			mode_t = 0
			sel_done = [false, false]
			sel_step = [0, 0]
			sel_row = 0
			select_wait = 0
		_:
			_to_title()
	return true


# ------------------------------------------------------------------ save / load state (rollback)

## main's variables that belong to the match itself (everything a game frame reads and changes, plus the
## on-screen effects of the match so a rollback looks right). Fighters and CPUs are copied whole (Snapshot).
## A new match variable in main must be added here, or rolling back will not restore it (test_rollback finds it).
const SIM_VARS := ["match_f", "mode", "mode_t", "round_num", "round_winner", "timer", "timer_frames", "projectiles", "proj_id",
	"tech_at", "hitstop", "freeze", "slowmo", "tstop", "tstop_victim", "super_hitter",
	"cam", "cam_y", "Z", "VIS_W",   # the camera is part of the match: a fireball dies once it leaves the screen
	"effects", "shake", "gray", "combo_disp", "counter_disp",
	"announce_text", "announce_t", "announce_total", "announce_scale", "announce_y"]
const FIGHTER_SHARED := ["data", "pal", "move"]   # never changed in place: kept by reference
const AI_SKIP := ["rng", "skill"]                  # the CPUs share sim_rng (saved once); the level never changes


## Everything needed to go back to this game frame later (VS matches; not training). About 10 KB, see test_rollback.
func save_state() -> Dictionary:
	var m := {}
	for n in SIM_VARS:
		m[n] = Snapshot.copy(get(n), false)
	return {
		"main": m,
		"f": [Snapshot.capture(p1, [], FIGHTER_SHARED), Snapshot.capture(p2, [], FIGHTER_SHARED)],
		"ai": [Snapshot.capture(ai[0], AI_SKIP) if ai[0] != null else null,
			Snapshot.capture(ai[1], AI_SKIP) if ai[1] != null else null],
		"rng": sim_rng.state,
		"crowd": stage.excite,   # the crowd's cheering (cosmetic, but a replayed frame cheers again)
	}


## Checksum of a save_state() result (LAN play compares these to catch a desync).
func state_hash(s: Dictionary) -> int:
	return var_to_str(Snapshot.plain(s, [p1, p2])).hash()


## Puts the match back to a save_state() result (the same match: same fighter objects). The saved copy
## stays untouched, so one state can be loaded again and again.
func load_state(s: Dictionary) -> void:
	var m: Dictionary = s["main"]
	for n in m:
		set(n, Snapshot.copy(m[n], false))
	Snapshot.apply(p1, s["f"][0], FIGHTER_SHARED)
	Snapshot.apply(p2, s["f"][1], FIGHTER_SHARED)
	for i in 2:
		if ai[i] != null and s["ai"][i] != null:
			Snapshot.apply(ai[i], s["ai"][i])
	sim_rng.state = int(s["rng"])
	stage.excite = float(s.get("crowd", stage.excite))
	gray_rect.visible = gray > 0.0


# ------------------------------------------------------------------ LAN play

func _update_lan() -> void:
	mode_t += 1
	stage.update()
	var ev: String = net.poll()
	if ev == "lost" or ev == "bye":
		_net_abort("CONNECTION LOST" if ev == "lost" else "THE OPPONENT LEFT")
		return
	var ok: bool = gk["enter"] or inputs[0]["p"] or inputs[1]["p"]
	var back: bool = gk["esc"] or gk["padback"]
	var up: bool = inputs[0]["up"] or inputs[1]["up"]
	var dn: bool = inputs[0]["down"] or inputs[1]["down"]
	match mode:
		"lan":
			if up or dn:
				net_idx = (net_idx + (LAN_ITEMS.size() - 1 if up else 1)) % LAN_ITEMS.size()
				sfx.play("select")
			if back or (ok and LAN_ITEMS[net_idx] == "BACK"):
				sfx.play("select")
				_to_menu("battle")
			elif ok and LAN_ITEMS[net_idx] == "CREATE ROOM":
				sfx.play("confirm")
				if net.host():
					net.open_port()
					mode = "lan_host"
					net_msg = ""
				else:
					net_msg = "COULD NOT OPEN THE PORT"
			elif ok:
				sfx.play("confirm")
				mode = "lan_code"
				net_code_text = ""
				net_msg = ""
		"lan_host":
			net.poll_port()
			if ev == "joined":
				sfx.play("confirm")
				_net_to_select()
			elif back:
				sfx.play("select")
				net.close()
				mode = "lan"
				net_msg = ""
		"lan_code":
			if gk["esc"] or gk["padback"]:
				sfx.play("select")
				mode = "lan"
				net_msg = ""
			elif gk["confirm"]:
				if net.join_code(net_code_text):
					sfx.play("confirm")
					net_msg = ""
					net_join_t = 0
					mode = "lan_join"
				else:
					sfx.play("select")
					net_msg = "THAT IS NOT A ROOM CODE"
		"lan_join":
			net_join_t += 1
			if ev == "joined":
				sfx.play("confirm")
				_net_to_select()
			elif back:
				sfx.play("select")
				net.close()
				mode = "lan_code"
				net_msg = ""
			elif net_join_t == 600:
				net_msg = "THIS CODE ONLY WORKS ON THE SAME NETWORK" if Netplay.is_shared_address(net.peer_ip) else "NO ANSWER YET - CHECK THE CODE"
		"lan_select":
			_update_net_select(ok, back)


func _net_to_select() -> void:
	mode = "lan_select"
	mode_t = 0
	net_sel["ready"] = false
	net_stage_step = false
	net_sel["c"] = clampi(int(net_sel["c"]), 0, chars.size() - 1)
	net_peer_sel = {}
	net_msg = ""
	if net_bot:
		net_sel["c"] = net.side


func _update_net_select(ok: bool, back: bool) -> void:
	var inp: Dictionary = inputs[0]
	if net_stage_step and not net_sel["ready"]:
		var n := STAGE_NAMES.size() + 1
		var sd := int(inp["right"] or inputs[1]["right"]) - int(inp["left"] or inputs[1]["left"])
		if sd != 0:
			stage_cur = (stage_cur + sd + n) % n
			sfx.play("select")
		if ok:
			net_sel["ready"] = true
			sfx.play("confirm")
		elif back:
			net_stage_step = false
			sfx.play("select")
			back = false
	elif not net_sel["ready"]:
		if inp["left"] or inp["right"] or inputs[1]["left"] or inputs[1]["right"]:
			var cd := 1 if (inp["right"] or inputs[1]["right"]) else -1
			net_sel["c"] = posmod(int(net_sel["c"]) + cd, chars.size())
			sfx.play("select")
		if inp["up"] or inp["down"] or inputs[1]["up"] or inputs[1]["down"]:
			var d := -1 if (inp["up"] or inputs[1]["up"]) else 1
			net_sel["col"] = (int(net_sel["col"]) + d + COLORS) % COLORS
			sfx.play("select")
		if ok or (net_bot and mode_t == 30):
			net_stage_step = net.side == 0 and not net_bot
			net_sel["ready"] = not net_stage_step
			sfx.play("confirm")
	elif back:
		net_sel["ready"] = false
		sfx.play("select")
		back = false
	if back:
		set_stage(0)
		net.close()
		mode = "lan"
		net_msg = ""
		return
	if mode_t % 10 == 0:
		net.send({"t": "sel", "c": net_sel["c"], "col": net_sel["col"], "ready": net_sel["ready"], "stage": stage_cur})
	for d in net.inbox:
		match str(d.get("t", "")):
			"sel":
				net_peer_sel = d
			"start":
				if net.side == 1 and int(d.get("id", 0)) > net_id:
					_net_start(d)
					net.inbox.clear()
					return
	net.inbox.clear()
	# the host starts once both are ready
	if net.side == 0 and net_sel["ready"] and bool(net_peer_sel.get("ready", false)):
		var c := [int(net_sel["c"]), int(net_peer_sel["c"])]
		var col := [int(net_sel["col"]), int(net_peer_sel["col"])]
		if c[0] == c[1] and col[0] == col[1]:
			col[1] = (col[1] + 1) % COLORS   # same character and colour: player 2 takes the next colour
		_net_start({"t": "start", "id": net_id + 1, "seed": randi(), "c": c, "col": col,
			"rounds_idx": Config.rounds_idx, "time_idx": Config.time_idx,
			"stage": stage_cur if stage_cur < STAGE_NAMES.size() else randi() % STAGE_NAMES.size()})
		return
	_stage_preview(_net_stage())


## The stage shown on the online character select: the host's cursor.
func _net_stage() -> int:
	return stage_cur if net.side == 0 else clampi(int(net_peer_sel.get("stage", 0)), 0, STAGE_NAMES.size())


## Both sides: start match d["id"] with the host's characters, colours, settings and seed.
func _net_start(d: Dictionary) -> void:
	net_id = int(d["id"])
	net.match_id = net_id
	if net.side == 0:
		net_start_msg = d
		net.send(d)
	if net_cfg.is_empty():
		net_cfg = [Config.rounds_idx, Config.time_idx]
	Config.rounds_idx = int(d["rounds_idx"])
	Config.time_idx = int(d["time_idx"])
	demo = false
	training = false
	vs_cpu = true   # both keyboard halves control my fighter
	paused = false
	set_stage(int(d.get("stage", 0)))   # looks only, so a missing entry (an older version) is harmless
	next_seed = int(d["seed"])
	var c: Array = d["c"]
	var col: Array = d["col"]
	_start_match(int(c[0]), int(c[1]), int(col[0]), int(col[1]))
	ai = [null, null]
	rp_recording = false
	net_on = true
	net_end = -1
	net_peer_end = -1
	net_quit_t = 0
	net_bot_done = 0
	net.begin_match()


func _net_abort(msg: String) -> void:
	if net_bot:
		get_tree().quit()
	net.close()
	_net_leave_match()
	mode = "lan"
	net_idx = 0
	net_msg = msg
	sfx.play("select")


func _net_leave_match() -> void:
	set_stage(0)
	net_on = false
	if net_cfg.size() == 2:
		Config.rounds_idx = int(net_cfg[0])
		Config.time_idx = int(net_cfg[1])
	net_cfg = []
	projectiles.clear()
	effects.clear()
	paused = false
	demo = false
	training = false
	vs_cpu = true


## One real frame of a LAN match: messages, ESC, the end menu, then net.tick (which plays game frames).
func _update_net_match() -> void:
	var ev: String = net.poll()
	if ev == "lost" or ev == "bye":
		_net_abort("CONNECTION LOST" if ev == "lost" else "THE OPPONENT LEFT")
		return
	if net.side == 0 and net.remote_max < Netplay.DELAY and frame % 10 == 0:
		net.send(net_start_msg)   # until the joiner's first inputs arrive
	for d in net.inbox:
		match str(d.get("t", "")):
			"end":
				if int(d.get("id", -1)) == net_id:
					net_peer_end = int(d.get("c", -1))
			"start":
				if net.side == 1 and int(d.get("id", 0)) > net_id:
					net.inbox.clear()
					_net_start(d)
					return
	net.inbox.clear()
	if net_quit_t > 0:
		net_quit_t -= 1
	if gk["esc"] or gk["padback"]:
		if net_quit_t > 0 and not (mode == "matchend" and mode_t > END_MENU_T):
			_net_abort("")
			return
		net_quit_t = 120
	if mode == "matchend" and mode_t > END_MENU_T and _net_end_menu():
		return
	var bits: int = in_bits[0]
	if net_bot:
		bits = _net_bot_input()
	net.tick(self, bits)


## The menu after a LAN match. Returns true when the match was left.
func _net_end_menu() -> bool:
	var n := END_NET_ITEMS.size()
	if net_end < 0:
		if inputs[0]["up"] or inputs[1]["up"]:
			end_idx = (end_idx + n - 1) % n
			sfx.play("select")
		if inputs[0]["down"] or inputs[1]["down"]:
			end_idx = (end_idx + 1) % n
			sfx.play("select")
		if gk["enter"] or inputs[0]["p"] or inputs[1]["p"] or (net_bot and mode_t > END_MENU_T + 30):
			net_end = end_idx
			if net_bot:   # tests: --net-rematch plays a second match, then both leave
				net_end = 0 if (OS.get_cmdline_user_args().has("--net-rematch") and net_id == 1) else 2
			sfx.play("confirm")
	if net_end >= 0 and frame % 10 == 0:
		net.send({"t": "end", "id": net_id, "c": net_end})
	if net_bot and net_bot_done == 0 and mode_t > END_MENU_T + 20:
		print("NET match %d seed %d stage %d" % [net_id, match_seed, stage_i])
		net_bot_done = 1
		print("NET RESULT side %d: %d frames, %s %d-%d %s, hp %.1f / %.1f, rollbacks %d (%d frames, max %d), waits %d, checks ok %d, desync at %d, ping %d ms" % [
			net.side, net.cur, p1.data["name"], p1.wins, p2.wins, p2.data["name"], p1.hp, p2.hp,
			net.rollbacks, net.rolled_frames, net.max_roll, net.waits, net.checks_ok, net.desync_at, net.ping_ms])
	if net_end == 2 or net_peer_end == 2:
		_net_abort("" if net_end == 2 else "THE OPPONENT LEFT")
		return true
	if net_end < 0 or net_peer_end < 0:
		return false
	if net_end == 1 or net_peer_end == 1:
		_net_leave_match()
		_net_to_select()
		return true
	# both chose REMATCH: the host starts the next match (same characters)
	if net.side == 0:
		var d := net_start_msg.duplicate()
		d["id"] = net_id + 1
		d["seed"] = randi()
		_net_start(d)
		return true
	return false


## Tests (--net-bot): a player that holds a direction for a while and taps buttons now and then.
func _net_bot_input() -> int:
	var r := net_bot_rng
	if r.randf() < 0.08:
		net_bot_bits &= ~0xF
		net_bot_bits |= [0, 1, 2, 4, 8, 9, 10, 0][r.randi_range(0, 7)]
	net_bot_bits &= 0xF
	for k in 6:
		if r.randf() < 0.04:
			net_bot_bits |= 1 << (4 + k)
	return net_bot_bits


## Plays one game frame with both sides' 10-bit input (called by net.tick, also again after a rollback).
func net_play(b0: int, p0: int, b1: int, p1b: int) -> void:
	var real_gk := gk
	gk = {}
	for k in real_gk:
		gk[k] = false
	var keep := inputs
	inputs = [_idle_input(), _idle_input()]
	inputs[0].merge(unpack_input(b0, p0), true)
	inputs[1].merge(unpack_input(b1, p1b), true)
	_update_game()
	gk = real_gk
	inputs = keep


func _draw_lan() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.1, 0.55))
	Loc.draw_centered(self, W / 2.0, 20, Loc.t("ONLINE"), 4, Color.WHITE, OUTLINE, gold_rows)
	var dim := Color(0.8, 0.78, 0.9)
	var hi := Color(1, 0.9, 0.3)
	match mode:
		"lan":
			for i in LAN_ITEMS.size():
				Loc.draw_zoomed_centered(self, W / 2.0, 80 + i * 22, Loc.t(LAN_ITEMS[i]), 2, hi if i == net_idx else dim, OUTLINE,
					Loc.zoom("lan%d" % i, i == net_idx, frame))
			Loc.draw_centered(self, W / 2.0, 164, Loc.t("PLAY A FRIEND WITH A ROOM CODE"), 1, dim, OUTLINE)
		"lan_host":
			Loc.draw_centered(self, W / 2.0, 62, Loc.t("WAITING FOR A PLAYER..."), 2, hi if frame % 60 < 45 else dim, OUTLINE)
			if net.upnp_state == "working":
				Loc.draw_centered(self, W / 2.0, 104, Loc.t("PREPARING THE ROOM..."), 1, Color.WHITE, OUTLINE)
			elif net.room_code != "":
				Loc.draw_centered(self, W / 2.0, 88, Loc.t("ROOM CODE"), 1, dim, OUTLINE)
				Loc.draw_centered(self, W / 2.0, 102, net.room_code, 3, hi, OUTLINE)
			if net.upnp_state == "fail":
				var warn := Color(1, 0.6, 0.5)
				Loc.draw_centered(self, W / 2.0, 134, Loc.t("THIS CODE ONLY WORKS ON THE SAME NETWORK"), 1, warn, OUTLINE)
				Loc.draw_centered(self, W / 2.0, 148, Loc.t(net.upnp_err), 1, dim, OUTLINE)
				Loc.draw_centered(self, W / 2.0, 162, Loc.t("FOR A FRIEND FAR AWAY, LET THEM CREATE THE ROOM"), 1, Color.WHITE, OUTLINE)
				Loc.draw_centered(self, W / 2.0, 222, Loc.t("C: COPY    R: TRY AGAIN    ESC: BACK"), 1, Color.WHITE, OUTLINE)
			elif net.upnp_state == "ok":
				Loc.draw_centered(self, W / 2.0, 134, Loc.t("SEND THIS CODE TO YOUR OPPONENT"), 1, Color.WHITE, OUTLINE)
				Loc.draw_centered(self, W / 2.0, 222, Loc.t("C: COPY THE CODE    ESC: BACK"), 1, Color.WHITE, OUTLINE)
		"lan_code":
			Loc.draw_centered(self, W / 2.0, 80, Loc.t("TYPE THE ROOM CODE"), 1, dim, OUTLINE)
			Loc.draw_centered(self, W / 2.0, 100, net_code_text + ("_" if frame % 40 < 20 else " "), 3, hi, OUTLINE)
			Loc.draw_centered(self, W / 2.0, 222, Loc.t("CTRL+V: PASTE    ENTER: CONNECT    ESC: BACK"), 1, Color.WHITE, OUTLINE)
		"lan_join":
			Loc.draw_centered(self, W / 2.0, 90, Loc.t("CONNECTING..."), 2, hi if frame % 60 < 45 else dim, OUTLINE)
			Loc.draw_centered(self, W / 2.0, 222, Loc.t("ESC: BACK"), 1, Color.WHITE, OUTLINE)
		"lan_select":
			_draw_net_select()
	if net_msg != "":
		Loc.draw_centered(self, W / 2.0, 200, Loc.t(net_msg), 1, Color(1, 0.6, 0.5), OUTLINE)


func _draw_net_select() -> void:
	var sides := [net_sel, net_peer_sel] if net.side == 0 else [net_peer_sel, net_sel]
	for i in 2:
		var d: Dictionary = sides[i]
		var x := W * (0.28 if i == 0 else 0.72)
		var mine: bool = i == net.side
		Loc.draw_centered(self, x, 60, Loc.t("YOU") if mine else Loc.t("OPPONENT"), 1, Color(1, 0.7, 0.85) if mine else Color(0.6, 0.85, 1), OUTLINE)
		Loc.draw_centered(self, x, 74, "P%d" % (i + 1), 1, Color.WHITE, OUTLINE)
		if d.is_empty():
			Loc.draw_centered(self, x, 110, "...", 2, Color(0.7, 0.7, 0.8), OUTLINE)
			continue
		var ch: Dictionary = chars[clampi(int(d.get("c", 0)), 0, chars.size() - 1)]
		var pal: Dictionary = ch["pals"][clampi(int(d.get("col", 0)), 0, COLORS - 1)]
		Loc.draw_centered(self, x, 100, str(ch["name"]), 3, Color.WHITE, OUTLINE, gold_rows)
		draw_rect(Rect2(x - 30, 130, 60, 10), pal["gi"])
		draw_rect(Rect2(x - 30, 140, 60, 4), pal["belt"])
		var ready: bool = d.get("ready", false)
		Loc.draw_centered(self, x, 156, Loc.t("READY") if ready else Loc.t("SELECTING"), 2, Color(0.5, 1, 0.6) if ready else Color(0.75, 0.75, 0.8), OUTLINE)
	# the host's stage
	var on: bool = net_stage_step and not net_sel["ready"]
	var st := Loc.t("STAGE: %s") % _stage_label(_net_stage())
	Loc.draw_zoomed_centered(self, W / 2.0, 196, "< " + st + " >" if on else st, 1, Color(1, 0.9, 0.35) if on else Color(0.8, 0.8, 0.9), OUTLINE,
		Loc.zoom("netstage", on, frame))
	var hint := "A/D: STAGE   J: READY   ESC: BACK" if on else "A/D: CHARACTER   W/S: COLOR   J: READY   ESC: BACK"
	Loc.draw_centered(self, W / 2.0, 222, Loc.t(hint), 1, Color.WHITE, OUTLINE)


func _draw_net_hud() -> void:
	var col := Color(0.8, 0.9, 1.0)
	Loc.draw_centered(self, W / 2.0, 40, Loc.t("PING %d MS") % net.ping_ms, 1, col, OUTLINE)
	if net.in_match and net.cur - net.remote_max > Netplay.MAX_AHEAD:
		Loc.draw_centered(self, W / 2.0, 52, Loc.t("WAITING FOR THE OPPONENT..."), 1, Color(1, 0.8, 0.4), OUTLINE)
	if net.desync_at >= 0:
		Loc.draw_centered(self, W / 2.0, 64, "DESYNC (%d)" % net.desync_at, 1, Color(1, 0.3, 0.3), OUTLINE)
	if net_quit_t > 0:
		Loc.draw_centered(self, W / 2.0, 200, Loc.t("PRESS ESC AGAIN TO LEAVE"), 1, Color(1, 0.6, 0.5), OUTLINE)
	if mode == "matchend" and mode_t > END_MENU_T:
		for i in END_NET_ITEMS.size():
			var on := i == (net_end if net_end >= 0 else end_idx)
			var label := Loc.t(END_NET_ITEMS[i])
			if on:
				label = "> " + label + " <"
			Loc.draw_zoomed_centered(self, W / 2.0, 178 + i * 14, label, 1, Color(1, 0.9, 0.4) if on else Color(0.75, 0.75, 0.8), OUTLINE, Loc.zoom("netend%d" % i, on, frame))
		var them := Loc.t("WAITING FOR THE OPPONENT...") if net_peer_end < 0 else Loc.t(END_NET_ITEMS[net_peer_end])
		Loc.draw_centered(self, W / 2.0, 222, Loc.t("OPPONENT: %s") % them, 1, Color(0.6, 0.85, 1), OUTLINE)


# ------------------------------------------------------------------ replays

## Called once per game frame, right before the frame is simulated: records what each human fighter gets,
## or (playing) gives each human side what was recorded. CPU sides think for themselves from the same seed.
func _rp_frame() -> void:
	if rp_on:
		for i in 2:
			if ai[i] == null:
				inputs[i].merge(Replay.unpack_sim(Replay.code_at(rp_frames, rp_f, i)), true)
		rp_f += 1
	elif rp_recording:
		var at := rp_frames.size()
		rp_frames.resize(at + Replay.BYTES)
		for i in 2:
			rp_frames.encode_u16(at + i * 2, Replay.pack_sim(inputs[i]) if ai[i] == null else 0)


func _rp_save() -> void:
	if not rp_recording:
		return
	rp_recording = false
	var h := rp_head.duplicate()
	h["names"] = [str(p1.data["name"]), str(p2.data["name"])]
	h["wins"] = [p1.wins, p2.wins]
	Replay.save(h, rp_frames)


func _open_replays() -> void:
	rp_list = Replay.list()
	rp_idx = clampi(rp_idx, 0, maxi(0, rp_list.size() - 1))
	mode = "replays"
	mode_t = 0


func _update_replays() -> void:
	mode_t += 1
	stage.update()
	if gk["esc"] or gk["back"] or gk["padback"]:
		sfx.play("select")
		_to_menu("training")
		return
	var n := rp_list.size()
	if n == 0:
		if gk["enter"] or inputs[0]["p"] or inputs[1]["p"]:
			_to_menu("training")
		return
	if inputs[0]["up"] or inputs[1]["up"]:
		rp_idx = (rp_idx + n - 1) % n
		sfx.play("select")
	if inputs[0]["down"] or inputs[1]["down"]:
		rp_idx = (rp_idx + 1) % n
		sfx.play("select")
	if gk["enter"] or inputs[0]["p"] or inputs[1]["p"]:
		sfx.play("confirm")
		start_replay(rp_list[rp_idx])


## Plays a replay (an entry of Replay.list()): the match is set up exactly as it was and run again.
func start_replay(d: Dictionary) -> void:
	rp_frames = Replay.frames_of(d)
	rp_head = d
	rp_cfg = [Config.rounds_idx, Config.time_idx]
	Config.rounds_idx = int(d.get("rounds_idx", Config.rounds_idx))
	Config.time_idx = int(d.get("time_idx", Config.time_idx))
	demo = false
	training = false
	vs_cpu = str(d.get("mode", "")) == "cpu"
	paused = false
	rp_on = true
	rp_f = 0
	rp_paused = false
	rp_fast = false
	set_stage(int(d.get("stage", 0)))
	next_seed = int(d.get("seed", 0))
	var c: Array = d.get("c", [0, 1])
	var col: Array = d.get("col", [0, 1])
	_start_match(int(c[0]), int(c[1]), int(col[0]), int(col[1]))
	var sk: Array = d.get("skill", [-1.0, -1.0])
	for i in 2:
		ai[i] = null
		if float(sk[i]) >= 0.0:
			ai[i] = _new_ai()
			ai[i].skill = float(sk[i])


func _rp_restore_config() -> void:
	if rp_cfg.size() == 2:
		Config.rounds_idx = int(rp_cfg[0])
		Config.time_idx = int(rp_cfg[1])
	rp_cfg = []


func _end_replay() -> void:
	_to_title()
	_open_replays()


## Playback: ENTER / attack pauses, holding right plays at double speed, ESC ends.
func _update_replay_play() -> void:
	if gk["esc"] or gk["back"] or gk["padback"] or (mode == "matchend" and mode_t > RP_END_T):
		sfx.play("select")
		_end_replay()
		return
	if gk["enter"] or inputs[0]["p"] or inputs[1]["p"]:
		rp_paused = not rp_paused
		sfx.play("select")
	rp_fast = bool(prev_raw[0].get("r", false)) or bool(prev_raw[1].get("r", false))
	var steps := 0 if rp_paused else (2 if rp_fast else 1)
	var real_gk := gk
	gk = {}
	for k in real_gk:
		gk[k] = false
	for s in steps:
		for i in 2:
			inputs[i] = _idle_input()
		_update_game()
		if not rp_on:
			break
	gk = real_gk


## No input at all (fight and menu fields), used while a replay drives the match.
func _idle_input() -> Dictionary:
	var r := unpack_input(0, 0)
	for k in ["p", "k", "b", "start", "up", "down", "up_rep", "down_rep", "left", "right"]:
		r[k] = false
	return r


func _draw_replays() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.1, 0.55))
	Loc.draw_centered(self, W / 2.0, 20, Loc.t("REPLAY"), 4, Color.WHITE, OUTLINE, gold_rows)
	if rp_list.is_empty():
		Loc.draw_centered(self, W / 2.0, 120, Loc.t("NO REPLAYS YET"), 2, Color(0.8, 0.8, 0.9), OUTLINE)
	for i in rp_list.size():
		var d: Dictionary = rp_list[i]
		var on := i == rp_idx
		var y := 62.0 + i * 14.0
		var names: Array = d.get("names", ["?", "?"])
		var wins: Array = d.get("wins", [0, 0])
		var md: String = {"cpu": "VS CPU", "2p": "VS 2P", "demo": "CPU VS CPU"}.get(str(d.get("mode", "")), "")
		var line := "%s   %s   %s %d - %d %s" % [str(d.get("date", "")), Loc.t(md), names[0], int(wins[0]), int(wins[1]), names[1]]
		if on:
			draw_rect(Rect2(60, y - 3, W - 120, 13), Color(1, 0.85, 0.3, 0.18))
		Loc.draw_zoomed_centered(self, W / 2.0, y, line, 1, Color(1, 0.9, 0.3) if on else Color(0.8, 0.78, 0.9), OUTLINE,
			Loc.fit(Loc.zoom("replay%d" % i, on, frame), Loc.text_width(line), W - 130))
	Loc.draw_centered(self, W / 2.0, 222, Loc.t("W/S: SELECT    J OR ENTER: PLAY    ESC: BACK"), 1, Color.WHITE, OUTLINE)


func _draw_replay_hud() -> void:
	var tag := Loc.t("REPLAY")
	if rp_paused:
		tag += "  ||"
	elif rp_fast:
		tag += "  >>"
	if rp_paused or frame % 60 < 45:
		Loc.draw_centered(self, W / 2.0, 40, tag, 2, Color(1, 0.9, 0.4), OUTLINE)
	Loc.draw_centered(self, W / 2.0, 252, Loc.t("ENTER: PAUSE    HOLD RIGHT: FAST    ESC: END"), 1, Color.WHITE, OUTLINE)


func _to_title() -> void:
	if rp_on:
		_rp_restore_config()
	rp_on = false
	rp_recording = false
	_to_menu("home")
	demo = false
	training = false
	vs_cpu = true
	paused = false
	projectiles.clear()
	effects.clear()


## col1 / col2: colour indices from the select screen; -1 = default (P2 takes the 2nd colour on a mirror match).
func _start_match(c1: int, c2: int, col1: int = -1, col2: int = -1) -> void:
	if col1 < 0:
		col1 = 0
	if col2 < 0:
		col2 = (1 if col1 == 0 else 0) if c1 == c2 else 0
	p1 = Fighter.new()
	p2 = Fighter.new()
	p1.setup(0, chars[c1], chars[c1]["pals"][col1])
	p2.setup(1, chars[c2], chars[c2]["pals"][col2])
	fighters = [p1, p2]
	proj_id = 0
	match_f = 0
	# left over from an earlier match these would differ between two online players (false DESYNC)
	tech_at = -1
	shake = 0.0
	announce_y = 96.0
	sfx.reset_heard()
	announce_t = 0
	announce_text = ""
	announce_total = 1
	announce_scale = 4
	match_seed = next_seed if next_seed >= 0 else randi()
	next_seed = -1
	sim_rng.seed = match_seed
	tr.rng = sim_rng
	ai = [_new_ai() if demo else null, _new_ai() if (vs_cpu and not training) else null]
	p1.no_ko = training
	p2.no_ko = training
	round_num = 1
	end_idx = 0
	tr.reset_stats()
	tr.dummy_data = chars[c2]
	if training:
		p1.meter = tr.start_meter()
		p2.meter = tr.start_meter()
		p1.meter2 = tr.start_meter()
		p2.meter2 = tr.start_meter()
	rp_recording = not training and not rp_on
	if rp_recording:
		rp_frames = PackedByteArray()
		rp_head = {"mode": "demo" if demo else ("cpu" if vs_cpu else "2p"), "c": [c1, c2], "col": [col1, col2],
			"rounds_idx": Config.rounds_idx, "time_idx": Config.time_idx, "seed": match_seed, "stage": stage_i,
			"skill": [ai[0].skill if ai[0] != null else -1.0, ai[1].skill if ai[1] != null else -1.0],
			"date": Time.get_datetime_string_from_system().substr(5, 11).replace("T", " ").replace("-", "/")}
	_start_round()


func _new_ai():
	var a = AI.new()
	a.skill = Config.cpu_skill()
	a.rng = sim_rng
	return a


func _start_round() -> void:
	p1.reset_round(STAGE_W * 0.5 - 55.0, 1)
	p2.reset_round(STAGE_W * 0.5 + 55.0, -1)
	if not training:
		# the power gauge starts empty every round; the SUB gauge (meter2) carries over
		p1.meter = 0.0
		p2.meter = 0.0
	projectiles.clear()
	effects.clear()
	timer = Config.round_time()   # -1 = no time limit
	timer_frames = 0
	mode = "intro"
	mode_t = 0
	_set_zoom(Z_MAX)
	cam.x = STAGE_W * 0.5 - VIS_W * 0.5
	cam_y = 0.0
	hitstop = 0
	freeze = 0
	slowmo = 0
	tstop = 0
	tstop_victim = null
	gray = 0.0
	gray_rect.visible = false
	for f in fighters:
		f.anim_slow = 1.0
	round_winner = null
	combo_disp = [{"n": 0, "t": 0}, {"n": 0, "t": 0}]
	counter_disp = [{"k": "", "t": 0}, {"k": "", "t": 0}]
	if training:
		mode = "fight"
		_announce("TRAINING", 60, 3)
		# START POSITION setting: [p1 x, p1 facing, p2 x, p2 facing]
		var sp: Array = tr.start_position(STAGE_W, WALL)
		p1.reset_round(float(sp[0]), int(sp[1]))
		p2.reset_round(float(sp[2]), int(sp[3]))
		var mid: float = (p1.pos.x + p2.pos.x) * 0.5
		cam.x = clampf(mid - VIS_W * 0.5, 0.0, STAGE_W - VIS_W)


func _training_reset() -> void:
	var m1: float = p1.meter
	var m2: float = p2.meter
	var s1: float = p1.meter2
	var s2: float = p2.meter2
	_start_round()
	p1.meter = m1
	p2.meter = m2
	p1.meter2 = s1
	p2.meter2 = s2
	announce_t = 0
	tr.play_i = 0   # playback restarts from the beginning


## SUB gauge: a defensive gauge (meant for escaping long pressure; its moves come later).
## It fills from defending and from taking damage, never from attacking.
## Order: taking a hit < guard < throw tech < just guard.
const SUB_HURT := 1.0      # each hit taken (strikes, projectiles, throws)
const SUB_GUARD := 2.5     # each blocked hit (strikes and projectiles)
const SUB_TECH := 6.0      # breaking a throw (not when both throw at once)
const SUB_JUST := 12.0     # just guard (instead of SUB_GUARD)
const SUB_SEGMENTS := 3    # the gauge is split into this many stocks


## Power gauge gain.
func _gain(f, amount: float) -> void:
	if f == super_hitter:
		return   # a super that connects builds no power gauge for its user
	f.meter = minf(100.0, f.meter + amount)


## SUB gauge gain (defensive actions only).
func _gain_sub(f, amount: float) -> void:
	f.meter2 = minf(100.0, f.meter2 + amount)


## Fight callouts (ROUND, FIGHT!, K.O., THROW TECH, super names, ...) stay in English in every language.
func _announce(text: String, dur: int, scale: int = 4, y: float = 96.0) -> void:
	announce_text = text
	announce_t = dur
	announce_total = dur
	announce_scale = scale
	announce_y = y


## One game frame (and the menus that can open over the match). Sounds asked for during the frame are
## tied to match_f, so a frame played again after a rollback does not repeat them (see sfx.play).
func _update_game() -> void:
	_update_game_frame()
	sfx.frame_key = -1


func _update_game_frame() -> void:
	if demo and gk["enter"]:
		_to_title()
		return
	if paused and training and cmdlist.open:
		# the command list sits on top of the settings menu: ESC / J closes it back to the menu
		var ci: Dictionary = inputs[0]
		if ci["left"] or ci["right"]:
			sfx.play("select")
		if not cmdlist.update(ci, gk["pause"] or gk["esc"] or gk["padback"]):
			sfx.play("select")
		return
	if paused and training and (gk["pause"] or gk["padback"]) and tr.menu_back():
		sfx.play("select")   # ESC / ○ on a settings page: back to the first page
		return
	if gk["pause"] and (mode == "fight" or mode == "intro"):
		paused = not paused
		if paused and training:
			tr.open_menu()
		sfx.play("select")
		return
	if paused and gk["padback"]:
		# controller ○ closes the pause / training settings menu
		paused = false
		sfx.play("select")
		return
	if paused:
		if training:
			var inp: Dictionary = inputs[0]
			var act: String = tr.update_menu(inp, inp["p"] or gk["confirm"])
			if tr.menu_moved(inp) or act == "moved":
				sfx.play("select")
			match act:
				"resume":
					paused = false
				"reset":
					paused = false
					_training_reset()
				"exit":
					_to_title()
				"keys":
					open_key_config()
				"cmdlist":
					cmdlist.open = true
					cmdlist.page = 0
				"record":
					paused = false
					_announce(tr.toggle_record(), 50, 2, 70.0)
				"play":
					paused = false
					var msg: String = tr.toggle_play()
					if msg != "":
						_announce(msg, 40, 2, 70.0)
		elif gk["back"]:
			_to_title()
		return
	if training:
		tr.record_input(inputs[0], p1.facing)
		if gk["reset"]:
			_training_reset()
			return
		if gk["rec"]:
			_announce(tr.toggle_record(), 50, 2, 70.0)
		if gk["play"]:
			var pm: String = tr.toggle_play()
			if pm != "":
				_announce(pm, 40, 2, 70.0)
	match_f += 1
	sfx.begin_frame(match_f)
	_rp_frame()
	mode_t += 1
	stage.update()
	for f in fighters:
		if f.hit_flash > 0:
			f.hit_flash -= 1
	shake = maxf(0.0, shake - 0.4)
	_update_effects()
	for c in combo_disp + counter_disp:
		if int(c["t"]) > 0:
			c["t"] = int(c["t"]) - 1
	if announce_t > 0:
		announce_t -= 1
	var slow_skip := false
	if freeze <= 0 and hitstop <= 0 and slowmo > 0:
		slowmo -= 1
		slow_skip = slowmo % SLOW_STEP != 0
		for f in fighters:
			f.anim_slow = SLOW_ANIM if slowmo > 0 else 1.0
		if slow_skip:
			for f in fighters:
				f._animate()   # keep the slow-motion movement smooth between game frames
	# grey world while slowed (fades in over 4 frames, back to colour the moment the blow comes out).
	# TIME STOP greys only the background: the fighters move to `fg`, above the filter (see _split_fg)
	gray = minf(1.0, gray + 0.25) if slowmo > 0 or tstop > 0 else 0.0
	gray_rect.visible = gray > 0.0
	if gray > 0.0:
		(gray_rect.material as ShaderMaterial).set_shader_parameter("amount", gray)
	if freeze > 0 or hitstop > 0 or slow_skip:
		# keep reading human input during the pause so cancels / throws typed now still count
		if mode == "fight":
			for i in 2:
				if ai[i] == null and not (training and i == 1):
					fighters[i].feed_input(inputs[i], false)
			if training and tr.rec_state > 0:
				p2.feed_input(inputs[0], false)
				tr.rec_hitstop(inputs[0])
		if freeze > 0:
			freeze -= 1
		elif hitstop > 0:
			hitstop -= 1
		return
	if mode == "ko" and mode_t < 80 and mode_t % 3 != 0:
		_check_round_end()
		return

	match mode:
		"intro":
			if mode_t == 10:
				_announce("ROUND %d" % round_num, 60)
				sfx.play("round")
			elif mode_t == 80:
				_announce("FIGHT!", 40)
				sfx.play("fight")
			elif mode_t >= 100:
				mode = "fight"
				mode_t = 0
		"fight":
			if not training and timer >= 0:
				timer_frames += 1
				if timer_frames >= 60:
					timer_frames = 0
					timer = maxi(0, timer - 1)
		"matchend":
			if demo:
				var go: bool = gk["enter"] or inputs[0]["p"] or inputs[1]["p"]
				if (mode_t > END_MENU_T and go) or mode_t > 300:
					set_stage(randi() % STAGE_NAMES.size())
					_start_match(randi() % chars.size(), randi() % chars.size())
					return
			elif mode_t > END_MENU_T and _update_end_menu():
				return

	if tstop > 0:
		tstop -= 1
		if tstop == 0 or mode != "fight" or not tstop_victim.frozen:
			_end_tstop()
	var i0 := _neutral()
	var i1 := _neutral()
	if mode == "fight":
		i0 = ai[0].think(p1, p2, projectiles) if ai[0] != null else inputs[0]
		i1 = ai[1].think(p2, p1, projectiles) if ai[1] != null else inputs[1]
		if training:
			if tr.rec_state > 0:
				i1 = tr.rec_input(inputs[0], p2)
				i0 = _neutral()
			elif tr.play_on:
				i1 = tr.play_input(p2)
			else:
				i1 = tr.dummy_input(p2, p1)
	var prev_x := [p1.pos.x, p2.pos.x]
	# TIME STOP: the frozen fighter does not step at all (its timers, motion and hit / block stun wait)
	if not p1.frozen:
		p1.step(i0, p2)
	if not p2.frozen:
		p2.step(i1, p1)
	_check_tech()
	_check_roll_catch()
	_handle_events(p1)
	_handle_events(p2)
	_hold_corner_side(prev_x)
	_push_apart(prev_x)
	_update_projectiles()
	_check_throws()
	_check_hits()
	if tstop > 0 and tstop_victim.hp <= 0.0:
		_end_tstop()   # KO: let them fall
	_constrain(prev_x)
	_update_camera()
	if training:
		tr.after_step(p1, p2)
	else:
		_check_round_end()


func _handle_events(f) -> void:
	for e in f.events:
		match e["type"]:
			"sound":
				sfx.play(e["name"], float(e.get("pitch", 1.0)))
			"dust":
				_add_effect("dust", Vector2(float(e["x"]), 0.0))
			"projectile":
				var sup: bool = e["super"]
				var st: String = e.get("str", "m")
				proj_id += 1
				# light = slow, heavy = fast (Fighter.FIREBALL_SPEED)
				var spd: float = 4.6 if sup else float(f.data["fb_speed"]) * float(Fighter.FIREBALL_SPEED[st])
				projectiles.append({
					"owner": f, "x": f.pos.x + 30.0 * f.facing, "y": f.pos.y - 48.0,
					"vx": spd * f.facing, "r": 11.0 if sup else 6.0, "t": 0, "id": proj_id, "super": sup,
					"dead": false,
					"m": {"dmg": 25.0 if sup else 7.0, "hs": 24 if sup else 31, "bs": 38 if sup else 26, "push": 4.0, "lvl": "mid",
						"chip": 4.0 if sup else 1.5, "kd": sup, "hard": sup, "stop": 14 if sup else 9, "super": sup},
				})
				if sup or f.data.get("ball", "") != "wind":
					sfx.play("fireball")
				else:
					_add_effect("gust" if f.facing > 0 else "gust_l", f.pos)
					sfx.play("ballwind", {"l": 0.92, "m": 1.0, "h": 1.1}[st])   # only here, not while it flies
			"inhale":
				_add_effect("inhale" if int(e["dir"]) > 0 else "inhale_l", Vector2(float(e["x"]), float(e["y"])))
			"qstep_start":
				pass   # PHANTOM STEP windup (the burst below is "qstep")
			"qstep":
				sfx.play("qstep")
				_add_effect("dust", Vector2(f.pos.x, 0.0))
				counter_disp[f.idx] = {"k": "ps", "t": 50}
			"tstop":
				freeze = TS_FLASH
				tstop = TS_FRAMES
				tstop_victim = p2 if f == p1 else p1
				tstop_victim.frozen = true
				sfx.play("tstop")
				_announce("TIME STOP", TS_FLASH + 10, 2, 70.0)
				_add_effect("ring", f.pos + Vector2(0, -40), Color(0.6, 0.85, 1.0))
				stage.cheer(1.5)
			"subrev":
				slowmo = SUB_SLOW
				sfx.play("slowin")   # the blow itself sounds "subrev" (fighter, first active frame)
				_add_effect("ring", f.pos + Vector2(0, -36), f.pal["fx"])
				counter_disp[f.idx] = {"k": "sr", "t": 60}
			"super":
				freeze = 45
				sfx.play("super")
				_announce(f.data["super2_name"] if int(e.get("lvl", 2)) == 1 else f.data["super_name"], 45, 2, 70.0)
				_add_effect("ring", f.pos + Vector2(0, -40))
				stage.cheer(2.0)
			"throw_hit":
				_throw_land(f, e["victim"], int(e["dir"]))
	f.events.clear()


func _end_tstop() -> void:
	if tstop_victim != null and tstop_victim.frozen:
		tstop_victim.frozen = false
		sfx.play("tresume")
		_add_effect("ring", tstop_victim.pos + Vector2(0, -40), Color(0.6, 0.85, 1.0))
	tstop = 0
	tstop_victim = null


# ------------------------------------------------------------------ throws

func _in_throw_range(a, v) -> bool:
	var front: float = (v.pos.x - a.pos.x) * a.facing
	return front > 0.0 and front <= Fighter.THROW_RANGE and absf(v.pos.y - a.pos.y) < 2.0


func _throw_active(f) -> bool:
	if f.frozen or f.state != "attack" or f.move_name != "throw" or f.move_hit:
		return false
	var s: int = f.move["s"]
	var a: int = f.move["a"]
	return f.move_t > s and f.move_t <= s + a


## Throw grabs happen before strikes are checked. Both throwing each other = automatic tech.
func _check_throws() -> void:
	var t1: bool = _throw_active(p1) and _in_throw_range(p1, p2) and p2.throwable()
	var t2: bool = _throw_active(p2) and _in_throw_range(p2, p1) and p1.throwable()
	if t1 and t2:
		_throw_tech(p1, p2)
		return
	for pair in [[p1, p2, t1], [p2, p1, t2]]:
		if not pair[2]:
			continue
		var a = pair[0]
		var v = pair[1]
		a.grab(v)
		_handle_events(a)
		hitstop = maxi(hitstop, 4)
		# CPU victims (and the training dummy when set) may break the throw
		tech_at = -1
		var tech_chance := 0.0
		if training and v == p2:
			tech_chance = 1.0 if int(tr.settings["tech"]) == 1 else 0.0
		elif ai[v.idx] != null:
			tech_chance = 0.45 * float(ai[v.idx].skill)
		if sim_rng.randf() < tech_chance:
			tech_at = sim_rng.randi_range(2, Fighter.TECH_WINDOW - 1)
		return


## Called every frame after the fighters step: the held fighter can press LP+LK to break free.
func _check_tech() -> void:
	for pair in [[p1, p2], [p2, p1]]:
		var a = pair[0]
		var v = pair[1]
		if a.state != "throw" or v.state != "thrown" or v.state_t > Fighter.TECH_WINDOW:
			continue
		var human: bool = ai[v.idx] == null and not (training and v == p2)
		if (human and v.throw_input > 0) or (not human and v.state_t == tech_at):
			_throw_tech(a, v)
			_gain_sub(v, SUB_TECH)
		return


func _throw_tech(a, v) -> void:
	var dir := 1 if v.pos.x > a.pos.x else -1
	for f in [a, v]:
		f.set_state("blockstun")
		f.stun = 16
		f.move = {}
		f.throw_input = 0
		f.crouching = false
		f.pos.y = 0.0   # the held fighter is lifted a little during the grab: put it back on the ground
		f.airborne = false
	a.vel.x = -dir * 3.2
	v.vel.x = dir * 3.2
	a.facing = dir
	v.facing = -dir
	hitstop = maxi(hitstop, 6)
	sfx.play("block", 0.8)
	_add_effect("block", (a.pos + v.pos) * 0.5 + Vector2(0, -50))
	_announce("THROW TECH", 40, 2, 70.0)


## The toss: damage, knockdown, effects.
func _throw_land(a, v, dir: int) -> void:
	var dmg: float = Fighter.THROW_DMG * float(a.data["power"])
	v.apply_hit(dir, dmg, 0, 0.0, true)
	v.no_tech = true   # throws are hard knockdowns
	if v.state == "juggle":
		v.vel = Vector2(dir * 3.0, -4.5)
	hitstop = maxi(hitstop, 10)
	shake = 5.0
	sfx.play("hit_h")
	_add_effect("hit_big", v.pos + Vector2(0, -36))
	_gain(a, 8.0)
	_gain(v, 4.0)
	_gain_sub(v, SUB_HURT)
	stage.cheer(0.8)
	if training and v == p2:
		tr.last_lvl = "throw"
		tr.on_hit(1, dmg, 1.0)
	if v.hp <= 0.0 and not v.no_ko:
		hitstop = 40
		shake = 8.0


# ------------------------------------------------------------------ physics & collisions

## Backstep timed against a forward roll (see Fighter.ROLL_CATCH_*): the roll is stopped on the same side.
func _check_roll_catch() -> void:
	for pair in [[p1, p2], [p2, p1]]:
		var r = pair[0]
		var a = pair[1]
		if not r.rolling_fwd() or r.roll_crossed:
			continue
		var age: int = r.roll_age()
		if age > Fighter.ROLL_CATCH_POST or a.state != "dash_b" or int(a.state_t) > age + Fighter.ROLL_CATCH_PRE:
			continue
		if absf(a.pos.x - r.pos.x) > Fighter.ROLL_CATCH_RANGE:
			continue
		r.roll_catch()           # the roll goes on, but carries the backstepper instead of passing
		counter_disp[a.idx] = {"k": "catch", "t": 70}
		sfx.play("block", 0.6)
		_add_effect("block", r.pos + Vector2(0, -20))
		stage.cheer(0.8)
		return


func _rolling_through() -> bool:
	return p1.rolling_fwd() or p2.rolling_fwd() or p1.passing_through() or p2.passing_through()

func _in_throw_anim() -> bool:
	return p1.state == "throw" or p1.state == "thrown" or p2.state == "throw" or p2.state == "thrown"


## Jumping at a cornered opponent: with less than a body's width (MIN_SEP) between them and the wall there is
## nowhere to land behind them, so the jumper stays in front instead of swapping sides and shoving them out.
## Only the jumper's own movement is stopped: an opponent who moves out of the corner can still get past.
## prev_x = both fighters' x before this frame's step.
func _hold_corner_side(prev_x: Array) -> void:
	if _in_throw_anim() or _rolling_through():
		return
	for i in 2:
		var a = fighters[i]
		var v = fighters[1 - i]
		if not a.airborne:
			continue
		var side := signf(float(prev_x[1 - i]) - float(prev_x[i]))   # +1: the opponent is on the right
		if side == 0.0 or (v.pos.x - float(prev_x[1 - i])) * side < -0.01:
			continue
		var room: float = STAGE_W - WALL - v.pos.x if side > 0.0 else v.pos.x - WALL
		if room >= MIN_SEP:
			continue
		# The gap opens up from 0 (high above) to MIN_SEP as the jumper comes down, so they slide down the front.
		# Once the bodies can touch (46), _push_apart does the rest and only the side has to be kept.
		var h := absf(a.pos.y - v.pos.y)
		var need := 0.5
		if h > 46.0:
			need = maxf(0.5, MIN_SEP * clampf((CORNER_TOP - h) / (CORNER_TOP - 46.0), 0.0, 1.0))
		if (v.pos.x - a.pos.x) * side < need:
			a.pos.x = v.pos.x - side * need


## Push boxes. They stay solid while a fighter is knocked down, so walking into a downed
## opponent stops you instead of letting you pass through and swap sides.
func _push_apart(prev_x: Array) -> void:
	if _in_throw_anim() or _rolling_through():
		return
	if absf(p1.pos.y - p2.pos.y) > 46.0:
		return
	var dx: float = p2.pos.x - p1.pos.x
	if absf(dx) >= MIN_SEP:
		return
	# On the ground keep the sides they had before this frame (p2 right of p1 -> +1).
	# In the air use the current sides, so jumping over (cross-ups) still works.
	var pdx: float = float(prev_x[1]) - float(prev_x[0])
	if p1.airborne or p2.airborne:
		pdx = dx
	var s := signf(pdx) if absf(pdx) > 0.01 else (signf(dx) if absf(dx) > 0.01 else float(p1.facing))
	var ov := MIN_SEP - dx * s   # how far they overlap (also covers a pass-through)
	if ov <= 0.0:
		return
	var d1: bool = p1.is_down()
	var d2: bool = p2.is_down()
	if p1.roll_carrying():
		# a caught forward roll pushes the backstepper along (they retreat together, no side swap)
		p2.pos.x += s * ov
	elif p2.roll_carrying():
		p1.pos.x -= s * ov
	elif d1 and not d2:
		# the standing fighter shoves the downed one along, slower than walking
		var carry := minf(ov, float(p2.data["walk"]) * DOWN_PUSH_RATE)
		p1.pos.x -= s * carry
		p2.pos.x += s * (ov - carry)
	elif d2 and not d1:
		var carry := minf(ov, float(p1.data["walk"]) * DOWN_PUSH_RATE)
		p2.pos.x += s * carry
		p1.pos.x -= s * (ov - carry)
	elif p1.frozen:
		p2.pos.x += s * ov   # a fighter stopped in time can't be shoved
	elif p2.frozen:
		p1.pos.x -= s * ov
	else:
		p1.pos.x -= s * ov * 0.5
		p2.pos.x += s * ov * 0.5


## prev_x = both fighters' x before this frame's step.
func _constrain(prev_x: Array) -> void:
	var dx: float = p2.pos.x - p1.pos.x
	if absf(dx) > MAX_SEP:
		# Only the fighter(s) who moved away this frame are held back; the other one stays put.
		var excess := absf(dx) - MAX_SEP
		var s := signf(dx)   # +1: p2 is on the right
		var out1 := maxf(0.0, -(p1.pos.x - float(prev_x[0])) * s)   # p1 moving away from p2
		var out2 := maxf(0.0, (p2.pos.x - float(prev_x[1])) * s)    # p2 moving away from p1
		var total := out1 + out2
		var share1 := 0.5 if total <= 0.0 else out1 / total
		p1.pos.x += excess * share1 * s
		p2.pos.x -= excess * (1.0 - share1) * s
	for f in fighters:
		f.pos.x = clampf(f.pos.x, WALL, STAGE_W - WALL)
	# keep bodies apart when one is pinned to a wall (downed fighters included)
	if _in_throw_anim() or _rolling_through() or absf(p1.pos.y - p2.pos.y) > 46.0:
		return
	dx = p2.pos.x - p1.pos.x
	var side: float = float(prev_x[1]) - float(prev_x[0])
	if absf(side) < 0.01 or p1.airborne or p2.airborne:
		side = dx
	if dx * signf(side) < MIN_SEP - 0.5:
		var left = p1 if side >= 0.0 else p2
		var right = p2 if side >= 0.0 else p1
		if left.pos.x <= WALL + 1.0:
			right.pos.x = left.pos.x + MIN_SEP
		elif right.pos.x >= STAGE_W - WALL - 1.0:
			left.pos.x = right.pos.x - MIN_SEP


func _update_camera() -> void:
	# zoom in when the fighters are close, zoom out as they separate
	var dist: float = absf(p2.pos.x - p1.pos.x)
	var want_w := clampf(dist + ZOOM_MARGIN, W / Z_MAX, W / Z_MIN)
	var z := lerpf(Z, W / want_w, 0.08)
	z = minf(z, W / (dist + EDGE * 2.0))   # never let a fighter leave the screen while zooming
	_set_zoom(z)
	var mid: float = (p1.pos.x + p2.pos.x) * 0.5
	var target := clampf(mid - VIS_W * 0.5, 0.0, STAGE_W - VIS_W)
	var cx := lerpf(cam.x, target, 0.15)
	# the smoothed camera must still keep both fighters inside the screen edges
	var lo := minf(p1.pos.x, p2.pos.x)
	var hi := maxf(p1.pos.x, p2.pos.x)
	if hi - lo <= VIS_W - EDGE * 2.0:
		cx = clampf(cx, hi + EDGE - VIS_W, lo - EDGE)
	cam.x = clampf(cx, 0.0, STAGE_W - VIS_W)
	# follow jumps upward so heads stay below the HUD
	var top := 0.0
	for f in fighters:
		top = minf(top, f.pos.y)
	var ty := minf(0.0, top - 72.0 + (GROUND_SCREEN - 44.0) / Z)
	cam_y = lerpf(cam_y, ty, 0.25)


func _set_zoom(z: float) -> void:
	Z = clampf(z, Z_MIN, Z_MAX)
	VIS_W = W / Z
	for f in fighters:
		f.px = 1.0 / (RS * Z)


func _check_hits() -> void:
	var res: Array = []
	for pair in [[p1, p2], [p2, p1]]:
		var a = pair[0]
		var v = pair[1]
		var hb: Rect2 = a.hitbox()
		if hb.size.x <= 0.0:
			continue
		if v.strike_inv > 0 and not bool(a.move.get("super", false)):
			continue   # RESET STRIKE: strike invincible (supers still hit)
		if bool(a.move.get("ground_only", false)) and v.airborne:
			continue
		var hu: Rect2 = v.hurtbox()
		if hu.size.x <= 0.0:
			continue
		var lb: Rect2 = v.limb_box()
		var target := Rect2()
		if hb.intersects(hu):
			target = hu
		elif lb.size.x > 0.0 and hb.intersects(lb):
			target = lb
		if target.size.x > 0.0:
			res.append([a, v, a.move, hb.intersection(target).get_center(), _counter_kind(v)])
	for r in res:
		var a = r[0]
		var v = r[1]
		a.move_hit = true
		var dir: int = a.facing
		if absf(v.pos.x - a.pos.x) >= 1.0:
			dir = 1 if v.pos.x > a.pos.x else -1
		_apply_attack(a, v, r[2], r[3], dir, false, r[4])


## "nc" (startup / active frames of an attack), "sc" (any recovery) or "" (no counter).
func _counter_kind(v) -> String:
	match v.state:
		"attack":
			if v.move.is_empty():
				return ""
			return "nc" if int(v.move_t) <= int(v.move["s"]) + int(v.move["a"]) else "sc"
		"land":
			return "sc" if v.recovery_land else ""
		"roll_caught":
			return "sc"
	return ""


func _apply_attack(a, v, m: Dictionary, center: Vector2, dir: int, from_proj: bool, counter: String = "?") -> void:
	if counter == "?":
		counter = _counter_kind(v)
	var lvl: String = m.get("lvl", "mid")
	var push: float = m["push"]
	super_hitter = a if bool(m.get("super", false)) else null
	# cross-up: a jump attack that connects while the jumper is already flying away from the opponent
	# (hit from behind) stops the jump's forward drift and halves the push, so they land close enough for a combo
	if not from_proj and a.airborne and a.state == "attack" and a.vel.x * dir < 0.0:
		a.vel.x *= CROSS_DRIFT
		push *= CROSS_PUSH
	if training and v == p2:
		tr.last_lvl = lvl
	# the later hits of a multi-hit super are guarded automatically once the first one was
	var guards: bool = v.can_block(lvl, dir) or (m.has("string") and v.state == "blockstun" and not v.frozen)
	if guards and v.is_just_guard():
		v.apply_just_guard(dir, int(m["bs"]), push)
		push *= Fighter.JG_PUSH   # the attacker's pushback in the corner shrinks too
		hitstop = maxi(hitstop, 10)
		sfx.play("just")
		_add_effect("just", center)
		counter_disp[v.idx] = {"k": "jg", "t": 60}
		_gain(a, 2.0)
		_gain(v, 4.0)
		_gain_sub(v, SUB_JUST)
	elif guards:
		v.apply_block(dir, int(m["bs"]), push, float(m.get("chip", 0.0)))
		hitstop = maxi(hitstop, 6)
		sfx.play("block")
		_add_effect("block", center)
		_gain(a, 2.0)
		_gain(v, 4.0)
		_gain_sub(v, SUB_GUARD)
		if v.hp <= 0.0 and not v.no_ko:
			v.apply_hit(dir, 0.0, 0, 0.0, true)
			hitstop = 40
	else:
		# training: the dummy can be set to always take (special) counters on the first hit
		if training and v == p2 and v.combo == 0:
			counter = tr.forced_counter(counter)
		var scaling := maxf(0.4, 1.0 - 0.1 * v.combo)
		var dmg: float = float(m["dmg"]) * float(a.data["power"]) * scaling
		if v.frozen:
			dmg *= TS_DMG
		if counter != "":
			dmg *= COUNTER_DMG
		# Combo assists (on hit only; block stun / block pushback are untouched):
		#  - grounded normals get LINK_LENIENCY extra hitstun frames -> one more frame to press a link late
		#  - the victim slides HIT_PUSH_SCALE as far, so links after mediums / heavies stay in range
		var hs: int = int(m["hs"])
		var hit_push := push * HIT_PUSH_SCALE
		if not from_proj and (a.move_name.begins_with("st_") or a.move_name.begins_with("cr_")):
			hs += LINK_LENIENCY
		if counter != "":
			hs += int(COUNTER_HS[counter])
		var kd := bool(m.get("kd", false))
		# air reset: normals (ground or jumping) that hit an airborne opponent don't knock down.
		# Specials / supers / fireballs / knockdown normals still do, and so does hitting a falling uppercut.
		var air_reset: bool = v.airborne and v.state != "juggle" and not kd and not from_proj \
			and (a._is_normal() or a.move_name.begins_with("j_") or a.move_name == "ov_mp") \
			and not (v.state == "attack" and (str(v.move_name).begins_with("upper") or v.move.has("upper")))
		v.apply_hit(dir, dmg, hs, hit_push, kd, air_reset)
		if m.has("blow") and v.state == "juggle":
			# RESET STRIKE: blown away, can't be juggled on the way down
			var bl: Array = m["blow"]
			v.vel = Vector2(dir * float(bl[0]), float(bl[1]))
			v.invuln = maxi(int(v.invuln), int(ceil(-2.0 * float(bl[1]) / Fighter.GRAVITY)) + 2)
			# the user stays in the follow-through so that after one forward dash they are slightly minus
			a.extra_r = int(m.get("hit_r", 0))
		# hard knockdown (no rise input): supers, and knockdown normals (sweep) landing as a special counter
		if kd and (bool(m.get("hard", false)) or (counter == "sc" and not from_proj and a._is_normal())):
			v.no_tech = true
		if training and v == p2:
			tr.on_hit(v.combo, dmg, scaling)
		var heavy := dmg >= 9.0
		hitstop = maxi(hitstop, int(m.get("stop", 8)) + (int(COUNTER_STOP[counter]) if counter != "" else 0))
		sfx.play("hit_h" if heavy else "hit_l")
		if counter != "":
			sfx.play("hit_h", 1.35 if counter == "nc" else 1.6)
			_gain(a, float(COUNTER_METER[counter]))
			counter_disp[a.idx] = {"k": counter, "t": 60}
			if heavy:
				shake = 5.0
		_add_effect("hit_big" if heavy else "hit", center)
		if heavy:
			shake = 5.0
		_gain(a, dmg * 1.3)
		_gain(v, dmg * 0.7)
		_gain_sub(v, SUB_HURT)
		stage.cheer(0.6 if heavy else 0.3)
		if v.combo >= 2:
			combo_disp[a.idx] = {"n": v.combo, "t": 70, "pop": 4}
		if v.hp <= 0.0 and not v.no_ko:
			hitstop = 40
			shake = 8.0
	# pushback goes to the attacker when the victim is cornered
	if not from_proj and not a.airborne:
		if (v.pos.x <= WALL + 3.0 and dir < 0) or (v.pos.x >= STAGE_W - WALL - 3.0 and dir > 0):
			a.pushback = -dir * push * 0.9
	super_hitter = null


func _update_projectiles() -> void:
	for pr in projectiles:
		if pr["owner"].frozen:
			continue   # stopped in time with its owner
		pr["x"] = float(pr["x"]) + float(pr["vx"])
		pr["t"] = int(pr["t"]) + 1
		var x: float = pr["x"]
		if x < cam.x - 30.0 or x > cam.x + VIS_W + 30.0:
			pr["dead"] = true
	# projectile clash
	for i in projectiles.size():
		for k in range(i + 1, projectiles.size()):
			var a: Dictionary = projectiles[i]
			var b: Dictionary = projectiles[k]
			if a["dead"] or b["dead"] or a["owner"] == b["owner"]:
				continue
			if absf(float(a["x"]) - float(b["x"])) < float(a["r"]) + float(b["r"]):
				if a["super"] and not b["super"]:
					b["dead"] = true
				elif b["super"] and not a["super"]:
					a["dead"] = true
				else:
					a["dead"] = true
					b["dead"] = true
				_add_effect("hit", Vector2((float(a["x"]) + float(b["x"])) * 0.5, float(a["y"])))
				sfx.play("block")
	# projectile vs fighter
	for pr in projectiles:
		if pr["dead"]:
			continue
		var owner = pr["owner"]
		if owner.frozen:
			continue
		var victim = p2 if owner == p1 else p1
		var hu: Rect2 = victim.hurtbox()
		if hu.size.x <= 0.0:
			continue
		if bool(pr.get("passed", false)):
			continue
		if victim.strike_inv > 0 and not bool(pr["super"]):
			pr["passed"] = true   # went through an invincible RESET STRIKE: it no longer hits that fighter
			continue
		var r: float = pr["r"]
		var rect := Rect2(float(pr["x"]) - r, float(pr["y"]) - r, r * 2.0, r * 2.0)
		if rect.intersects(hu):
			var dir := 1 if float(pr["vx"]) > 0.0 else -1
			_apply_attack(owner, victim, pr["m"], rect.intersection(hu).get_center(), dir, true)
			pr["dead"] = true
	var keep: Array = []
	for pr in projectiles:
		if pr["dead"]:
			pr["owner"].projectile_out = false
			var col: Color = pr["owner"].pal["fx"]
			_add_effect("burst", Vector2(float(pr["x"]), float(pr["y"])), col)
		else:
			keep.append(pr)
	projectiles = keep


func _check_round_end() -> void:
	match mode:
		"fight":
			var k1: bool = p1.hp <= 0.0
			var k2: bool = p2.hp <= 0.0
			if k1 or k2:
				mode = "ko"
				mode_t = 0
				if k1 and k2:
					round_winner = null
				else:
					round_winner = p2 if k1 else p1
				_announce("K.O.", 120, 5)
				sfx.play("ko")
				stage.cheer(3.0)
			elif timer == 0:
				mode = "ko"
				mode_t = 0
				# compared as a share of each fighter's own maximum
				var left1: float = p1.hp * (100.0 / p1.max_hp())
				var left2: float = p2.hp * (100.0 / p2.max_hp())
				if absf(left1 - left2) < 0.5:
					round_winner = null
				else:
					round_winner = p1 if left1 > left2 else p2
				_announce("TIME UP", 120)
		"ko":
			if mode_t > 170:
				var settled := true
				for f in fighters:
					if f.state in ["ko", "juggle", "attack", "air", "hitstun", "blockstun", "land", "air_reset"]:
						settled = false
				if settled or mode_t > 320:
					mode = "roundend"
					mode_t = 0
					if round_winner != null:
						round_winner.wins += 1
						round_winner.set_state("win")
						_announce("%s WINS" % str(round_winner.data["name"]), 110, 3)
					else:
						_announce("DRAW", 110)
		"roundend":
			if mode_t > 130:
				var need := Config.rounds_to_win()
				if p1.wins >= need or p2.wins >= need or round_num >= need * 2 + 1:
					mode = "matchend"
					mode_t = 0
					sfx.play("confirm")
					_rp_save()
				else:
					round_num += 1
					_start_round()


# ------------------------------------------------------------------ effects

func _add_effect(kind: String, p: Vector2, col: Color = Color.WHITE) -> void:
	# the seed comes from the game frame (not randi) so a frame played again after a rollback draws the same sparks
	effects.append({"k": kind, "p": p, "t": 0, "c": col, "seed": (match_f * 37 + effects.size() * 101 + kind.length() * 13) % 1000})


func _effect_life(kind: String) -> int:
	match kind:
		"hit":
			return 10
		"hit_big":
			return 14
		"block":
			return 10
		"dust":
			return 18
		"burst":
			return 12
		"ring":
			return 40
		"just":
			return 16
	return 10


func _update_effects() -> void:
	var keep: Array = []
	for e in effects:
		e["t"] = int(e["t"]) + 1
		if int(e["t"]) < _effect_life(e["k"]):
			keep.append(e)
	effects = keep


func _new_petal(anywhere: bool) -> Dictionary:
	return {"x": randf_range(0, W + 60), "y": randf_range(-10, H) if anywhere else randf_range(-20, -4),
		"vx": randf_range(-0.7, -0.25), "vy": randf_range(0.25, 0.6), "ph": randf() * TAU,
		"c": Color("ffc0d8") if randf() < 0.6 else Color("ff90b8")}


func _update_petals() -> void:
	for i in petals.size():
		var p: Dictionary = petals[i]
		p["ph"] = float(p["ph"]) + 0.05
		p["x"] = float(p["x"]) + float(p["vx"]) + sin(float(p["ph"])) * 0.3
		p["y"] = float(p["y"]) + float(p["vy"])
		if float(p["y"]) > H + 4 or float(p["x"]) < -6:
			petals[i] = _new_petal(false)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	_draw_scene()
	if kc.active:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		kc.draw(self, W, H, frame)


func _redraw_world() -> void:
	world.queue_redraw()
	fg.queue_redraw()


## TIME STOP (flash included): fighters / projectiles / effects go on `fg` above the grey filter, so only the background is grey.
func _split_fg() -> bool:
	return tstop > 0 and mode == "fight"


## World layer (the `world` node's draw signal): stage, fighters, projectiles and effects. During the RESET STRIKE
## slow motion `gray_rect` turns all of this grey; main's own _draw (the HUD) comes after it and keeps its colours.
## During TIME STOP the fighters, projectiles and effects are drawn by `_draw_fg` instead (above the filter).
func _draw_world() -> void:
	var cv: CanvasItem = world
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	world_shake = sh   # _draw_fg (drawn right after) uses the same shake
	var cx := _snap(cam.x)
	var cy := _snap(cam_y)
	stage.draw(cv, cx * Z - sh.x, -cy * Z + sh.y, frame)
	if mode in ["title", "options", "select", "stage", "replays"] or mode.begins_with("lan"):
		_draw_weather(cv, cx, cy)
		return
	if freeze > 0:
		cv.draw_rect(Rect2(0, 0, W, H), Color(0.0, 0.0, 0.05, 0.6))
	# world layer: zoomed so that point (x - cam, GROUND_Y + y) lands on the zoomed ground line
	cv.draw_set_transform(Vector2(sh.x, GROUND_SCREEN - cy * Z - Z * GROUND_Y + sh.y), 0.0, Vector2(Z, Z))
	for f in fighters:
		_draw_shadow(cv, f, cx, 0.0)
	if not _split_fg():
		_draw_battle(cv, cx)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_weather(cv, cx, cy)


## TIME STOP foreground (the `fg` node, above `gray_rect`): the same transform as _draw_world.
func _draw_fg() -> void:
	if not _split_fg():
		return
	var sh := world_shake
	var cy := _snap(cam_y)
	fg.draw_set_transform(Vector2(sh.x, GROUND_SCREEN - cy * Z - Z * GROUND_Y + sh.y), 0.0, Vector2(Z, Z))
	_draw_battle(fg, _snap(cam.x))
	fg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Fighters (with afterimages), projectiles, effects and the training hitboxes, in the zoomed world transform.
func _draw_battle(cv: CanvasItem, cx: float) -> void:
	for f in fighters:
		for g in f.ghosts:
			f.draw_ghost(cv, Vector2(_snap(float(g["x"]) - cx), _snap(GROUND_Y + float(g["y"]))), g)
	var order: Array = [p1, p2]
	if p1.state == "attack" and p2.state != "attack":
		order = [p2, p1]
	for f in order:
		var o := Vector2(_snap(f.pos.x - cx), _snap(GROUND_Y + f.pos.y))
		_draw_rise_wind(cv, f, o, false)
		f.draw(cv, o, frame)
		_draw_rise_wind(cv, f, o, true)
	_draw_projectiles(cv, cx, 0.0)
	_draw_effects(cv, cx, 0.0)
	if training and int(tr.settings["boxes"]) == 1:
		tr.draw_boxes(cv, fighters, projectiles, cx, GROUND_Y, 1.0 / (RS * Z))


func _draw_scene() -> void:
	if mode == "title":
		_draw_title()
		return
	if mode == "options":
		_draw_options()
		return
	if mode == "select":
		_draw_select()
		return
	if mode == "stage":
		_draw_stage_select()
		return
	if mode == "replays":
		_draw_replays()
		return
	if mode.begins_with("lan"):
		_draw_lan()
		return
	_draw_you_marks()
	_draw_hud()
	_draw_announce()
	if mode == "matchend":
		_draw_matchend()
	if training and not paused:
		tr.draw_hud(self, W, frame)
	if paused:
		if training and cmdlist.open:
			cmdlist.draw(self, W, H, p1.data, p2.data)
		elif training:
			tr.draw_menu(self, W, H, frame)
		else:
			_draw_pause()
	if demo and frame % 60 < 40:
		Loc.draw_centered(self, W * 0.5, 228, Loc.t("DEMO - PRESS ENTER"), 1, Color(1, 1, 1), OUTLINE)
	if rp_on:
		_draw_replay_hud()
	if net_on:
		_draw_net_hud()


## Round to the nearest screen pixel in the zoomed world (a quarter of a world unit).
func _snap(v: float) -> float:
	return roundf(v * RS * Z) / (RS * Z)


func _draw_shadow(cv: CanvasItem, f, cx: float, shy: float) -> void:
	var x := _snap(f.pos.x - cx)
	var y := GROUND_Y + shy
	var k := clampf(1.0 + f.pos.y / 120.0, 0.4, 1.0)
	var w := 32.0 * k
	if f.state == "down" or f.state == "ko_down":
		x -= 14.0 * f.facing
		w = 48.0
	for layer in 2:
		var rw := w * (1.0 - layer * 0.3) * 0.5
		var rh := 3.0 * (1.0 - layer * 0.3)
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(Vector2(x + cos(a) * rw, y + sin(a) * rh))
		cv.draw_colored_polygon(pts, Color(0.05, 0.0, 0.1, 0.22 * k))


func _draw_projectiles(cv: CanvasItem, cx: float, shy: float) -> void:
	for pr in projectiles:
		var s := Vector2(_snap(float(pr["x"]) - cx), _snap(GROUND_Y + float(pr["y"]) + shy))
		var o = pr["owner"]
		var c1: Color = o.pal["fx"]
		var c2: Color = o.pal["fx2"]
		var r: float = pr["r"]
		var dir := signf(float(pr["vx"]))
		var t: int = pr["t"]
		if not pr["super"] and o.data.get("ball", "") == "wind":
			_draw_wind_ball(cv, s, r, dir, t, c1, c2)
			continue
		for i in range(4, 0, -1):
			var tc := c1
			tc.a = 0.55 - i * 0.1
			cv.draw_circle(s - Vector2(dir * i * r * 0.8, 0), r * (1.0 - i * 0.15), tc)
		cv.draw_circle(s, r + 1.0, OUTLINE)
		cv.draw_circle(s, r + (1.0 if t % 4 < 2 else 0.0), c1)
		cv.draw_circle(s + Vector2(dir * r * 0.25, 0), r * 0.55, c2)
		for i in 4:
			var ang := float(t * 7 + i * 90) * 0.06
			var sp := s + Vector2(cos(ang), sin(ang)) * (r + 3.0)
			cv.draw_rect(Rect2(sp, Vector2(1, 1)), c2)


## REN's 236P: a ball of swirling wind. The bright rim is the size that hits. Behind it the wind drills through the
## air: a blade wound around the flight path like a corkscrew, turning with the ball and narrowing to a point.
func _draw_wind_ball(cv: CanvasItem, s: Vector2, r: float, dir: float, t: int, c1: Color, c2: Color) -> void:
	var length := minf(40.0, 4.0 + t * 5.0)   # grows out of the hand
	var spin := fposmod(t * 0.6, TAU)
	# half turns: the far side first (thin and dim), then the near side as sharp crescents over it
	for near in [false, true]:
		for i in 6:
			_draw_wind_blade(cv, s, r, dir, length, i * TAU + (0.0 if near else PI) - TAU + spin, near, c1, c2)
	# the air it has cut: straight streaks above and below
	for i in 2:
		var y := (i * 2 - 1) * r * 1.15
		var x := r * 0.6 + fposmod(t * 3.0 + i * 11.0, 16.0)
		if x + 12.0 < length:
			cv.draw_line(s + Vector2(-dir * x, y), s + Vector2(-dir * (x + 12.0), y * 0.9), Color(c2, 0.5), 0.8)
	cv.draw_circle(s, r + 1.2, OUTLINE)
	cv.draw_circle(s, r, c1.darkened(0.25))
	for i in 3:
		var arm := PackedVector2Array()
		for k in 9:
			var u := k / 8.0
			var ang := dir * (t * 0.42 + i * TAU / 3.0 + u * 2.9)
			arm.append(s + Vector2(cos(ang), sin(ang)) * r * (0.12 + u * 0.88))
		cv.draw_polyline(arm, c1.lightened(0.25), 2.6)
		cv.draw_polyline(arm, c2, 1.2)
	cv.draw_circle(s, r * 0.2, c2)


## Half a turn of the corkscrew, from winding angle `from` (0 = at the ball). Thick in the middle, pointed at the ends.
func _draw_wind_blade(cv: CanvasItem, s: Vector2, r: float, dir: float, length: float, from: float, near: bool, c1: Color, c2: Color) -> void:
	const TURNS := 4.0 * TAU
	var fade := clampf(1.2 - (from + PI * 0.5) / TURNS, 0.0, 1.0)
	for layer in (3 if near else 1):
		var cut: float = [0.0, 0.16, 0.32][layer]
		var pts := PackedVector2Array()
		for k in 10:
			var q := lerpf(cut, 1.0 - cut, k / 9.0)   # 0 -> 1 along this half turn
			var w := from + PI * q
			if w < 0.0 or w > TURNS:
				continue
			var u := w / TURNS
			# near side: top -> bottom, far side: bottom -> top, each a little further back
			var side := -cos(PI * q) * (1.0 if near else -1.0)
			var bulge := sin(PI * q) * (4.5 if near else -4.5) * lerpf(1.0, 0.45, u)   # seen at an angle: every turn is a loop
			pts.append(s + Vector2(-dir * (r * 0.7 + u * length - bulge), side * r * lerpf(1.5, 0.2, u)))
		if pts.size() < 2:
			continue
		if near:
			cv.draw_polyline(pts, Color(c1 if layer == 0 else c2, fade), [1.0, 1.5, 2.2][layer] * lerpf(0.6, 1.0, fade))
		else:
			cv.draw_polyline(pts, Color(c1, 0.6 * fade), 0.9)


const RISE_TURN := 16.0   # game frames of the turn: the "upper_*" steps of chars[0]["anims"]


## REN's 623P: the wind winds up around his body, from the feet to the raised fist. Called twice per fighter: the far
## half of every turn goes behind him, the near half in front. Comes only from move_t, so a rollback draws the same.
func _draw_rise_wind(cv: CanvasItem, f, o: Vector2, near: bool) -> void:
	if f.data.get("rise", "") != "wind" or f.state != "attack" or not (f.move_name in ["upper_l", "upper_m", "upper_h"]):
		return
	var t: int = f.move_t - int(f.move["s"])
	if t < 1:
		return
	const TURNS := 3.5
	var c1: Color = f.pal["fx"]
	var c2: Color = f.pal["fx2"]
	var top := minf(1.0, t / 6.0)                                        # climbs to the fist
	var low := clampf((t - int(f.move["a"])) / 12.0, 0.0, 1.0)            # then lets go of the feet first
	var fade := 1.0 - low
	if fade <= 0.0:
		return
	# it turns with his body: one full turn in RISE_TURN frames, the near side moving the way he faces
	var spin := -minf(t - 1, RISE_TURN) / RISE_TURN
	for i in range(-1, int(TURNS) + 2):
		var from := i + fposmod(spin, 1.0) + (0.0 if near else 0.5)
		for layer in (3 if near else 1):
			var cut: float = [0.0, 0.14, 0.3][layer]
			var pts := PackedVector2Array()
			for k in 13:
				var q := lerpf(cut, 1.0 - cut, k / 12.0)   # 0 -> 1 along this half turn
				var u := (from + q * 0.5) / TURNS           # 0 = feet, 1 = above the fist
				if u < low or u > top:
					continue
				var rad := lerpf(23.0, 7.0, u * u)
				var x := -cos(PI * q) * rad * (1.0 if near else -1.0)
				var sag := sin(PI * q) * rad * (0.3 if near else -0.3)   # seen a little from above: every turn is a loop
				pts.append(o + Vector2(f.facing * (1.0 + 9.0 * u + x), 2.0 - u * 90.0 + sag))
			if pts.size() < 2:
				continue
			if near:
				cv.draw_polyline(pts, Color(c1 if layer == 0 else c2, fade * 0.95), [1.2, 1.9, 2.8][layer])
			else:
				cv.draw_polyline(pts, Color(c1, 0.65 * fade), 1.2)


func _draw_effects(cv: CanvasItem, cx: float, shy: float) -> void:
	for e in effects:
		var p: Vector2 = e["p"]
		var s := Vector2(_snap(p.x - cx), _snap(GROUND_Y + p.y + shy))
		var t: int = e["t"]
		var kind: String = e["k"]
		match kind:
			"hit", "hit_big":
				var big := kind == "hit_big"
				var life := 14.0 if big else 10.0
				var prog := t / life
				var rad := (26.0 if big else 16.0) * sqrt(prog)
				if t < 3:
					cv.draw_circle(s, 8.0 if big else 5.0, Color.WHITE)
				var rot := float(e["seed"]) * 0.01
				var col := Color(1, 0.95, 0.5).lerp(Color(1, 0.35, 0.15), prog)
				for i in 8:
					var ang := rot + i * TAU / 8.0
					var d := Vector2(cos(ang), sin(ang))
					var r1 := rad * (1.0 if i % 2 == 0 else 0.6)
					cv.draw_line(s + d * rad * 0.35, s + d * r1, col, 1.5 if big else 1.0)
					cv.draw_line(s + d * rad * 0.35, s + d * r1 * 0.8, Color(1, 1, 0.9, 1.0 - prog), 0.5)
			"just":
				var fade := 1.0 - t / 16.0
				cv.draw_arc(s, 5.0 + t * 1.8, 0.0, TAU, 28, Color(1, 1, 1, fade), 2.0)
				cv.draw_arc(s, 3.0 + t * 1.1, 0.0, TAU, 24, Color(0.45, 1.0, 0.6, fade), 2.0)
				if t < 5:
					cv.draw_circle(s, 6.0 - t, Color.WHITE)
			"block":
				var r := 4.0 + t * 1.6
				var col := Color(0.5, 0.9, 1.0, 1.0 - t / 10.0)
				var pts := PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r),
					s + Vector2(-r, 0), s + Vector2(0, -r)])
				cv.draw_polyline(pts, col, 2.0)
				if t < 3:
					cv.draw_circle(s, 4.0, Color.WHITE)
			"dust":
				var a := 1.0 - t / 18.0
				for side in 2:
					var dx := (side * 2 - 1) * (4.0 + t * 1.2)
					cv.draw_circle((s + Vector2(dx, -2.0 - t * 0.3)).round(), maxf(1.0, 4.0 - t * 0.2), Color(0.85, 0.78, 0.7, a * 0.8))
			"gust", "gust_l":
				# the path of REN's open hand: from low behind, under, and up in front
				var d := 1.0 if kind == "gust" else -1.0
				var q := t / 10.0
				for i in 3:
					var rr := 25.0 + i * 3.5
					var arc := PackedVector2Array()
					for k in 10:
						var ang := lerpf(2.3 - q * 1.6, -0.15 - q * 0.5, k / 9.0)
						arc.append(s + Vector2(d * (6.0 + cos(ang) * rr), -47.0 + sin(ang) * rr * 0.75))
					cv.draw_polyline(arc, Color(0.8, 0.95, 1.0, (0.7 - i * 0.18) * (1.0 - q)), 1.6 - i * 0.4)
			"inhale", "inhale_l":
				# streaks of air drawn into the mouth
				var d := 1.0 if kind == "inhale" else -1.0
				for i in 5:
					var h := fmod(float(e["seed"]) * 0.37 + i * 23.0, 60.0) - 30.0
					var q := 1.0 - t / 10.0
					var a := s + Vector2(d * (14.0 + i * 12.0) * q, h * q)
					cv.draw_line(a, a + Vector2(d * 12.0 * q, h * 0.16 * q), Color(0.85, 0.97, 1.0, 0.75 * q), 1.0)
			"burst":
				var col: Color = e["c"]
				col.a = 1.0 - t / 12.0
				cv.draw_arc(s, 3.0 + t * 1.5, 0.0, TAU, 16, col, 2.0)
			"ring":
				var r := 6.0 + t * 3.0
				cv.draw_arc(s, r, 0.0, TAU, 32, Color(1, 1, 0.8, 1.0 - t / 40.0), 3.0)
				cv.draw_arc(s, r * 0.6, 0.0, TAU, 24, Color(1, 0.7, 0.3, 1.0 - t / 40.0), 2.0)


## In front of the fighters: the stage's own weather, or the falling petals.
func _draw_weather(cv: CanvasItem, cx: float, cy: float) -> void:
	if not stage.draw_front(cv, cx * Z, -cy * Z, frame):
		_draw_petals(cv)


func _draw_petals(cv: CanvasItem) -> void:
	for p in petals:
		var c: Color = p["c"]
		var x := _snap(float(p["x"]))
		var y := _snap(float(p["y"]))
		var wide := sin(float(p["ph"]) * 2.0) > 0.0
		cv.draw_rect(Rect2(x, y, 1.5 if wide else 1.0, 1.0 if wide else 1.5), c)
		cv.draw_rect(Rect2(x, y, 0.5, 0.5), c.lightened(0.4))


const YOU_COL := [Color(1, 0.42, 0.42), Color(0.42, 0.66, 1)]   # P1 / P2


## The side this player controls: 0 / 1, -1 = nobody (demo, replay), 2 = both sides are played here (VS 2P).
func _my_side() -> int:
	if rp_on or demo:
		return -1
	if net_on:
		return net.side
	if training:
		return 1 if int(tr.rec_state) > 0 else 0   # while recording, the player moves the dummy
	if ai[0] == null and ai[1] == null:
		return 2
	return 0 if ai[0] == null else (1 if ai[1] == null else -1)


## "YOU" and an arrow over my character's head (VS 2P: P1 and P2 over both). Looks only, drawn on the HUD layer.
## Shown until the fight starts, then it fades out over YOU_FADE frames.
const YOU_FADE := 60


func _draw_you_marks() -> void:
	var me := _my_side()
	var a := 1.0 if mode == "intro" else (1.0 - float(mode_t) / YOU_FADE if mode == "fight" else 0.0)
	if me < 0 or a <= 0.0 or freeze > 0:
		return
	var edge := Color(OUTLINE, a)
	for i in 2:
		if me != 2 and i != me:
			continue
		var f = fighters[i]
		if f.draw_pose.size() < 3:
			continue
		var head: Vector2 = f.draw_pose[2]
		var x := roundf((f.pos.x + head.x * f.facing - _snap(cam.x)) * Z)
		var y := roundf(GROUND_SCREEN + (f.pos.y + head.y - 14.0 - _snap(cam_y)) * Z)
		x = clampf(x, 14.0, W - 14.0)
		y = maxf(y, 52.0)   # below the life bars on a high jump
		var col := Color(YOU_COL[i], a)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 7, y - 7), Vector2(x + 7, y - 7), Vector2(x, y + 2)]), edge)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4.5, y - 6), Vector2(x + 4.5, y - 6), Vector2(x, y)]), col)
		Loc.draw_centered(self, x, y - 16, "YOU" if me != 2 else "P%d" % (i + 1), 1, col.lightened(0.35), edge)


func _draw_hud() -> void:
	var bw := 180.0
	_draw_bar(Vector2(16, 10), bw, p1, false)
	_draw_bar(Vector2(W - 16 - bw, 10), bw, p2, true)
	if tstop > 0 and freeze <= 0:
		# TIME STOP: remaining time under the round timer
		var k := float(tstop) / float(TS_FRAMES)
		Loc.draw_centered(self, W * 0.5, 40, "TIME STOP", 1, Color(0.7, 0.9, 1.0), OUTLINE)
		draw_rect(Rect2(W * 0.5 - 30, 50, 60, 4), OUTLINE)
		draw_rect(Rect2(W * 0.5 - 29, 51, 58 * k, 2), Color(0.6, 0.85, 1.0))
	var n1: String = p1.data["name"]
	var n2: String = p2.data["name"]
	Loc.draw_text(self, Vector2(16, 24), n1, 1, Color.WHITE, OUTLINE)
	Loc.draw_text(self, Vector2(W - 16 - Loc.text_width(n2), 24), n2, 1, Color.WHITE, OUTLINE)
	var t1 := "CPU" if ai[0] != null else "P1"
	var t2 := "CPU" if ai[1] != null else "P2"
	if training:
		t2 = "DUMMY"
	var me := _my_side()
	if me == 0:
		_draw_you_tag(16 + 4)
	elif me == 1:
		_draw_you_tag(W - 16 - 4 - Loc.text_width("YOU"))
	Loc.draw_text(self, Vector2(16 + Loc.text_width(n1) + 6, 24), t1, 1, Color(1, 0.5, 0.5), OUTLINE)
	Loc.draw_text(self, Vector2(W - 22 - Loc.text_width(n2) - Loc.text_width(t2), 24), t2, 1, Color(0.5, 0.7, 1), OUTLINE)
	for i in p1.wins:
		_draw_win_mark(Vector2(16 + bw - 8 - i * 10, 24))
	for i in p2.wins:
		_draw_win_mark(Vector2(W - 16 - bw + 3 + i * 10, 24))
	# timer
	draw_rect(Rect2(W / 2.0 - 17, 5, 34, 27), OUTLINE)
	draw_rect(Rect2(W / 2.0 - 16, 6, 32, 25), Color(0.2, 0.12, 0.28))
	var tcol := Color(1, 0.9, 0.4) if timer > 10 or timer < 0 or frame % 30 < 15 else Color(1, 0.3, 0.3)
	Loc.draw_centered(self, W / 2.0, 8, "--" if (training or timer < 0) else "%02d" % timer, 3, tcol, OUTLINE)
	# power meters
	# gauges fill from the screen-centre side outward. The power gauge has a divider at its middle
	# (1 stock) and a big circle at its outer end (2 stocks = MAX); the SUB gauge sits above its inner half.
	_draw_meter2(Vector2(GAUGE_X + GAUGE_W / 2.0, 242), p1, true)
	_draw_meter2(Vector2(W - GAUGE_X - GAUGE_W, 242), p2, false)
	_draw_meter(Vector2(GAUGE_X, 251), p1, true)
	_draw_meter(Vector2(W - GAUGE_X - GAUGE_W, 251), p2, false)
	_draw_combo_counters()


## "YOU" inside my life bar, at the screen-edge end. The outline keeps it readable on the full and the emptied bar.
func _draw_you_tag(x: float) -> void:
	Loc.draw_text(self, Vector2(x, 11), "YOU", 1, Color.WHITE, OUTLINE)


## Compact "N HIT COMBO" at the attacker's screen edge (VS and training).
## Shown from the 2nd hit, lingers a moment after the combo ends, then fades out.
func _draw_combo_counters() -> void:
	for i in 2:
		var c: Dictionary = combo_disp[i]
		var t: int = c["t"]
		if t <= 0 or int(c["n"]) < 2:
			continue
		var a := clampf(t / 20.0, 0.0, 1.0)
		var num := str(c["n"])
		var label := "HIT COMBO"
		var w := Loc.text_width(num, 2) + 4 + Loc.text_width(label, 1)
		var x := 12.0
		if i == 0 and training and int(tr.settings["history"]) == 1:
			x = 90.0   # keep clear of the input history panel
		if i == 1:
			x = W - 12.0 - w
		var y := 92.0
		if i == 1 and training:
			y = maxf(y, tr.right_panel_bottom() + 12.0)   # below the top-right damage panel
		var rows: Array = []
		for col in gold_rows:
			var cc: Color = col
			cc.a = a
			rows.append(cc)
		var ol := OUTLINE
		ol.a = a
		# a small bounce when the count goes up
		var bump := 1.0 if int(c.get("pop", 0)) > 0 else 0.0
		Loc.draw_text(self, Vector2(x, y - bump), num, 2, Color.WHITE, ol, rows)
		Loc.draw_text(self, Vector2(x + Loc.text_width(num, 2) + 4, y + 7), label, 1, Color(1, 1, 1, a), ol)
		c["pop"] = maxi(int(c.get("pop", 0)) - 1, 0)
	for i in 2:
		var cd: Dictionary = counter_disp[i]
		if int(cd["t"]) <= 0 or str(cd["k"]) == "":
			continue
		var a := clampf(int(cd["t"]) / 15.0, 0.0, 1.0)
		var k: String = cd["k"]
		var txt: String = COUNTER_TEXT[k]
		var col := Color(1, 0.85, 0.3, a)
		if k == "sc":
			col = Color(1, 0.35, 0.3, a) if frame % 8 < 5 else Color(1, 0.75, 0.3, a)
		elif k == "catch":
			col = Color(0.45, 0.85, 1.0, a)
		elif k == "jg":
			col = Color(0.55, 1.0, 0.6, a) if frame % 8 < 5 else Color(1, 1, 1, a)
		var w := Loc.text_width(txt, 1)
		var x := 12.0
		if i == 0 and training and int(tr.settings["history"]) == 1:
			x = 90.0
		if i == 1:
			x = W - 12.0 - w
		var ol := OUTLINE
		ol.a = a
		var cy := 80.0
		if i == 1 and training:
			cy = maxf(cy, tr.right_panel_bottom())
		Loc.draw_text(self, Vector2(x, cy), txt, 1, col, ol)


func _draw_bar(pos: Vector2, w: float, f, flip: bool) -> void:
	draw_rect(Rect2(pos - Vector2(2, 2), Vector2(w + 4, 13)), OUTLINE)
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, 11)), Color(0.45, 0.38, 0.55))
	draw_rect(Rect2(pos, Vector2(w, 9)), Color(0.16, 0.1, 0.18))
	var tw: float = roundf(w * f.hp_trail / f.max_hp())
	var hw: float = roundf(w * f.hp / f.max_hp())
	var col := Color(0.98, 0.85, 0.22)
	if f.hp < 25.0 and frame % 20 < 10:
		col = Color(1.0, 0.45, 0.25)
	# the bar stays anchored at the screen centre and drains from the screen edge inward
	var tx := pos.x + (0.0 if flip else w - tw)
	var hx := pos.x + (0.0 if flip else w - hw)
	draw_rect(Rect2(tx, pos.y, tw, 9), Color(0.85, 0.22, 0.22))
	draw_rect(Rect2(hx, pos.y, hw, 9), col)
	draw_rect(Rect2(hx, pos.y + 1, hw, 2), col.lightened(0.45))
	draw_rect(Rect2(hx, pos.y + 7, hw, 2), col.darkened(0.25))


func _draw_win_mark(p: Vector2) -> void:
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(8, 8)), OUTLINE)
	draw_rect(Rect2(p, Vector2(6, 6)), Color(1, 0.8, 0.2))
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 0.8))


const GAUGE_W := 110.0   # power gauge length (the SUB gauge is half of it)
const GAUGE_X := 27.0    # distance from the screen edge to the power gauge (room for the MAX circle)
const MAX_R := 10.5      # MAX circle radius


## Power gauge: 2 stocks. `inner_right` = the screen centre is to the right (player 1), so the gauge
## fills from its right end outward. Small circle at the middle = 1 stock, big circle at the outer end = MAX.
func _draw_meter(pos: Vector2, f, inner_right: bool) -> void:
	var w := GAUGE_W
	var h := 5.0
	var m: float = f.meter
	var stocks := int(floor(m / Fighter.METER_STOCK + 0.001))
	var full := m >= 100.0
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, h + 2)), OUTLINE)
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.12, 0.1, 0.2))
	var fw := roundf(w * m / 100.0)
	var ready := minf(fw, stocks * w / 2.0)
	var col := Color(0.25, 0.6, 1.0)
	if full:
		col = Color(0.5, 1.0, 1.0) if frame % 10 < 5 else Color(1, 1, 1)
	_fill_from_inner(pos, w, h, fw, Color(0.2, 0.42, 0.75), inner_right)
	_fill_from_inner(pos, w, h, ready, col if full else Color(0.35, 0.7, 1.0), inner_right)
	# divider between the two stocks
	draw_rect(Rect2(roundf(pos.x + w / 2.0) - 0.5, pos.y - 1, 1, h + 2), OUTLINE)   # same as the SUB dividers
	# MAX circle: just beyond the outer end, overlapping it, centred between the SUB and power gauges
	var outer_x: float = pos.x - 5.0 if inner_right else pos.x + w + 5.0
	_stock_circle(Vector2(outer_x, pos.y - 3.4), MAX_R, full, full, col)


func _stock_circle(c: Vector2, r: float, lit: bool, full: bool, full_col: Color) -> void:
	draw_circle(c, r + 0.8, OUTLINE)
	if lit:
		draw_circle(c, r, full_col if full else Color(1, 0.9, 0.35))
		draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.45))
	else:
		draw_circle(c, r, Color(0.2, 0.17, 0.3))


## SUB gauge (defensive gauge, 3 stocks), above the inner half of the power gauge.
func _draw_meter2(pos: Vector2, f, inner_right: bool) -> void:
	var w := GAUGE_W / 2.0
	var h := 5.0
	var m: float = f.meter2
	var full := m >= 100.0
	var stocks := int(floor(m / (100.0 / SUB_SEGMENTS) + 0.001))
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, h + 2)), OUTLINE)
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.1, 0.16, 0.12))
	var fw := roundf(w * m / 100.0)
	var seg := w / SUB_SEGMENTS
	var col := Color(0.55, 1.0, 0.5)
	if full:
		col = Color(0.6, 1.0, 0.55) if frame % 10 < 5 else Color(0.9, 1, 0.85)
	_fill_from_inner(pos, w, h, fw, Color(0.28, 0.6, 0.32), inner_right)
	_fill_from_inner(pos, w, h, minf(fw, stocks * seg), col, inner_right)
	for i in range(1, SUB_SEGMENTS):
		draw_rect(Rect2(roundf(pos.x + seg * i) - 0.5, pos.y - 1, 1, h + 2), OUTLINE)


## Filled part of a gauge, anchored at the end nearest the screen centre.
func _fill_from_inner(pos: Vector2, w: float, h: float, fw: float, col: Color, inner_right: bool) -> void:
	if fw <= 0.0:
		return
	var x := pos.x + w - fw if inner_right else pos.x
	draw_rect(Rect2(x, pos.y, fw, h), col)


func _draw_announce() -> void:
	if announce_t <= 0:
		return
	var s := announce_scale
	var tw := Loc.text_width(announce_text, s)
	var age := announce_total - announce_t
	var x := W / 2.0 - tw / 2.0
	if age < 8:
		x += (8 - age) * 40.0
	Loc.draw_text(self, Vector2(x, announce_y), announce_text, s, Color.WHITE, OUTLINE, gold_rows)


func _draw_matchend() -> void:
	var menu := not demo and not rp_on and not net_on and mode_t > END_MENU_T
	draw_rect(Rect2(0, 120, W, 106 if menu else 70), Color(0, 0, 0, 0.55))
	var winner = null
	if p1.wins > p2.wins:
		winner = p1
	elif p2.wins > p1.wins:
		winner = p2
	if winner == null:
		Loc.draw_centered(self, W / 2.0, 132, "DRAW GAME", 3, Color.WHITE, OUTLINE, gold_rows)
	else:
		var who := "CPU" if ai[winner.idx] != null else ("P1" if winner.idx == 0 else "P2")
		Loc.draw_centered(self, W / 2.0, 130, "%s WINS!" % str(winner.data["name"]), 3, Color.WHITE, OUTLINE, gold_rows)
		Loc.draw_centered(self, W / 2.0, 158, "%s IS THE CHAMPION" % who, 1, Color(1, 0.8, 0.9), OUTLINE)
	if menu:
		for i in END_ITEMS.size():
			var on := i == end_idx
			var label := Loc.t(END_ITEMS[i])
			if on:
				label = "> " + label + " <"
			Loc.draw_zoomed_centered(self, W / 2.0, 178 + i * 14, label, 1, Color(1, 0.9, 0.4) if on else Color(0.75, 0.75, 0.8), OUTLINE, Loc.zoom("end%d" % i, on, frame))


func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	Loc.draw_centered(self, W / 2.0, 100, Loc.t("PAUSE"), 4, Color.WHITE, OUTLINE, gold_rows)
	Loc.draw_centered(self, W / 2.0, 140, Loc.t("ESC: RESUME    BACKSPACE: TITLE    F3: KEY CONFIG"), 1, Color.WHITE, OUTLINE)


func _draw_title() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.1, 0.45))
	var bob := roundf(sin(frame * 0.05) * 2.0)
	Loc.draw_centered(self, W / 2.0, 30 + bob, "SIGRUN FIGHT", 6, Color.WHITE, OUTLINE, gold_rows)
	if menu_page in ["start", "home"]:
		Loc.draw_centered(self, W / 2.0, 88, Loc.t("- PIXEL FIGHTING ACTION -"), 1, Color(1, 0.7, 0.85), OUTLINE)
	else:
		Loc.draw_centered(self, W / 2.0, 88, "- " + Loc.t(MENU_HEAD[menu_page]) + " -", 1, Color(1, 0.7, 0.85), OUTLINE)
	if menu_page == "start":
		if frame % 60 < 42:
			Loc.draw_centered(self, W / 2.0, 140.0, "GAME START", 3, Color(1, 0.9, 0.3), OUTLINE)
		Loc.draw_centered(self, W / 2.0, 200, Loc.t("ENTER / × BUTTON: START    ALT+F4: QUIT"), 1, Color.WHITE, OUTLINE)
		return
	var items: Array = MENUS[menu_page]
	for i in items.size():
		var y := 112.0 + i * 19.0
		var on := i == menu_idx
		var soon: bool = items[i] in MENU_SOON
		var col := Color(1, 0.9, 0.3) if on else Color(0.75, 0.7, 0.85)
		if soon:
			col = Color(0.72, 0.68, 0.5) if on else Color(0.48, 0.45, 0.56)
		var label: String = Loc.t(items[i])
		var z := Loc.zoom("title/%s/%d" % [menu_page, i], on, frame)
		var tw := Loc.text_width(label, 2) * z
		Loc.draw_zoomed_centered(self, W / 2.0, y, label, 2, col, OUTLINE, z)
		if soon:
			Loc.draw_text(self, Vector2(W / 2.0 + tw / 2.0 + 10, y + 4), Loc.t("COMING SOON"), 1, Color(1, 0.95, 0.8), OUTLINE)
		if on and frame % 30 < 20:
			Loc.draw_text(self, Vector2(W / 2.0 - tw / 2.0 - 18, y), ">", 2, col, OUTLINE)
	var hint := "W/S: SELECT    J OR ENTER: START    ESC: BACK"
	Loc.draw_centered(self, W / 2.0, 200, Loc.t(hint), 1, Color.WHITE, OUTLINE)


func _draw_options() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.1, 0.55))
	Loc.draw_centered(self, W / 2.0, 24, Loc.t("OPTIONS"), 3, Color.WHITE, OUTLINE, gold_rows)
	for i in OPT_ROWS.size():
		var row: String = OPT_ROWS[i]
		var y := 50.0 + i * 18.0
		var on := i == opt_idx
		var col := Color(1, 0.9, 0.3) if on else Color(0.75, 0.7, 0.85)
		if on:
			draw_rect(Rect2(W / 2.0 - 175, y - 2, 350, 18), Color(0.35, 0.25, 0.55, 0.7))
		var v := _opt_value(row)
		var z := Loc.zoom("opt%d" % i, on, frame)
		if v == "":
			Loc.draw_zoomed_centered(self, W / 2.0, y, Loc.t(row), 2, col, OUTLINE, z)
			continue
		var txt := ("< " + v + " >") if on else v
		if row.ends_with("VOLUME"):
			z = Loc.fit(z, Loc.text_width(Loc.t(row), 2), 196)
		else:
			z = Loc.fit(z, Loc.text_width(Loc.t(row), 2) + Loc.text_width(txt, 2), 316)
		Loc.draw_zoomed(self, Vector2(W / 2.0 - 163, y), Loc.t(row), 2, col, OUTLINE, z)
		if row.ends_with("VOLUME"):
			# volume bar
			var n: int = Config.bgm_vol if row == "BGM VOLUME" else Config.se_vol
			for k in 10:
				var bx := W / 2.0 + 40 + k * 12.0
				draw_rect(Rect2(bx, y + 1, 9, 12), OUTLINE)
				draw_rect(Rect2(bx + 1, y + 2, 7, 10), col if k < n else Color(0.2, 0.16, 0.3))
			continue
		Loc.draw_zoomed(self, Vector2(W / 2.0 + 163 - Loc.text_width(txt, 2), y), txt, 2, col, OUTLINE, z, 1.0)
	Loc.draw_centered(self, W / 2.0, 232, Loc.t("W/S: SELECT   A/D: CHANGE   ESC: BACK"), 1, Color.WHITE, OUTLINE)


## The optional VS CPU settings, in the gap between the two character panels.
func _draw_select_settings() -> void:
	var cx := W / 2.0
	var locked: bool = sel_done[0]
	var rows := [[Loc.t("CPU LEVEL"), "< %d >" % Config.cpu_level if sel_row == 1 else str(Config.cpu_level)],
		[Loc.t("KEY CONFIG"), "F3"]]
	for r in 2:
		var y := 156.0 + r * 30.0
		var on: bool = sel_row == r + 1 and not locked
		var box := Rect2(cx - 40, y - 4, 80, 28)
		draw_rect(box.grow(1), Color(1, 0.85, 0.35) if on else Color(0.35, 0.3, 0.45))
		draw_rect(box, Color(0.22, 0.14, 0.32, 0.95) if on else Color(0.1, 0.06, 0.15, 0.9))
		var col := Color(1, 0.9, 0.35) if on else (Color(0.55, 0.52, 0.62) if locked else Color(0.85, 0.82, 0.95))
		var z := Loc.zoom("selset%d" % r, on, frame)
		Loc.draw_zoomed_centered(self, cx, y, rows[r][0], 1, col, OUTLINE, Loc.fit(z, Loc.text_width(rows[r][0]), 76))
		var vcol := col if r == 0 else Color(0.6, 0.6, 0.7)
		Loc.draw_zoomed_centered(self, cx, y + 12, rows[r][1], 1, vcol, OUTLINE, z)


## Character select layout (2026-12-20): the roster as slanted boxes in the middle of the screen,
## P1's character shown large at the bottom left, P2's (CPU / dummy) at the top right facing it.
const SEL_BOX := Vector2(56, 64)   # roster box size (before the slant)
const SEL_SLANT := -12.0           # horizontal shift of the top edge (negative = leans left)
const SEL_BOX_Y := 70.0            # top of the roster boxes
const SEL_BIG := 2.0               # scale of the large characters
const SEL_P1_FEET := Vector2(96, 250)
const SEL_P2_FEET := Vector2(384, 174)
const SEL_PANEL_P1 := Rect2(146, 151, 156, 59)   # colour / button step panel for P1 (above its name)
const SEL_PANEL_P2 := Rect2(316, 184, 156, 59)   # ... and for P2 (below its character)


func _sel_panel_bg(r: Rect2, side: int) -> void:
	draw_rect(r.grow(2), OUTLINE)
	draw_rect(r.grow(1), Color(1, 0.4, 0.4) if side == 0 else Color(0.4, 0.6, 1))
	draw_rect(r, Color(0.08, 0.05, 0.14, 0.92))


## Colour step: the nine colours as swatches (gi colour with the headband colour below);
## a colour the other player already took on the same character is crossed out.
func _draw_color_panel(side: int, r: Rect2) -> void:
	_sel_panel_bg(r, side)
	var cur := int(sel_col[side])
	Loc.draw_text(self, r.position + Vector2(6, 5), Loc.t("COLOR"), 1, Color(1, 0.85, 0.5), OUTLINE)
	var num := "%d / %d" % [cur + 1, COLORS]
	Loc.draw_text(self, Vector2(r.end.x - 6 - Loc.text_width(num), r.position.y + 5), num, 1, Color(0.8, 0.8, 0.88), OUTLINE)
	var pals: Array = chars[int(sel[side])]["pals"]
	var sw := 14.0
	var x0 := r.position.x + (r.size.x - (COLORS * (sw + 2) - 2)) / 2.0
	var y := r.position.y + 24
	for k in COLORS:
		var pal: Dictionary = pals[k]
		var b := Rect2(x0 + k * (sw + 2), y, sw, sw + 6)
		var taken := _sel_col_taken(side, k)
		draw_rect(b.grow(1), OUTLINE)
		draw_rect(Rect2(b.position, Vector2(sw, sw)), pal["gi"])
		draw_rect(Rect2(b.position + Vector2(0, sw), Vector2(sw, 6)), pal["band"])
		draw_rect(Rect2(b.position + Vector2(0, sw - 3), Vector2(sw, 3)), pal["gi_dark"])
		if taken:
			draw_rect(b, Color(0, 0, 0, 0.55))
			draw_line(b.position, b.end, Color(1, 0.35, 0.35), 1.5)
			draw_line(Vector2(b.end.x, b.position.y), Vector2(b.position.x, b.end.y), Color(1, 0.35, 0.35), 1.5)
		if k == cur:
			var blink := Color.WHITE if frame % 20 < 14 else Color(1, 0.9, 0.3)
			draw_rect(b.grow(2), blink, false, 1.5)
			var tx := b.get_center().x
			draw_colored_polygon(PackedVector2Array([Vector2(tx - 3, b.end.y + 4), Vector2(tx + 3, b.end.y + 4), Vector2(tx, b.end.y + 1)]), blink)


## Button step: the player's attack buttons (keyboard keys, plus the pad buttons when a pad is
## in use), then OK / BUTTON SETTINGS (opens the key config for this player).
func _draw_button_panel(side: int, r: Rect2) -> void:
	_sel_panel_bg(r, side)
	Loc.draw_text(self, r.position + Vector2(6, 4), Loc.t("BUTTONS"), 1, Color(1, 0.85, 0.5), OUTLINE)
	var keys: Dictionary = Config.keys[side]
	var use_pad := Config.pad_device(side) >= 0
	var names := ["LP", "MP", "HP", "LK", "MK", "HK"]
	for k in 6:
		var act: String = Config.ATTACKS[k]
		var codes: Array = keys.get(act, [])
		var v := Config.key_name(int(codes[0])) if codes.size() > 0 else "-"
		if use_pad:
			v += "/" + Config.pad_name(int(Config.pad[side].get(act, -1)))
		var cx := r.position.x + 6 + (k % 3) * 50.0
		var cy := r.position.y + 15 + (k / 3) * 9.0
		Loc.draw_text(self, Vector2(cx, cy), names[k], 1, Color(1, 0.55, 0.45) if k < 3 else Color(0.5, 0.75, 1.0), OUTLINE)
		Loc.draw_text(self, Vector2(cx + 17, cy), v, 1, Color.WHITE, OUTLINE)
	var opts := [Loc.t("OK"), Loc.t("BUTTON SETTINGS")]
	for k in 2:
		var on := int(sel_btn[side]) == k
		var y := r.position.y + 35 + k * 11.0
		if on:
			draw_rect(Rect2(r.position.x + 4, y - 2, r.size.x - 8, 11), Color(0.35, 0.25, 0.55, 0.9))
		var col := Color(1, 0.9, 0.3) if on else Color(0.8, 0.78, 0.9)
		Loc.draw_zoomed(self, Vector2(r.position.x + 16, y), opts[k], 1, col, OUTLINE, Loc.zoom("btn%d/%d" % [side, k], on, frame))
		if on and frame % 30 < 20:
			Loc.draw_text(self, Vector2(r.position.x + 8, y), ">", 1, col, OUTLINE)


## Parallelogram with its bottom edge on the given rect's bottom edge, top edge shifted by slant (+ right, - left).
func _slant_poly(r: Rect2, slant: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x + slant, r.position.y), Vector2(r.end.x + slant, r.position.y),
		Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])


func _draw_slant(r: Rect2, slant: float, fill: Color, border: Color = Color(0, 0, 0, 0), bw: float = 1.0) -> void:
	draw_colored_polygon(_slant_poly(r, slant), fill)
	if border.a > 0.0:
		var pts := _slant_poly(r, slant)
		pts.append(pts[0])
		draw_polyline(pts, border, bw)


## Face for the roster box: the head of the standing picture used in the match, enlarged and cut to the slanted box.
## FACE_VIEW = screen dots per picture dot, and the box centre measured from the head joint (in picture dots).
const FACE_VIEW := {"": [4, 2.0, 5.0], "PAMUO": [4, 6.0, -2.0]}
var face_tex: Dictionary = {}


func _face(c: int) -> Texture2D:
	var id: String = chars[c]["name"]
	if face_tex.has(id):
		return face_tex[id]
	face_tex[id] = null
	var sh: Dictionary = Sprites.sheet(id)
	if sh.is_empty() or not sh["by"].has("idle"):
		return null
	var idx: int = (sh["by"]["idle"]["loop"] + sh["by"]["idle"]["still"])[0]
	var fr: Dictionary = sh["frames"][idx]
	var pal: Dictionary = chars[c]["pals"][0]
	var v: Array = FACE_VIEW.get(id, FACE_VIEW[""])
	var s: int = v[0]
	var src: Image = Sprites.texture(id, sh, idx, pal).get_image()
	src.resize(src.get_width() * s, src.get_height() * s, Image.INTERPOLATE_NEAREST)
	var size := Vector2i(int((SEL_BOX.x + absf(SEL_SLANT)) * RS), int(SEL_BOX.y * RS))
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var back: Color = (pal["gi_dark"] as Color).lerp(Color(0.10, 0.06, 0.16), 0.55)
	for y in size.y:
		img.fill_rect(Rect2i(0, y, size.x, 1), back.lightened(0.22 * (1.0 - float(y) / size.y)))
	var head: Vector2 = ((fr["j"][2] as Vector2) - (fr["off"] as Vector2)) * float(sh["scale"]) + Vector2(v[1], v[2])
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), size / 2 - Vector2i(head.round()) * s)
	for y in size.y:
		var x := int(absf(SEL_SLANT) * RS * y / size.y)
		img.fill_rect(Rect2i(0, y, x, 1), Color(0, 0, 0, 0))
		img.fill_rect(Rect2i(x + int(SEL_BOX.x * RS), y, size.x, 1), Color(0, 0, 0, 0))
	face_tex[id] = ImageTexture.create_from_image(img)
	return face_tex[id]


## Large fighter for one side, rebuilt when the chosen character (or its colour) changes.
var sel_big: Array = [null, null]
var sel_big_key: Array = ["", ""]


func _sel_fighter(side: int):
	var c := int(sel[side])
	var col := clampi(int(sel_col[side]), 0, COLORS - 1)
	var key := "%d_%d" % [c, col]
	if sel_big[side] == null or sel_big_key[side] != key:
		var f = Fighter.new()
		f.setup(side, chars[c], chars[c]["pals"][col])
		f.reset_round(0.0, 1 if side == 0 else -1)
		if sel_big[side] != null:
			f.anim_t = sel_big[side].anim_t
		sel_big[side] = f
		sel_big_key[side] = key
	return sel_big[side]


func _stage_label(i: int) -> String:
	return Loc.t(STAGE_NAMES[i] if i < STAGE_NAMES.size() else "RANDOM")


## The stage fills the screen; the choices are slanted tabs along the bottom, like the character boxes.
func _draw_stage_select() -> void:
	draw_rect(Rect2(0, 0, W, 34), Color(0.04, 0.02, 0.08, 0.6))
	Loc.draw_centered(self, W / 2.0, 10, Loc.t("SELECT THE STAGE"), 2, Color.WHITE, OUTLINE, gold_rows)
	Loc.draw_centered(self, W / 2.0, 58, _stage_label(stage_cur), 3, Color.WHITE, OUTLINE)
	draw_rect(Rect2(0, 212, W, H - 212), Color(0.04, 0.02, 0.08, 0.6))
	var n := STAGE_NAMES.size() + 1
	for i in n:
		var on := i == stage_cur
		var r := Rect2(W / 2.0 - n * 54.0 + i * 108.0 + 6.0, 220, 100, 24)
		_draw_slant(r.grow(2), -8.0, OUTLINE)
		_draw_slant(r, -8.0, Color(0.32, 0.2, 0.46, 0.95) if on else Color(0.12, 0.07, 0.18, 0.92),
			Color(1, 0.85, 0.35) if on else Color(0.35, 0.3, 0.45), 2.0 if on else 1.0)
		Loc.draw_zoomed_centered(self, r.get_center().x - 4.0, 229, _stage_label(i), 1, Color(1, 0.9, 0.35) if on else Color(0.75, 0.72, 0.85), OUTLINE,
			Loc.fit(Loc.zoom("stage%d" % i, on, frame), Loc.text_width(_stage_label(i)), 90))
	Loc.draw_centered(self, W / 2.0, 257, Loc.t("A/D: CHOOSE   J: OK   ESC: BACK"), 1, Color.WHITE, OUTLINE)


func _draw_fighter_at(f, feet: Vector2, sc: float) -> void:
	f.px = 1.0 / (RS * sc)
	draw_set_transform(feet, 0.0, Vector2(sc, sc))
	f.draw(self, Vector2.ZERO, frame)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_select() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.02, 0.08, 0.6))
	var title := "SELECT YOUR FIGHTER"
	if training:
		title = "SELECT THE DUMMY" if sel_done[0] else "TRAINING: SELECT YOUR FIGHTER"
	var show2: bool = not vs_cpu or sel_done[1] or (training and sel_done[0])
	# side bands behind the large characters
	_draw_slant(Rect2(0, 150, 230, 112), -40.0, Color(0.9, 0.25, 0.25, 0.16))
	_draw_slant(Rect2(290, 54, 230, 112), -40.0, Color(0.25, 0.45, 0.95, 0.16))
	# large characters
	for side in 2:
		if side == 1 and not show2:
			Loc.draw_centered(self, SEL_P2_FEET.x, SEL_P2_FEET.y - 80, "?", 5, Color(0.6, 0.65, 0.85, 0.8), OUTLINE)
			continue
		var f = _sel_fighter(side)
		f.state = "win" if sel_done[side] else "idle"
		_draw_fighter_at(f, SEL_P1_FEET if side == 0 else SEL_P2_FEET, SEL_BIG)
	# names: P1 to the right of its character, P2 to the left of its character
	var c1: Dictionary = chars[int(sel[0])]
	Loc.draw_text(self, Vector2(SEL_P1_FEET.x + 52, 214), c1["name"], 2, Color.WHITE, OUTLINE)
	Loc.draw_text(self, Vector2(SEL_P1_FEET.x + 52, 232), Loc.t("STYLE: %s") % Loc.t(str(c1["style"])), 1, Color(1, 0.85, 0.5), OUTLINE)
	if show2:
		var c2: Dictionary = chars[int(sel[1])]
		var nx := SEL_P2_FEET.x - 52
		Loc.draw_text(self, Vector2(nx - Loc.text_width(c2["name"], 2), 40), c2["name"], 2, Color.WHITE, OUTLINE)
		var st := Loc.t("STYLE: %s") % Loc.t(str(c2["style"]))
		Loc.draw_text(self, Vector2(nx - Loc.text_width(st), 58), st, 1, Color(1, 0.85, 0.5), OUTLINE)
	Loc.draw_centered(self, W / 2.0, 10, Loc.t(title), 2, Color.WHITE, OUTLINE, gold_rows)
	# roster
	var n := chars.size()
	var gap := 8.0
	var total := n * SEL_BOX.x + (n - 1) * gap + absf(SEL_SLANT)
	var x0 := W / 2.0 - total / 2.0 - minf(SEL_SLANT, 0.0)
	for i in n:
		var r := Rect2(x0 + i * (SEL_BOX.x + gap), SEL_BOX_Y, SEL_BOX.x, SEL_BOX.y)
		var on1: bool = int(sel[0]) == i
		var on2: bool = int(sel[1]) == i and show2
		var border := Color(0.35, 0.3, 0.45)
		if on1 and on2:
			border = Color(1, 0.4, 0.4) if frame % 20 < 10 else Color(0.4, 0.6, 1)
		elif on1:
			border = Color(1, 0.4, 0.4)
		elif on2:
			border = Color(0.4, 0.6, 1)
		_draw_slant(r.grow(2), SEL_SLANT, OUTLINE)
		var bw := 2.0 if (on1 or on2) else 1.0
		var pic := _face(i)
		if pic != null:
			draw_texture_rect(pic, Rect2(r.position + Vector2(SEL_SLANT, 0), pic.get_size() / RS), false, Color.WHITE if (on1 or on2) else Color(0.62, 0.6, 0.68))
			_draw_slant(r, SEL_SLANT, Color(0, 0, 0, 0), border, bw)
		else:
			# no pixel art for this character: the whole figure, small
			_draw_slant(r, SEL_SLANT, Color(0.12, 0.07, 0.18, 0.92), border, bw)
			var pf = previews[i]
			pf.state = "idle"
			_draw_fighter_at(pf, Vector2(r.get_center().x + SEL_SLANT / 2.0, r.end.y - 3), 0.75)
		Loc.draw_zoomed_centered(self, r.get_center().x + SEL_SLANT / 2.0, r.end.y + 4, chars[i]["name"], 1, Color.WHITE if (on1 or on2) else Color(0.7, 0.68, 0.78), OUTLINE,
			Loc.zoom("roster%d" % i, on1 or on2, frame))
		if on1 and (frame % 30 < 22 or sel_done[0]):
			Loc.draw_text(self, Vector2(r.position.x + SEL_SLANT + 3, r.position.y + 2), "P1", 1, Color(1, 0.5, 0.5), OUTLINE)
		if on2:
			var tag := "CPU" if vs_cpu else "P2"
			if training:
				tag = Loc.t("DUMMY")
			Loc.draw_text(self, Vector2(r.end.x + SEL_SLANT + 4 - Loc.text_width(tag), r.position.y + 2), tag, 1, Color(0.5, 0.7, 1), OUTLINE)
	# colour / button steps, next to each player's character
	for side in 2:
		if side == 1 and not show2:
			continue
		if sel_done[side] or (side == 1 and vs_cpu and not training):
			continue
		var pr := SEL_PANEL_P1 if side == 0 else SEL_PANEL_P2
		match int(sel_step[side]):
			1:
				_draw_color_panel(side, pr)
			2:
				_draw_button_panel(side, pr)
	var cpu_opts: bool = vs_cpu and not training
	if cpu_opts and int(sel_step[0]) == 0 and not sel_done[0]:
		_draw_select_settings()
	var hint := "A/D: CHOOSE   J: OK   ESC: BACK   F3: KEYS" if vs_cpu else "P1: A/D + J     P2: ARROWS + NUM1     ESC: BACK   F3: KEYS"
	if cpu_opts:
		hint = "A/D: CHOOSE   J: OK   S: CPU LEVEL / KEYS   ESC: BACK"
		if sel_row == 1:
			hint = "A/D: CPU LEVEL   W: BACK TO FIGHTERS   S: KEYS"
		elif sel_row == 2:
			hint = "J: OPEN KEY CONFIG   W: BACK"
	if vs_cpu or training:
		var who := 1 if (training and sel_done[0]) else 0
		if not sel_done[who]:
			if int(sel_step[who]) == 1:
				hint = "A/D: COLOR   J: OK   ESC: BACK"
			elif int(sel_step[who]) == 2:
				hint = "W/S: CHOOSE   J: OK   ESC: BACK"
	Loc.draw_centered(self, W / 2.0, 259, Loc.t(hint), 1, Color.WHITE, OUTLINE)
