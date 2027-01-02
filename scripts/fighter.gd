extends RefCounted
## One fighter: state machine, move data, hit/hurt boxes and pixel drawing.

const Poses = preload("res://scripts/poses.gd")
const Config = preload("res://scripts/config.gd")
const Sprites = preload("res://scripts/sprites.gd")

const GRAVITY := 0.42
const JUMP_VY := -7.6
const JUMP_VX := 2.8
const OUTLINE := Color(0.1, 0.06, 0.13)

const MAX_HP := 100.0
const BUTTONS := ["hp", "mp", "lp", "hk", "mk", "lk"]   # strongest first (wins when pressed together)

## Frame data modelled on the Street Fighter shotos (Ryu in USF4 / SFV / SF6, median of the three).
## s = frames between the button press (move frame 0) and the first active frame, so SF-style startup = s + 2
## (the press frame counts as frame 1), a = active frames, r = recovery frames, SF-style total = s + a + r + 1
## hs / bs are chosen so that advantage on hit = hs - (a - 1 + r) and on block = bs - (a - 1 + r)
## box = hitbox [x, y, w, h] relative to feet, facing right
## dmg (HP 100 = full bar) / hs (hitstun) / bs (blockstun) / push / lvl / stop (hitstop)
## lvl (as in Street Fighter): "mid" = 上段, blocked standing or crouching; "high" = 中段 (overhead), must be
## blocked standing; "low" = 下段, must be blocked crouching.
## Every grounded normal (st_* / cr_*) can be cancelled into a special move on hit or block.
## Light = fast & safe & weak, Heavy = slow & punishable & strong, Medium = in between.
const MOVES := {
	# --- standing punches
	"st_lp": {"s": 2, "a": 3, "r": 7, "p1": "lp1", "p2": "lp2", "box": [10, -61, 20, 9],
		"dmg": 3, "hs": 13, "bs": 11, "push": 2.5, "lvl": "mid", "stop": 6},
	"st_mp": {"s": 3, "a": 4, "r": 11, "p1": "mp1", "p2": "mp2", "box": [12, -61, 24, 10],
		"dmg": 6, "hs": 20, "bs": 13, "push": 3.5, "lvl": "mid", "stop": 8},
	"st_hp": {"s": 6, "a": 3, "r": 18, "p1": "hp1", "p2": "hp2", "box": [14, -62, 28, 12],
		"dmg": 9, "hs": 24, "bs": 19, "push": 5.0, "lvl": "mid", "stop": 11},
	# --- standing kicks
	"st_lk": {"s": 3, "a": 3, "r": 11, "p1": "lk1", "p2": "lk2", "box": [12, -29, 23, 11],
		"dmg": 3, "hs": 15, "bs": 11, "push": 2.5, "lvl": "mid", "stop": 6},
	"st_mk": {"s": 6, "a": 3, "r": 17, "p1": "hk1", "p2": "mk2", "box": [14, -45, 27, 12],
		"dmg": 6, "hs": 21, "bs": 15, "push": 3.5, "lvl": "mid", "stop": 8},
	"st_hk": {"s": 8, "a": 4, "r": 20, "p1": "hk1", "p2": "hk2", "box": [14, -57, 32, 15],
		"dmg": 10, "hs": 27, "bs": 22, "push": 5.5, "lvl": "mid", "stop": 11},
	# --- overhead (6+MP): slow enough to react to, beats crouching guard, cannot be cancelled into specials
	"ov_mp": {"s": 18, "a": 3, "r": 17, "p1": "ov1", "p2": "ov2", "p3": "ov3", "box": [12, -62, 25, 34],
		"dmg": 6, "hs": 24, "bs": 15, "push": 3.0, "lvl": "high", "stop": 9},
	# --- crouching punches
	"cr_lp": {"s": 2, "a": 2, "r": 7, "p1": "crouch", "p2": "clp2", "box": [12, -42, 19, 9],
		"dmg": 3, "hs": 12, "bs": 10, "push": 2.5, "lvl": "mid", "stop": 6, "crouch": true},
	"cr_mp": {"s": 4, "a": 4, "r": 12, "p1": "crouch", "p2": "cmp2", "box": [14, -44, 24, 10],
		"dmg": 6, "hs": 20, "bs": 17, "push": 3.5, "lvl": "mid", "stop": 8, "crouch": true},
	"cr_hp": {"s": 4, "a": 6, "r": 24, "p1": "crouch", "p2": "chp2", "box": [2, -84, 24, 36],
		"dmg": 9, "hs": 22, "bs": 19, "push": 4.0, "lvl": "mid", "stop": 11, "crouch": true},
	# --- crouching kicks (all must be blocked low)
	"cr_lk": {"s": 2, "a": 2, "r": 9, "p1": "crouch", "p2": "clk2", "box": [12, -10, 22, 10],
		"dmg": 2.5, "hs": 12, "bs": 9, "push": 2.5, "lvl": "low", "stop": 6, "crouch": true},
	"cr_mk": {"s": 4, "a": 3, "r": 13, "p1": "chk1", "p2": "cmk2", "box": [12, -10, 29, 10],
		"dmg": 5.5, "hs": 16, "bs": 13, "push": 3.0, "lvl": "low", "stop": 8, "crouch": true},
	"cr_hk": {"s": 5, "a": 3, "r": 23, "p1": "chk1", "p2": "chk2", "box": [10, -12, 36, 12],
		"dmg": 9, "hs": 20, "bs": 13, "push": 3.0, "lvl": "low", "stop": 10, "kd": true, "crouch": true},
	# --- jumping attacks (must be blocked standing)
	"j_lp": {"s": 2, "a": 7, "r": 0, "p1": "jlp", "p2": "jlp", "box": [10, -54, 18, 10],
		"dmg": 4, "hs": 14, "bs": 10, "push": 2.0, "lvl": "high", "stop": 6, "air": true},
	"j_mp": {"s": 5, "a": 5, "r": 0, "p1": "jump", "p2": "jmp", "box": [10, -52, 22, 12],
		"dmg": 6, "hs": 17, "bs": 12, "push": 2.5, "lvl": "high", "stop": 8, "air": true},
	"j_hp": {"s": 5, "a": 5, "r": 0, "p1": "jump", "p2": "jhp", "box": [8, -46, 26, 16],
		"dmg": 8.5, "hs": 20, "bs": 14, "push": 3.0, "lvl": "high", "stop": 10, "air": true},
	"j_lk": {"s": 2, "a": 8, "r": 0, "p1": "jump", "p2": "jlk", "box": [6, -36, 22, 14],
		"dmg": 4, "hs": 14, "bs": 10, "push": 2.0, "lvl": "high", "stop": 6, "air": true},
	# j.MK crosses up: the hitbox also covers the hip / back of the body, so it hits an opponent it has just
	# passed over (who must then guard the other way)
	"j_mk": {"s": 4, "a": 6, "r": 0, "p1": "jump", "p2": "jmk", "box": [-18, -36, 53, 14], "cross": true,
		"dmg": 6, "hs": 17, "bs": 12, "push": 2.5, "lvl": "high", "stop": 8, "air": true},
	# j.HK is a flying kick (knee up, then the leg thrust out while the other is tucked under): the longest jump
	# attack, but the box starts well in front of the body (past any hurtbox), so it never crosses up.
	# anim = [last move_t, pose] steps (drawing only).
	"j_hk": {"s": 7, "a": 7, "r": 0, "p1": "jhk1", "p2": "jhk", "box": [16, -42, 30, 26],
		"anim": [[1, "jhk1"], [3, "jhk2"], [5, "jhk3"], [7, "jhk4"], [14, "jhk"], [17, "jhk5"], [99, "jhk6"]],
		"dmg": 8.5, "hs": 20, "bs": 14, "push": 3.0, "lvl": "high", "stop": 10, "air": true},
	# --- specials (punch strength changes speed / height / damage)
	"fireball": {"s": 12, "a": 2, "r": 31, "p1": "fb1", "p2": "fb2", "p3": "fb2"},
	# uppercut hitbox reaches well forward and low so it combos from light / medium normals
	"upper_l": {"s": 1, "a": 10, "r": 0, "p1": "crouch", "p2": "up2", "box": [4, -82, 34, 66],
		"dmg": 10, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 10, "kd": true, "inv": 5, "chip": 1.0},
	"upper_m": {"s": 2, "a": 12, "r": 0, "p1": "crouch", "p2": "up2", "box": [4, -84, 36, 68],
		"dmg": 12, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 11, "kd": true, "inv": 7, "chip": 1.0},
	"upper_h": {"s": 3, "a": 14, "r": 0, "p1": "crouch", "p2": "up2", "box": [4, -86, 38, 70],
		"dmg": 14, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 12, "kd": true, "inv": 9, "chip": 1.5},
	"super": {"s": 2, "a": 2, "r": 61, "p1": "fb1", "p2": "fb2", "p3": "fb2", "inv": 8},
	# level 1 super (236236K, 1 stock): a powered-up invincible uppercut (temporary design)
	"upper_s": {"s": 1, "a": 16, "r": 0, "p1": "crouch", "p2": "up2", "box": [4, -90, 40, 76],
		"dmg": 20, "hs": 30, "bs": 16, "push": 2.0, "lvl": "mid", "stop": 14, "kd": true, "hard": true, "inv": 14, "chip": 3.0, "super": true},
	# --- RESET STRIKE (SUB gauge, 1 stock; HP+HK in block stun or right after getting up): a crouching pull-back
	# then an elbow / palm blow. No damage. Startup 3F, strike invincible to the end of its active frames
	# (throws and supers still beat it). Hits grounded opponents only. Block: -6 (one more than the 5F throw).
	# Hit: blows them away into a hard knockdown, timed so that after one forward dash the user is slightly minus.
	# TIME STOP (SUB x3): a short pose; main freezes the opponent (see main.TS_FRAMES). No hitbox.
	"tstop": {"s": 2, "a": 1, "r": 8, "p1": "fb1", "p2": "fb2", "p3": "fb2"},
	"sub_rev": {"s": 1, "a": 3, "r": 18, "p1": "sr1", "p2": "sr2", "p3": "sr3", "box": [10, -62, 44, 30],
		"dmg": 0, "hs": 20, "bs": 14, "push": 3.5, "lvl": "mid", "stop": 12, "kd": true, "hard": true,
		"blow": [2.3, -4.6], "hit_r": 36, "ground_only": true},
	# --- throw (LP+LK): no hitbox, main checks THROW_RANGE during the active frames
	"throw": {"s": 3, "a": 3, "r": 20, "p1": "grab1", "p2": "grab2", "p3": "grab_miss"},
}

## Throws: LP+LK close to a grounded opponent. Beats blocking, loses to attacks, can be teched.
const THROW_RANGE := 48.0     # max distance (thrower's feet to victim's feet) in front of the thrower
const THROW_DMG := 12.0
const THROW_HOLD_X := 20.0    # where the victim is held
const THROW_RELEASE := 16     # frame of the toss (damage)
const THROW_TOTAL := 30       # thrower's total animation
const TECH_WINDOW := 7        # frames after being grabbed in which LP+LK breaks the throw

## Accepted uppercut inputs (direction runs, neutral ignored)
const UPPER_MOTIONS := [[6, 2, 3], [6, 3, 6], [6, 3, 2, 3, 6], [6, 3, 2, 3]]

## Forward dash (66) and backstep (44)
const DASH_GAP := 8           # max neutral frames between the two taps
const DASH_FRAMES := 16
const DASH_SPEED := 5.5       # ~44 units forward
const BACKSTEP_FRAMES := 20
const BACKSTEP_SPEED := 4.6   # ~46 units back
const BACKSTEP_INVULN := 6    # strike invincible frames at the start of a backstep

## Jump: PREJUMP grounded frames after pressing up (can't block, can be thrown / hit low), airborne on the
## next frame. 4F like USF4 / SFV / SF6. The jump direction is read again on the launch frame.
const PREJUMP := 4

## Wakeup. Press ANY TWO attack buttons together (punch or kick, any mix) within RISE_WINDOW frames of
## landing; a press up to RISE_BUF frames earlier (also while still in the air) counts:
##   neutral / down = quick rise, back or down-back (4 / 1) = back roll,
##   forward or down-forward (6 / 3) = forward roll (passes the opponent).
## Direction is the one held when the rise starts (or, if neutral then, the one held at the press).
## Frames from landing until able to act: no input 50, quick 40, back / forward roll 46.
## Hard knockdowns (throws, supers, special-counter sweeps) allow no rise input.
## Fully invincible and unthrowable until the getup ends, then 4F of throw protection (as before).
const RISE_WINDOW := 14        # = ROLL_BEGIN, so a late press never delays the roll
const RISE_BUF := 16           # how long a two-button press stays buffered for the wakeup
const RISE_PAIR := 3           # max frames between the two buttons
const RISE_DOWN := {"": 34, "quick": 24, "back": 30, "fwd": 30}   # down frames before the 15F getup
const GETUP_FRAMES := 15
const ROLL_DIST := {"back": 60.0, "fwd": 70.0}
const ROLL_BEGIN := 14         # the fighter stays down until this frame after landing, then the roll starts
const ROLL_END := 30           # rolls move until this frame after landing

## Roll catch: a backstep that starts between ROLL_CATCH_PRE frames before and ROLL_CATCH_POST frames after
## the opponent starts a forward roll (while within ROLL_CATCH_RANGE, before the roller has passed) makes the
## backstepper retreat together with the roll: the roller keeps rolling but can no longer pass through and
## carries the backstepper along, so the sides never swap. When the roll ends the roller is stuck for
## ROLL_CATCH_STUN frames (hittable, throwable, hits are special counters). The backstep plays out normally.
const ROLL_CATCH_PRE := 4
const ROLL_CATCH_POST := 4
const ROLL_CATCH_RANGE := 110.0
const ROLL_CATCH_STUN := 32
const ROLL_CENTER := Vector2(3, -15)   # rotation centre of the "roll" pose

## Just guard: press back (or down-back) within JG_WINDOW frames before an attack connects. Holding back is
## a normal guard. A press within JG_LOCK frames of the previous press in the same direction doesn't count
## (no mashing); a successful just guard lifts that lock, so every hit of a string can be just guarded.
## Counted in real frames (hitstop / super flash included). The CPU and the dummy decide with inp["jg"].
const JG_WINDOW := 5
const JG_LOCK := 15
const JG_STUN := 4         # block stun is this much shorter than a normal guard
const JG_PUSH := 0.5       # slides back this fraction of a normal guard

## RESET STRIKE (SUB gauge): HP+HK within RISE_PAIR frames (kept SUB_BUF frames; pressed while knocked down it
## is kept until the getup), or both held. Allowed in block stun and in the first WAKE_SUB free frames after a getup.
const SUB_STOCK := 100.0 / 3.0
const SUB_BUF := 10
## TIME STOP (SUB x3): 22 (down twice) + HP+HK, in neutral (standing / crouching) or as a cancel of a
## grounded normal or special that connected (hit or block, same window as special cancels).
const TS_STOCK := 100.0
const TS_MOTION := 20   # both downs of the 22 must be within this many frames up to the HP+HK press
const WAKE_SUB := 4
## PHANTOM STEP (SUB x2): 4 or 6 + MP+MK in neutral (4 = backward, 6 = forward; no other direction, so 5 / 2 /
## diagonals + MP+MK stay normals). A short windup (frames 1..STEP_STARTUP-1, not invincible: can be hit and thrown), then fully invincible
## (strikes, projectiles and throws) while moving, passing through the opponent, then STEP_RECOVERY frames in which
## it can be hit and thrown. MP+MK within RISE_PAIR frames, kept STEP_BUF frames.
const STEP_STOCK := 200.0 / 3.0
const STEP_STARTUP := 4       # SF count: frames 1-3 windup, moving (and invincible) from frame 4
const STEP_FRAMES := 14
const STEP_SPEED := 11.0      # speed falls off linearly: about 82 units in all
const STEP_RECOVERY := 10
const STEP_BUF := 4
var step_buf := 0
var step_back := false
var ghosts: Array = []        # PHANTOM STEP afterimages: {"x", "y", "pose", "f", "t"} (newest first)
var anim_slow := 1.0   # set by main: pose blending is slowed during the RESET STRIKE slow motion

## Air reset (like SF4 / SFV / SF6): a normal that hits an airborne opponent (anti-air or air-to-air) does not
## knock down. The victim flips in the air, is invincible until landing, and lands on its feet with
## AIR_RESET_LAND frames of landing recovery. Special moves, supers, throws and knockdown normals still knock down.
const AIR_RESET_LAND := 3
const AIR_RESET_VEL := Vector2(1.6, -3.2)

## Per-strength numbers for special moves.
const FIREBALL_SPEED := {"l": 0.75, "m": 1.0, "h": 1.3}
const FIREBALL_RECOVERY := {"l": 31, "m": 31, "h": 31}   # 14F startup, 46 frames total, like the SF shotos
const UPPER_VEL := {"l": Vector2(1.6, -6.4), "m": Vector2(2.0, -7.2), "h": Vector2(2.4, -8.0), "s": Vector2(2.6, -8.6)}
const UPPER_LANDING := {"l": 8, "m": 13, "h": 13, "s": 20}   # "s" = level 1 super (upper_s)

## Power gauge: 2 stocks of METER_STOCK. 236236P (super) needs both, 236236K (level 1 super) one.
const METER_STOCK := 50.0   # -> about -23 / -32 / -36 on block

var idx := 0
var data: Dictionary = {}
var pal: Dictionary = {}
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var pushback := 0.0
var facing := 1
var hp := 100.0
var hp_trail := 100.0
var trail_delay := 0
var meter := 0.0
var meter2 := 0.0   # SUB gauge: fills from defending (guard / throw tech / just guard); no use yet
var state := "idle"
var state_t := 0
var anim_t := 0
var move: Dictionary = {}
var move_name := ""
var move_t := 0
var move_hit := false
var move_serial := 0
var air_attacked := false
var airborne := false
var crouching := false
var guarding := false
var sub_buf := 0      # RESET STRIKE input (HP+HK) buffered for this many frames
var sub_hold := false # HP and HK both held down (human players; CPUs press instead)
var sub_ts := false   # HP+HK came right after a down, down (22) motion: TIME STOP; otherwise RESET STRIKE
var frozen := false   # stopped by the opponent's TIME STOP (main skips this fighter's step)
var wake_free := 0    # frames left in which a just-risen fighter may use RESET STRIKE
var extra_r := 0       # recovery added to the current move (RESET STRIKE on hit)
var strike_inv := 0   # invincible to strikes / projectiles but not to throws or supers
var jg_x := 0                       # horizontal direction (screen) held last frame
var jg_age := {-1: 99, 1: 99}       # frames since each direction was last pressed
var jg_ok := {-1: false, 1: false}  # that press counts for a just guard (not mashed)
var jg_cpu := -1                    # CPU / dummy: 1 = just guards, 0 = doesn't; -1 = judged by timing
var stun := 0
var invuln := 0
var hit_flash := 0
var combo := 0
var history: Array[int] = []
var buf_btn := ""      # buffered attack button: "lp" "mp" "hp" "lk" "mk" "hk"
var buf_t := 0
var move_str := "m"    # strength of the current special move: "l" "m" "h"
var lp_age := 99       # frames since light punch / light kick were pressed (throw detection)
var lk_age := 99
var throw_input := 0   # > 0 while an LP+LK throw input is buffered
var btn_age := {"lp": 99, "mp": 99, "hp": 99, "lk": 99, "mk": 99, "hk": 99}   # frames since each press
var rise_buf := 0      # > 0 while a two-button wakeup input is buffered
var rise_buf_x := 0    # horizontal direction (world) held at that press
var throw_back := false
var throw_protect := 0 # frames during which this fighter can't be thrown
var inp_dash := ""
var projectile_out := false
var wins := 0
var events: Array = []
var draw_pose := PackedVector2Array()
var no_ko := false   # training mode: HP can reach 0 but the fighter is never knocked out
var jump_dir := 0             # -1 back, 0 neutral, 1 forward (set when the prejump starts)
var recovery_land := false    # landing lag after an attack (hits during it are special counters)
var no_tech := false          # hard knockdown: no rise input allowed
var rise_kind := ""           # "", "quick", "back", "fwd"
var roll_start_t := 0         # down frame on which the roll starts moving (ROLL_BEGIN)
var roll_dir := 0             # world direction of the roll
var roll_side := 0            # side of the opponent when the roll started
var roll_crossed := false     # forward roll has passed the opponent
var roll_caught := false      # forward roll caught by a backstep: no pass-through, stuck when it ends
var px := 0.25   # size of one screen pixel in world units (set by the camera zoom)


func setup(i: int, d: Dictionary, palette: Dictionary) -> void:
	idx = i
	data = d
	pal = palette


func reset_round(x: float, face: int) -> void:
	pos = Vector2(x, 0)
	vel = Vector2.ZERO
	pushback = 0.0
	facing = face
	hp = max_hp()
	hp_trail = hp
	set_state("idle")
	move = {}
	move_name = ""
	stun = 0
	invuln = 0
	combo = 0
	history.clear()
	jg_x = 0
	jg_cpu = -1
	sub_buf = 0
	sub_hold = false
	sub_ts = false
	frozen = false
	step_buf = 0
	ghosts.clear()
	wake_free = 0
	strike_inv = 0
	_jg_reset()
	buf_btn = ""
	buf_t = 0
	throw_input = 0
	rise_buf = 0
	throw_protect = 0
	projectile_out = false
	airborne = false
	crouching = false
	guarding = false
	hit_flash = 0
	no_tech = false
	rise_kind = ""
	roll_caught = false
	recovery_land = false
	events.clear()
	draw_pose = PackedVector2Array()


func set_state(s: String) -> void:
	state = s
	state_t = 0


## A move's row: the character's own table first (data["moves"]), then the common MOVES.
func move_data(mname: String) -> Dictionary:
	var own: Dictionary = data.get("moves", MOVES)
	return own[mname] if own.has(mname) else MOVES[mname]


func max_hp() -> float:
	return float(data.get("hp", MAX_HP))


func _pose() -> PackedVector2Array:
	return Poses.get_pose(pose_name(), data.get("poses", ""))


func is_actionable() -> bool:
	return state == "idle" or state == "walk" or state == "crouch"


func is_down() -> bool:
	return state == "down" or state == "ko_down" or state == "getup"


func is_threatening(other) -> bool:
	if state == "attack" and absf(other.pos.x - pos.x) < 130.0:
		return true
	return projectile_out


# ------------------------------------------------------------------ update

func step(inp: Dictionary, opp) -> void:
	state_t += 1
	anim_t += 1
	guarding = false
	if invuln > 0:
		invuln -= 1
	if strike_inv > 0:
		strike_inv -= 1
	if wake_free > 0:
		wake_free -= 1
	for g in ghosts:
		g["t"] = int(g["t"]) + 1
	while ghosts.size() > 0 and int(ghosts[ghosts.size() - 1]["t"]) > 10:
		ghosts.pop_back()
	if absf(pushback) > 0.05:
		pos.x += pushback
		pushback *= 0.8
	else:
		pushback = 0.0
	if hp_trail > hp:
		if trail_delay > 0:
			trail_delay -= 1
		else:
			hp_trail = maxf(hp, hp_trail - 0.6)

	feed_input(inp, true)
	if throw_protect > 0:
		throw_protect -= 1
	var dir: int = history[history.size() - 1]
	var special: String = inp.get("special", "")
	if special != "":
		move_str = inp.get("str", "m")
	inp_dash = inp.get("dash", "")   # CPU shortcut for 66 / 44
	if state == "blockstun" or (wake_free > 0 and is_actionable()):
		if _try_sub_rev():
			move_t = -1   # the "attack" step below makes this frame move frame 0, as for any other move

	match state:
		"idle", "walk", "crouch":
			_ground_control(dir, special, opp)
		"dash_f":
			_dash_step(true)
		"dash_b":
			_dash_step(false)
		"qstep":
			_qstep_step(opp)
		"throw":
			_throw_step(opp)
		"thrown":
			pass   # positioned by the thrower; main checks for a throw tech
		"prejump":
			if state_t >= PREJUMP:
				_launch_jump(dir - 8 if dir >= 7 else jump_dir)
		"air":
			if not air_attacked and buf_btn != "":
				air_attacked = true
				_start_move("j_" + _take_button())
			elif _air_physics():
				_land(3)
		"attack":
			_attack_step(special, opp)
		"hitstun", "blockstun":
			pos.y = 0.0   # grounded states (safety: never left floating)
			stun -= 1
			vel.x *= 0.82
			pos.x += vel.x
			# Stuck for exactly `stun` frames after the hit: frames H+1 .. H+stun are stun frames and the
			# fighter is free from H+stun+1. Releasing on `stun <= 0` would end the stun inside frame H+stun,
			# before that frame's hit check, so an attack landing on the last stun frame would neither combo
			# nor be unblockable. With `< 0`, advantage = hs - (a - 1 + r) and a move links when
			# advantage >= its startup (s + 2), as in Street Fighter.
			# (Measuring "frames until is_actionable()" reads 1 more for the victim than for the attacker,
			#  because the attacker flips to idle at the END of its last recovery frame — that is expected.)
			if stun < 0:
				set_state("crouch" if crouching else "idle")
				combo = 0
				throw_protect = 3   # can't be thrown the instant stun ends
		"land":
			stun -= 1
			if stun <= 0:
				set_state("idle")
		"air_reset":
			if _air_physics():
				recovery_land = false
				set_state("land")
				stun = AIR_RESET_LAND
				combo = 0
				events.append({"type": "dust", "x": pos.x})
				events.append({"type": "sound", "name": "land"})
		"juggle", "ko":
			if _air_physics():
				events.append({"type": "dust", "x": pos.x})
				events.append({"type": "sound", "name": "knock"})
				set_state("ko_down" if state == "ko" else "down")
		"down":
			if rise_kind == "" and not no_tech and state_t <= RISE_WINDOW:
				var want: String = inp.get("rise", "")
				if want == "" and rise_buf > 0:
					var toward := 1 if opp.pos.x >= pos.x else -1
					var wx: int = int(inp["x"]) if int(inp["x"]) != 0 else rise_buf_x
					var hx: int = wx * toward
					want = "fwd" if hx > 0 else ("back" if hx < 0 else "quick")
				if want != "":
					rise_buf = 0
					_take_button()
					_start_rise(want, opp)
			if rise_kind == "back" or rise_kind == "fwd":
				_roll_step(opp)
			if state_t > int(RISE_DOWN[rise_kind]):
				_face(opp)
				if roll_caught:
					roll_caught = false
					rise_kind = ""
					set_state("roll_caught")
				else:
					set_state("getup")
		"getup":
			if state_t >= GETUP_FRAMES:
				_face(opp)
				set_state("idle")
				wake_free = WAKE_SUB + 1
				combo = 0
				throw_protect = 4
				rise_kind = ""
				no_tech = false
		"roll_caught":
			if state_t >= ROLL_CATCH_STUN:
				set_state("idle")
				combo = 0
		_:
			pass
	_animate()


## Record one frame of input: direction history, button buffer and throw detection.
## Also called during hitstop (decay = false) so motions and buttons entered then are not lost.
func feed_input(inp: Dictionary, decay: bool) -> void:
	# direction in numpad notation, relative to facing (6 = forward)
	var fx: int = int(inp["x"]) * facing
	var dir := 5 + fx
	if int(inp["y"]) > 0:
		dir = 2 + fx
	elif int(inp["y"]) < 0:
		dir = 8 + fx
	history.append(dir)
	if history.size() > 40:
		history.pop_front()
	# just guard: fresh presses are tracked by screen direction, so a side switch is never a "press"
	var rx: int = int(inp["x"])
	for side in [-1, 1]:
		jg_age[side] = mini(int(jg_age[side]) + 1, 99)
	if rx != 0 and rx != jg_x:
		jg_ok[rx] = int(jg_age[rx]) >= JG_LOCK
		jg_age[rx] = 0
	jg_x = rx
	jg_cpu = int(inp["jg"]) if inp.has("jg") else -1
	# button buffer: remember the strongest button pressed in the last 6 frames
	var pressed := ""
	for b in BUTTONS:
		if inp.get(b, false):
			pressed = b
			break
	if pressed != "":
		buf_btn = pressed
		buf_t = 6
	elif decay and buf_t > 0:
		buf_t -= 1
		if buf_t == 0:
			buf_btn = ""
	# wakeup = any two attack buttons pressed within RISE_PAIR frames of each other
	var newly := false
	for b in BUTTONS:
		if inp.get(b, false):
			btn_age[b] = 0
			newly = true
		else:
			btn_age[b] = mini(int(btn_age[b]) + 1, 99)
	if newly:
		var n := 0
		for b in BUTTONS:
			if int(btn_age[b]) <= RISE_PAIR:
				n += 1
		# HP+HK is RESET STRIKE (held while down, it fires on getting up), not a rise
		var sr_pair: bool = n == 2 and int(btn_age["hp"]) <= RISE_PAIR and int(btn_age["hk"]) <= RISE_PAIR
		if n >= 2 and not sr_pair:
			rise_buf = RISE_BUF
			rise_buf_x = int(inp["x"])
	elif decay and rise_buf > 0:
		rise_buf -= 1
	# RESET STRIKE = HP + HK within RISE_PAIR frames of each other, or both held
	sub_hold = bool(inp.get("srhold", false))
	if newly and int(btn_age["hp"]) <= RISE_PAIR and int(btn_age["hk"]) <= RISE_PAIR:
		sub_buf = SUB_BUF
		sub_ts = _down_down() or bool(inp.get("ts", false))   # the CPU asks for TIME STOP with inp["ts"]
	elif decay and sub_buf > 0 and not state in ["juggle", "down", "getup"]:
		sub_buf -= 1   # a press while knocked down is kept until the getup
	# PHANTOM STEP = MP + MK within RISE_PAIR frames of each other
	if newly and int(btn_age["mp"]) <= RISE_PAIR and int(btn_age["mk"]) <= RISE_PAIR:
		step_buf = STEP_BUF
	elif decay and step_buf > 0:
		step_buf -= 1
	# throw = light punch + light kick within 2 frames of each other
	lp_age = 0 if inp.get("lp", false) else mini(lp_age + 1, 99)
	lk_age = 0 if inp.get("lk", false) else mini(lk_age + 1, 99)
	if (lp_age == 0 or lk_age == 0) and lp_age <= 2 and lk_age <= 2:
		throw_input = 6
	elif decay and throw_input > 0:
		throw_input -= 1


## True on the frame direction `d` is pressed again after a short release (66 or 44).
## The release frames must be neutral, so motions like 63236 never count as a dash.
func _double_tap(d: int) -> bool:
	var n := history.size()
	if n < 3 or history[n - 1] != d or history[n - 2] == d:
		return false
	var i := n - 2
	var gap := 0
	while i >= 0 and history[i] == 5 and gap <= DASH_GAP:
		gap += 1
		i -= 1
	return gap >= 1 and gap <= DASH_GAP and i >= 0 and history[i] == d


func _start_dash(forward: bool) -> void:
	set_state("dash_f" if forward else "dash_b")
	move = {}
	crouching = false
	if not forward:
		invuln = BACKSTEP_INVULN       # strike invincible at the start
		throw_protect = BACKSTEP_FRAMES
	events.append({"type": "dust", "x": pos.x})
	events.append({"type": "sound", "name": "swing", "pitch": 0.7})


## 22 + HP+HK pressed (within the buffer).
func _ts_input() -> bool:
	return sub_buf > 0 and sub_ts


## Down pressed twice (two separate presses of 1 / 2 / 3) within the last TS_MOTION frames: the 22 of TIME STOP.
func _down_down() -> bool:
	var n := history.size()
	var presses := 0
	for i in range(n - 1, maxi(0, n - TS_MOTION) - 1, -1):
		if history[i] <= 3 and (i == 0 or history[i - 1] > 3):
			presses += 1
	return presses >= 2


func _start_tstop() -> void:
	meter2 = maxf(0.0, meter2 - TS_STOCK)
	sub_buf = 0
	sub_hold = false
	buf_btn = ""
	buf_t = 0
	_start_move("tstop")
	events.append({"type": "tstop"})


func _start_qstep(back: bool) -> void:
	meter2 = maxf(0.0, meter2 - STEP_STOCK)
	step_buf = 0
	buf_btn = ""
	buf_t = 0
	step_back = back
	set_state("qstep")
	move = {}
	crouching = false
	vel.x = 0.0
	events.append({"type": "qstep_start"})


## PHANTOM STEP: moving frames (invincible, no push box, afterimages), then the recovery.
func passing_through() -> bool:
	var mv := _qstep_mv()
	return state == "qstep" and mv >= 1 and mv <= STEP_FRAMES


## Moving-frame number of PHANTOM STEP: <= 0 during the windup, 1..STEP_FRAMES while moving.
func _qstep_mv() -> int:
	return state_t - (STEP_STARTUP - 2)


func _qstep_step(opp) -> void:
	var mv := _qstep_mv()
	if mv < 1:
		return   # windup: standing still, not invincible
	if mv <= STEP_FRAMES:
		if mv == 1:
			invuln = STEP_FRAMES   # counts down at the start of each step: invincible on every moving frame
			events.append({"type": "qstep"})
		var k := 1.0 - float(mv - 1) / float(STEP_FRAMES)
		pos.x += (-1.0 if step_back else 1.0) * facing * STEP_SPEED * maxf(k, 0.0)
		if mv % 2 == 1:
			ghosts.push_front({"x": pos.x, "y": pos.y, "pose": draw_pose.duplicate(), "f": facing, "t": 0})
		if mv == STEP_FRAMES:
			_face(opp)   # turn round at once after passing through
	elif mv >= STEP_FRAMES + STEP_RECOVERY:
		set_state("idle")


## Speed falls off linearly: total distance is about speed * frames / 2.
func _dash_step(forward: bool) -> void:
	var frames := DASH_FRAMES if forward else BACKSTEP_FRAMES
	var spd := DASH_SPEED if forward else BACKSTEP_SPEED
	var k := 1.0 - float(state_t - 1) / float(frames)
	pos.x += (1.0 if forward else -1.0) * facing * spd * maxf(k, 0.0)
	if state_t >= frames:
		set_state("idle")


func _launch_jump(d: int) -> void:
	set_state("air")
	airborne = true
	air_attacked = false
	crouching = false
	vel = Vector2(d * facing * JUMP_VX, JUMP_VY)
	events.append({"type": "sound", "name": "jump"})


func _face(opp) -> void:
	if absf(opp.pos.x - pos.x) > 2.0:
		facing = 1 if opp.pos.x > pos.x else -1


func _start_rise(kind: String, opp) -> void:
	rise_kind = kind
	roll_start_t = maxi(state_t, ROLL_BEGIN)   # stay down first, then roll
	var toward := 1 if opp.pos.x > pos.x else (-1 if opp.pos.x < pos.x else facing)
	roll_side = toward
	roll_dir = toward if kind == "fwd" else -toward
	roll_crossed = false
	roll_caught = false
	events.append({"type": "sound", "name": "land", "pitch": 1.3})


## Rolls ease in / out from the rise frame to ROLL_END (moved by deltas so pushes and walls still apply).
func _roll_step(opp) -> void:
	if state_t <= roll_start_t or state_t > ROLL_END:
		return
	if state_t == roll_start_t + 1:
		events.append({"type": "sound", "name": "swing", "pitch": 0.6})
	var span := float(ROLL_END - roll_start_t)
	var k0 := float(state_t - 1 - roll_start_t) / span
	var k1 := float(state_t - roll_start_t) / span
	var e0 := k0 * k0 * (3.0 - 2.0 * k0)   # ease in / out, so the tumble reads clearly
	var e1 := k1 * k1 * (3.0 - 2.0 * k1)
	pos.x += roll_dir * float(ROLL_DIST[rise_kind]) * (e1 - e0)
	if rise_kind == "fwd" and not roll_crossed and signf(opp.pos.x - pos.x) != float(roll_side):
		roll_crossed = true


## A forward roll that is still moving (bodies pass through each other meanwhile).
func rolling_fwd() -> bool:
	return state == "down" and rise_kind == "fwd" and not roll_caught and state_t >= roll_start_t and state_t <= ROLL_END


## A caught forward roll that is still moving: it pushes the opponent along instead of passing.
func roll_carrying() -> bool:
	return state == "down" and rise_kind == "fwd" and roll_caught and state_t <= ROLL_END


## Rolling (back / forward) and moving this frame: drawn as a tumbling ball.
func is_rolling() -> bool:
	return state == "down" and (rise_kind == "back" or rise_kind == "fwd") and state_t > roll_start_t and state_t <= ROLL_END


## Frames since the forward roll started (0 on the frame the rise was chosen).
func roll_age() -> int:
	return state_t - roll_start_t


## Called by main when a backstep catches this fighter's forward roll.
func roll_catch() -> void:
	roll_caught = true


func _is_normal() -> bool:
	return move_name.begins_with("st_") or move_name.begins_with("cr_")


# ------------------------------------------------------------------ throws

func _start_throw(dir: int) -> void:
	throw_input = 0
	_take_button()
	throw_back = dir == 4 or dir == 1 or dir == 7
	_start_move("throw")


## Called by main when the throw's active frames catch the opponent.
func grab(victim) -> void:
	move_hit = true
	set_state("throw")
	victim.set_state("thrown")
	victim.move = {}
	victim.airborne = false
	victim.crouching = false
	victim.vel = Vector2.ZERO
	victim.facing = -facing
	victim.pos = Vector2(pos.x + facing * THROW_HOLD_X, 0.0)
	events.append({"type": "sound", "name": "block", "pitch": 0.6})


## Held victim follows the thrower; the toss happens at THROW_RELEASE.
func _throw_step(victim) -> void:
	if victim.state != "thrown":
		if state_t >= THROW_TOTAL:
			set_state("idle")
		return
	var t := clampf(float(state_t - 4) / float(THROW_RELEASE - 4), 0.0, 1.0)
	if throw_back:
		# carry the victim over the shoulder to the other side
		var hx := lerpf(THROW_HOLD_X, -THROW_HOLD_X, t)
		victim.pos = Vector2(pos.x + facing * hx, -sin(t * PI) * 42.0)
	else:
		victim.pos = Vector2(pos.x + facing * (THROW_HOLD_X + t * 6.0), -sin(t * PI * 0.5) * 18.0)
	if state_t == THROW_RELEASE:
		var out := -facing if throw_back else facing
		events.append({"type": "throw_hit", "victim": victim, "dir": out})


func throwable() -> bool:
	if frozen or airborne or invuln > 0 or throw_protect > 0:
		return false
	return state in ["idle", "walk", "crouch", "attack", "land", "prejump", "roll_caught", "qstep"]


## Blend the drawn skeleton toward the target pose for smooth, in-between frames.
func _animate() -> void:
	var target := _pose()
	if draw_pose.size() != target.size():
		draw_pose = target.duplicate()
	if is_rolling():
		# forward roll = 前転 (tumbles toward the facing side), back roll = 後転; one turn over the roll
		var span := float(ROLL_END - roll_start_t)
		var kk := clampf(float(state_t - roll_start_t) / span, 0.0, 1.0)
		var ang := TAU * kk * kk * (3.0 - 2.0 * kk) * (1.0 if rise_kind == "fwd" else -1.0)
		# blend out of the lying pose over the first few frames instead of snapping into the ball
		var bk := 1.0 if state_t - roll_start_t > 3 else 0.55
		for i in target.size():
			draw_pose[i] = draw_pose[i].lerp(ROLL_CENTER + (target[i] - ROLL_CENTER).rotated(ang), bk)
		return
	var k := 0.38
	if state == "attack":
		k = 0.62
	elif state == "throw" or state == "thrown":
		k = 0.5
	elif state in ["hitstun", "blockstun", "juggle", "ko", "air_reset"]:
		k = 0.7
	elif state == "walk":
		k = 0.3
	k *= anim_slow
	for i in target.size():
		draw_pose[i] = draw_pose[i].lerp(target[i], k)


func _ground_control(dir: int, special: String, opp) -> void:
	airborne = false
	pos.y = 0.0
	if absf(opp.pos.x - pos.x) > 2.0:
		facing = 1 if opp.pos.x > pos.x else -1
	if (_punch_buffered() or _kick_buffered() or special != "") and _try_special(special):
		return
	if step_buf > 0 and (dir == 4 or dir == 6) and meter2 >= STEP_STOCK - 0.01:
		_start_qstep(dir == 4)
		return
	crouching = dir <= 3
	if throw_input > 0 and not crouching:
		_start_throw(dir)
		return
	if _ts_input() and meter2 >= TS_STOCK - 0.01:
		_start_tstop()
		return
	if sub_buf >= SUB_BUF and not sub_ts and (buf_btn == "hp" or buf_btn == "hk"):
		# HP+HK pressed together in neutral is an early RESET STRIKE input, not st.HP: it stays buffered
		# (SUB_BUF frames) and fires if a block stun starts in time; meanwhile the fighter keeps guarding
		buf_btn = ""
		buf_t = 0
	if buf_btn != "":
		var btn := _take_button()
		if dir == 6 and btn == "mp":
			_start_move("ov_mp")
			return
		_start_move(("cr_" if crouching else "st_") + btn)
		return
	if not crouching and (_double_tap(6) or inp_dash == "f"):
		_start_dash(true)
		return
	if not crouching and (_double_tap(4) or inp_dash == "b"):
		_start_dash(false)
		return
	if dir >= 7:
		set_state("prejump")
		jump_dir = dir - 8
		crouching = false
		return
	var back := dir == 4 or dir == 1
	guarding = back and opp.is_threatening(self)
	if crouching:
		if state != "crouch":
			set_state("crouch")
		return
	var spd: float = data["walk"]
	if dir == 6:
		if state != "walk":
			set_state("walk")
		pos.x += spd * facing
	elif dir == 4:
		if state != "walk":
			set_state("walk")
		if not guarding:
			pos.x -= spd * 0.75 * facing
	elif state != "idle":
		set_state("idle")


func _motion(seq: Array, window: int) -> bool:
	var want := seq.size() - 1
	var n := history.size()
	var stop := maxi(0, n - window)
	for i in range(n - 1, stop - 1, -1):
		if history[i] == int(seq[want]):
			want -= 1
			if want < 0:
				return true
	return false


## Recent stick directions with repeats and neutral (5) removed, oldest first.
## e.g. holding 6, releasing, 2, 3 → [6, 2, 3]
func _runs(window: int) -> Array:
	var out: Array = []
	for i in range(maxi(0, history.size() - window), history.size()):
		var d: int = history[i]
		if d != 5 and (out.is_empty() or out[out.size() - 1] != d):
			out.append(d)
	return out


func _ends_with(runs: Array, seq: Array) -> bool:
	if runs.size() < seq.size():
		return false
	var off := runs.size() - seq.size()
	for i in seq.size():
		if int(runs[off + i]) != int(seq[i]):
			return false
	return true


## Uppercut: 623, plus the lenient 636 and 63236 (and 6323 when released early).
## Walking forward then 236 gives [6, 2, 3, 6], which matches none of these, so it stays a fireball.
func _upper_motion() -> bool:
	var r := _runs(18)
	for seq in UPPER_MOTIONS:
		if _ends_with(r, seq):
			return true
	return false


func _punch_buffered() -> bool:
	return buf_btn == "lp" or buf_btn == "mp" or buf_btn == "hp"


func _kick_buffered() -> bool:
	return buf_btn == "lk" or buf_btn == "mk" or buf_btn == "hk"


func _take_button() -> String:
	var b := buf_btn
	buf_btn = ""
	buf_t = 0
	return b


## Whoosh pitch by strength: light moves sound higher, heavy moves lower.
func _swing_pitch() -> float:
	if move_name.ends_with("lp") or move_name.ends_with("lk"):
		return 1.3
	if move_name.ends_with("hp") or move_name.ends_with("hk"):
		return 0.8
	return 1.0


func _try_special(special: String) -> bool:
	if data.has("specials"):
		return _try_own_special(special)
	var want := special
	if want == "" and _kick_buffered() and meter >= METER_STOCK and _motion([2, 3, 6, 2, 3, 6], 34):
		want = "super2"
	if want == "" and _punch_buffered():
		if meter >= 100.0 and _motion([2, 3, 6, 2, 3, 6], 34):
			want = "super"
		elif _upper_motion():
			want = "upper"
		elif _ends_with(_runs(16), [2, 3, 6]):
			want = "fireball"
		if want != "":
			move_str = buf_btn.substr(0, 1)   # "l" / "m" / "h" from the punch used
	if want == "super" and meter < 100.0:
		want = ""
	if want == "super2" and meter < METER_STOCK:
		want = ""
	if (want == "fireball" or want == "super") and projectile_out:
		want = ""
	if want == "":
		return false
	_take_button()
	if want == "upper":
		want = "upper_" + move_str
	elif want == "super2":
		move_str = "s"
		want = "upper_s"
	_start_move(want)
	return true


## Characters with their own special moves (data["specials"]: command name -> move). 236P / 623P / 236K / 214K and
## the two supers; the strength of the button used picks the _l / _m / _h version.
func _try_own_special(special: String) -> bool:
	var want := special
	if want == "" and buf_btn != "":
		var punch := _punch_buffered()
		var super_cmd := _motion([2, 3, 6, 2, 3, 6], 34)
		if super_cmd and punch and meter >= 100.0:
			want = "super"
		elif super_cmd and not punch and meter >= METER_STOCK:
			want = "super2"
		elif punch and _upper_motion():
			want = "upper"
		elif _ends_with(_runs(16), [2, 3, 6]):
			want = "fireball" if punch else "slide"
		elif not punch and _ends_with(_runs(16), [2, 1, 4]):
			want = "flip"
		if want != "":
			move_str = buf_btn.substr(0, 1)
	if want == "" or not data["specials"].has(want):
		return false
	var mname: String = data["specials"][want]
	if mname.ends_with("_"):
		mname += move_str
	if meter < float(move_data(mname).get("cost", 0.0)):
		return false
	_take_button()
	_start_move(mname)
	return true


## RESET STRIKE: HP+HK in any direction (pressed within the buffer, or both held), in block stun or on waking up.
## A 22 + HP+HK here is a RESET STRIKE too (TIME STOP cannot be used in these states).
func _try_sub_rev() -> bool:
	if not (sub_buf > 0 or sub_hold) or meter2 < SUB_STOCK - 0.01:
		return false
	meter2 = maxf(0.0, meter2 - SUB_STOCK)
	sub_buf = 0
	buf_btn = ""
	buf_t = 0
	wake_free = 0
	stun = 0
	_start_move("sub_rev")
	strike_inv = int(move["s"]) + int(move["a"]) + 2
	events.append({"type": "subrev"})
	return true


func _start_move(mname: String) -> void:
	move = move_data(mname)
	move_name = mname
	move_t = 0
	move_hit = false
	extra_r = 0
	move_serial += 1
	if mname != "throw":
		throw_input = 0
	set_state("attack")
	crouching = move.get("crouch", false)
	if not move.get("air", false):
		vel.x = 0.0
	if move.has("inv"):
		invuln = int(move["inv"])
	if mname == "super":
		meter = 0.0
		events.append({"type": "super", "lvl": 2})
	elif mname == "upper_s":
		meter = maxf(0.0, meter - METER_STOCK)
		events.append({"type": "super", "lvl": 1})
	elif move.has("cost"):
		meter = maxf(0.0, meter - float(move["cost"]))
		events.append({"type": "super", "lvl": int(move["lvl_s"])})
	elif mname == "fireball" or mname.begins_with("upper") or move.has("sp"):
		if mname != "fireball" or data.get("ball", "") != "wind":   # REN's 236P: only the low gust when it leaves the hand
			events.append({"type": "sound", "name": "special"})


func _attack_step(special: String, opp) -> void:
	move_t += 1
	var s: int = move["s"]
	var a: int = move["a"]
	var r: int = move["r"]
	if move_name == "fireball":
		r = int(FIREBALL_RECOVERY[move_str])
	r += extra_r
	# a light normal started a frame or two before LP+LK completed becomes a throw
	if throw_input > 0 and move_t <= 2 and move_name in ["st_lp", "st_lk"]:
		_start_throw(history[history.size() - 1])
		return
	# 22 + HP+HK a frame or two apart: the heavy normal that the first button started becomes TIME STOP
	if _ts_input() and move_t <= 2 and move_name in ["st_hp", "cr_hp", "st_hk", "cr_hk"] and meter2 >= TS_STOCK - 0.01:
		_start_tstop()
		return
	# TIME STOP cancel: a grounded normal / special that connected, in the special-cancel window
	if _ts_input() and move_hit and move_t <= s + a + 8 and not airborne and meter2 >= TS_STOCK - 0.01 \
			and (_is_normal() or move_name == "ov_mp" or move_name == "fireball" or move_name in ["upper_l", "upper_m", "upper_h", "upper"] or move.has("sp")):
		_start_tstop()
		return
	# MP+MK a frame or two apart: the medium normal that the first button started becomes PHANTOM STEP
	if step_buf > 0 and move_t <= 2 and move_name in ["st_mp", "cr_mp", "st_mk", "cr_mk", "ov_mp"] \
			and meter2 >= STEP_STOCK - 0.01:
		var d: int = history[history.size() - 1]
		if d == 4 or d == 6:
			_start_qstep(d == 4)
			return
	# special chain: crouching light kick -> crouching light punch (on hit or block)
	if move_name == "cr_lk" and move_hit and move_t > s and buf_btn == "lp" and history[history.size() - 1] <= 3:
		_take_button()
		_start_move("cr_lp")
		return
	# grounded normals that connect (hit or block) can be cancelled into a special move
	if _is_normal() and move_hit and move_t <= s + a + 8:
		if (_punch_buffered() or _kick_buffered() or special != "") and _try_special(special):
			return
	if data.has("moves") and _own_move_step(s, a, opp):
		return
	if move_name == "sub_rev" and move_t == s:
		vel.x = 5.5 * facing   # lunge with the blow (about 27 units in all)
	if move_name == "ov_mp" and move_t == s - 1 and not move.has("step"):
		vel.x = 2.4 * facing   # small step in with the chop
	if move_t == s + 1:
		if move_name == "fireball" or move_name == "super":
			events.append({"type": "projectile", "super": move_name == "super", "str": move_str})
			projectile_out = true
		elif move_name.begins_with("upper"):
			var v: Vector2 = UPPER_VEL[move_str]
			vel = Vector2(v.x * facing, v.y)
			airborne = true
			events.append({"type": "sound", "name": "swing"})
			if data.get("rise", "") == "wind" and move_str != "s":   # REN's 623P: the heavier, the lower and longer
				events.append({"type": "sound", "name": "risewind", "pitch": {"l": 1.12, "m": 1.0, "h": 0.9}[move_str]})
		elif move_name == "sub_rev":
			events.append({"type": "sound", "name": "subrev"})   # the blow, back at normal speed
		elif move_name == "tstop":
			pass
		else:
			events.append({"type": "sound", "name": "swing", "pitch": _swing_pitch()})
	if airborne:
		if _air_physics():
			_land(int(UPPER_LANDING[move_str]) if move_name.begins_with("upper") else int(move.get("landing", 3)))
		return
	vel.x *= 0.8
	pos.x += vel.x
	if move_t >= s + a + r:
		set_state("crouch" if move.get("crouch", false) else "idle")
		move = {}


## The extra move fields of characters with their own table (see pamuo.gd). True = the move changed this frame.
func _own_move_step(s: int, a: int, opp) -> bool:
	var ahead: float = (opp.pos.x - pos.x) * facing
	if move_name.begins_with("rush_") and move_name != "rush_stop" and move_t >= 4 and move_t <= s and _kick_buffered():
		_take_button()
		_start_move("rush_stop")
		return true
	if move.has("next") and (move_hit or move.has("go")) and move_t >= s + a + int(move["next"][1]):
		_start_move(move["next"][0])
		return true
	if move.has("step") and move_t == int(move["step"][0]):
		vel.x = float(move["step"][1]) * facing
	if move.has("dash") and not move_hit and move_t > int(move["dash"][0]) and move_t <= int(move["dash"][1]):
		# stops in front of the opponent instead of shoving them (an airborne one is passed underneath)
		if opp.airborne or opp.is_down() or ahead < 0.0 or ahead > 28.0:
			pos.x += float(move["dash"][2]) * facing
			if move_t % 5 == 0:
				events.append({"type": "dust", "x": pos.x - facing * 14.0})
	if move.has("pull") and move_t <= int(move["pull"][0]):
		if ahead > 30.0 and ahead < float(move["pull"][2]) and not opp.airborne and not opp.is_down() \
				and opp.invuln <= 0 and not opp.frozen:
			opp.pos.x -= minf(float(move["pull"][1]), ahead - 30.0) * facing
		if move_t % 2 == 1:
			events.append({"type": "inhale", "x": pos.x + facing * 26.0, "y": pos.y - 44.0, "dir": facing})
	if move.has("launch") and move_t == int(move.get("launch_t", s + 1)):
		vel = Vector2(float(move["launch"][0]) * facing, float(move["launch"][1]))
		airborne = true
		crouching = false
	return false


func _air_physics() -> bool:
	vel.y += GRAVITY
	pos += vel
	if pos.y >= 0.0:
		pos.y = 0.0
		vel = Vector2.ZERO
		airborne = false
		return true
	return false


func _land(lag: int) -> void:
	recovery_land = state == "attack"
	move = {}
	set_state("land")
	stun = lag
	crouching = false
	events.append({"type": "dust", "x": pos.x})
	events.append({"type": "sound", "name": "land"})


# ------------------------------------------------------------------ boxes

func _to_world(r: Rect2) -> Rect2:
	var x: float = pos.x + r.position.x if facing == 1 else pos.x - r.position.x - r.size.x
	return Rect2(x, pos.y + r.position.y, r.size.x, r.size.y)


func hitbox() -> Rect2:
	if frozen or state != "attack" or move_hit or not move.has("box"):
		return Rect2()
	var s: int = move["s"]
	var a: int = move["a"]
	if move_t <= s or move_t > s + a:
		return Rect2()
	var b: Array = move["box"]
	return _to_world(Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])))


## Extended hurtbox on an attacking limb, so whiffed moves can be punished.
func limb_box() -> Rect2:
	if state != "attack" or not move.has("box") or invuln > 0:
		return Rect2()
	var s: int = move["s"]
	if move_t <= s:
		return Rect2()
	var b: Array = move["box"]
	return _to_world(Rect2(float(b[0]), float(b[1]) + 2.0, float(b[2]) - 4.0, float(b[3]) - 4.0))


func hurtbox() -> Rect2:
	if invuln > 0 or is_down() or state in ["win", "ko", "throw", "thrown", "air_reset"]:
		return Rect2()
	var r := Rect2(-12, -68, 26, 68)
	if state == "juggle":
		r = Rect2(-16, -48, 30, 30)
	elif airborne:
		r = Rect2(-12, -66, 25, 52)
	elif state == "attack" and move.has("hurt"):
		r = Rect2(move["hurt"][0], move["hurt"][1], move["hurt"][2], move["hurt"][3])
	elif crouching:
		r = Rect2(-13, -48, 30, 48)
	return _to_world(r)


# ------------------------------------------------------------------ getting hit

## away = screen direction away from the attacker (the way the hit pushes, Main passes it). Guarding means
## holding that way, judged on the stick as it is now, not on `facing`: a cross-up switches sides at the last
## moment, so "back" is suddenly the other way (as in Street Fighter). away = 0: use facing (older callers).
func can_block(level: String, away: int = 0) -> bool:
	if frozen:
		return false   # stopped in time: every hit lands
	if not (state == "idle" or state == "walk" or state == "crouch" or state == "blockstun"):
		return false
	if airborne or history.is_empty():
		return false
	var d: int = history[history.size() - 1]
	var back := d == 4 or d == 1
	if away != 0:
		back = jg_x == away
	var down := d <= 3
	if not back:
		return false
	if level == "low":
		return down
	if level == "high":
		return not down
	return true


func _jg_reset() -> void:
	jg_age = {-1: 99, 1: 99}
	jg_ok = {-1: false, 1: false}


## Was this guard (can_block already true) entered just in time?
func is_just_guard() -> bool:
	if jg_cpu >= 0:
		return jg_cpu == 1
	return jg_x != 0 and bool(jg_ok[jg_x]) and int(jg_age[jg_x]) < JG_WINDOW


## No chip damage, shorter block stun and less pushback than a normal guard.
func apply_just_guard(dir: int, bs: int, push: float) -> void:
	apply_block(dir, maxi(1, bs - JG_STUN), push * JG_PUSH, 0.0)
	hit_flash = 4
	_jg_reset()


func apply_block(dir: int, bs: int, push: float, chip: float) -> void:
	var d: int = history[history.size() - 1]
	crouching = d == 1
	hp = maxf(0.0, hp - chip)
	trail_delay = 20
	set_state("blockstun")
	stun = bs
	vel.x = dir * push
	facing = -dir
	move = {}


func apply_hit(dir: int, dmg: float, hs: int, push: float, kd: bool, air_reset: bool = false) -> void:
	if state != "juggle":
		no_tech = false
		rise_buf = 0   # a two-button press made before being knocked into the air does not count
	rise_kind = ""
	roll_caught = false
	hp = maxf(0.0, hp - dmg)
	trail_delay = 30
	hit_flash = 3
	combo += 1
	move = {}
	facing = -dir
	if hp <= 0.0 and not no_ko:
		set_state("ko")
		airborne = true
		vel = Vector2(dir * 3.0, -6.5)
		pos.y = minf(pos.y, -1.0)
		return
	if air_reset:
		set_state("air_reset")
		airborne = true
		vel = Vector2(dir * AIR_RESET_VEL.x, AIR_RESET_VEL.y)
		pos.y = minf(pos.y, -1.0)
		return
	if airborne or kd or state == "juggle":
		set_state("juggle")
		airborne = true
		vel = Vector2(dir * 2.4, -6.0 if kd else -4.5)
		pos.y = minf(pos.y, -1.0)
		return
	set_state("hitstun")
	stun = hs
	vel.x = dir * push


## Frame meter category for this frame:
## 0 neutral, 1 startup, 2 active, 3 recovery, 4 hit/block stun, 5 jump, 6 knockdown
func frame_code() -> int:
	match state:
		"attack":
			var s: int = move["s"]
			var a: int = move["a"]
			if move_t <= s:
				return 1
			if move_t <= s + a:
				return 2
			return 3
		"land", "roll_caught":
			return 3
		"hitstun", "blockstun", "air_reset":
			return 4
		"air", "prejump":
			return 5
		"juggle", "down", "getup", "ko", "ko_down":
			return 6
		"throw":
			return 2
		"thrown":
			return 4
		"dash_f", "dash_b", "qstep":
			return 5
	return 0


# ------------------------------------------------------------------ drawing

## The picture steps of the move ([last move_t, pose] ...): the character's own (data["anims"]) or the move's. Drawing only.
func _anim() -> Array:
	var own: Dictionary = data.get("anims", {})
	return own[move_name] if own.has(move_name) else move.get("anim", [])


func pose_name() -> String:
	match state:
		"idle":
			if guarding:
				return "block"
			return "idle" if int(anim_t / 24.0) % 2 == 0 else "idle2"
		"walk":
			if guarding:
				return "block"
			return "walk1" if int(anim_t / 8.0) % 2 == 0 else "walk2"
		"crouch":
			return "cblock" if guarding else "crouch"
		"air":
			return "jump_up" if vel.y < -3.0 else "jump"
		"attack":
			var s: int = move["s"]
			var a: int = move["a"]
			for step in _anim():
				if move_t <= int(step[0]):
					return step[1]
			if move_t <= s:
				return move["p1"]
			if move_t <= s + a or airborne:
				return move["p2"]
			return move.get("p3", move["p1"])
		"hitstun":
			return "churt" if crouching else "hurt"
		"blockstun":
			return "cblock" if crouching else "block"
		"juggle", "ko", "air_reset":
			return "air_hurt"
		"down":
			if rise_kind == "back" or rise_kind == "fwd":
				if state_t > roll_start_t and state_t <= ROLL_END:
					return "roll"
				return "crouch" if state_t > ROLL_END else "down"
			return "down"
		"ko_down":
			return "down"
		"prejump":
			return "crouch"
		"roll_caught":
			return "hurt"
		"getup", "land":
			return "crouch"
		"win":
			return "win"
		"throw":
			if state_t < 5:
				return "throw_hold"
			return "toss_b" if throw_back else "toss_f"
		"thrown":
			return "air_hurt" if pos.y < -10.0 else "hurt"
		"dash_f", "dash_b":
			return state
		"qstep":
			var mv := _qstep_mv()
			if mv < 1:
				return "crouch"   # windup: sinks low before the burst
			if mv <= STEP_FRAMES:
				return "dash_b" if step_back else "dash_f"
			return "idle"
	return "idle"


## ---- high-detail renderer (world units; 0.25 unit = 1 screen pixel when zoomed) ----

const LIGHT := Vector2(0.45, -0.89)   # sunset light from upper right



func _colors(white: bool) -> Dictionary:
	var keys := ["gi", "gi_dark", "skin", "skin_dark", "hair", "band", "belt"]
	var c := {}
	for k in keys:
		c[k] = Color(0.97, 0.97, 1.0) if white else pal[k]
		# (TIME STOP: the frozen fighter keeps its colours; main greys the background instead)
	return c


## The skeleton the picture is chosen by. While a blow can land it is the fully extended pose: hitstop freezes the
## screen on that frame, and the blended one has only come about 60% of the way by then (drawing only).
func shown_pose(pose: PackedVector2Array) -> PackedVector2Array:
	# a move with "anim" steps through its pictures one by one (the blend would lag behind a fast swing)
	var steps := _anim()
	if state == "attack" and not steps.is_empty() and move_t > int(steps[0][0]):
		return _pose()
	if state == "attack" and move_t > int(move["s"]) and move_t <= int(move["s"]) + int(move["a"]):
		return _pose()
	return pose


## Pixel art version (OPTIONS > GRAPHICS). false = this character has no sprite sheet, draw the parts instead.
func _draw_sprite(ci: CanvasItem, origin: Vector2, pose: PackedVector2Array) -> bool:
	var sh := Sprites.sheet(data["name"])
	if sh.is_empty():
		return false
	var turn := -1.0
	if is_rolling():
		var kk := clampf(float(state_t - roll_start_t) / float(ROLL_END - roll_start_t), 0.0, 1.0)
		turn = kk * kk * (3.0 - 2.0 * kk)
		if rise_kind != "fwd":
			turn = 1.0 - turn
	pose = shown_pose(pose)
	# walking moves pos directly (vel stays 0), so the lever tells which way it goes
	var back := state == "walk" and not history.is_empty() and int(history[history.size() - 1]) == 4
	var i := Sprites.pick(sh, pose_name(), pose, anim_t, back, turn)
	Sprites.blit(ci, origin, facing, sh, i, Sprites.texture(data["name"], sh, i, pal, "white" if hit_flash > 0 else ""))
	return true


## A PHANTOM STEP afterimage: the skeleton as thick translucent strokes in the fighter's effect colour.
func draw_ghost(ci: CanvasItem, origin: Vector2, g: Dictionary) -> void:
	var pose: PackedVector2Array = g["pose"]
	if pose.size() < 11:
		return
	var a := 0.42 * (1.0 - float(g["t"]) / 11.0)
	var col: Color = pal["fx"]
	col.a = a
	if Config.pixel_art or data.has("sprite_only"):
		var sh := Sprites.sheet(data["name"])
		if not sh.is_empty():
			var i := Sprites.pick(sh, "dash_b" if step_back else "dash_f", pose, 0)
			Sprites.blit(ci, origin, int(g["f"]), sh, i, Sprites.texture(data["name"], sh, i, pal, "flat"), col)
			return
	var f := float(g["f"])
	var j: Array[Vector2] = []
	for v in pose:
		j.append(origin + Vector2(v.x * f, v.y))
	for b in [[0, 1], [1, 5], [5, 6], [0, 9], [9, 10], [0, 7], [7, 8], [1, 3], [3, 4]]:
		ci.draw_line(j[b[0]], j[b[1]], col, 6.0)
	ci.draw_circle(j[2], 6.5, col)


func draw(ci: CanvasItem, origin: Vector2, frame: int) -> void:
	var pose := _pose()
	if draw_pose.size() == pose.size():
		pose = draw_pose
	if (Config.pixel_art or data.has("sprite_only")) and _draw_sprite(ci, origin, pose):
		return
	var f := float(facing)
	var j: Array[Vector2] = []
	for v in pose:
		j.append(origin + Vector2(v.x * f, v.y))
	var c := _colors(hit_flash > 0)
	var hurt := state in ["hitstun", "juggle", "ko", "down", "ko_down", "air_reset"]
	var sleeve: bool = data["sleeves"]
	var gi: Color = c["gi"]
	var gid: Color = c["gi_dark"]
	var skin: Color = c["skin"]
	var skind: Color = c["skin_dark"]

	# --- back arm
	_limb(ci, j[1], j[5], j[6], 5.6, 4.8, 4.6, 3.6, gid if sleeve else skind, skind)
	if sleeve:
		_sleeve(ci, j[5], j[6], gid)
	else:
		_band_on(ci, j[5], j[6], c["band"].darkened(0.25))
	_fist(ci, j[6], skind, f)
	# --- back leg
	var b_ankle := j[10].lerp(j[9], 0.16)
	var f_ankle := j[8].lerp(j[7], 0.16)
	_limb(ci, j[0], j[9], b_ankle, 9.0, 7.2, 7.2, 5.6, gid, gid)
	_cuff(ci, j[9], b_ankle, gid)
	_foot(ci, j[10], skind, f)
	# --- torso
	_torso(ci, j[0], j[1], f, c, frame)
	# --- front leg
	_limb(ci, j[0], j[7], f_ankle, 9.0, 7.2, 7.2, 5.6, gi, gi)
	_fold(ci, j[0], j[7], gi)
	_cuff(ci, j[7], f_ankle, gi)
	_foot(ci, j[8], skin, f)
	# --- head
	_head(ci, j[2], j[1], f, c, frame, hurt)
	# --- front arm
	_limb(ci, j[1], j[3], j[4], 5.6, 4.8, 4.6, 3.6, gi if sleeve else skin, skin)
	if sleeve:
		_sleeve(ci, j[3], j[4], gi)
	else:
		_band_on(ci, j[3], j[4], c["band"])
	_fist(ci, j[4], skin, f)


# ---- primitives

func _quad(ci: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized()
	var pts := PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5])
	ci.draw_primitive(pts, PackedColorArray([col, col, col, col]), PackedVector2Array())


func _taper(ci: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	_quad(ci, a, b, wa, wb, col)
	ci.draw_circle(a, wa * 0.5, col)
	ci.draw_circle(b, wb * 0.5, col)


func _shade(ci: CanvasItem, a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.01:
		return
	var n := Vector2(-d.y, d.x).normalized()
	if n.dot(LIGHT) < 0.0:
		n = -n
	var a2 := a + d * 0.06
	var b2 := b - d * 0.06
	_quad(ci, a2 - n * wa * 0.3, b2 - n * wb * 0.3, wa * 0.36, wb * 0.36, col.darkened(0.28))
	_quad(ci, a2 + n * wa * 0.22, b2 + n * wb * 0.22, wa * 0.22, wb * 0.22, col.lightened(0.2))
	_quad(ci, a2 + n * wa * 0.36, b2 + n * wb * 0.36, px, px, col.lightened(0.42))


func _limb(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, wa: float, wb: float, wb2: float, wc: float,
		col1: Color, col2: Color) -> void:
	_taper(ci, a, b, wa + px * 2.0, wb + px * 2.0, OUTLINE)
	_taper(ci, b, c, wb2 + px * 2.0, wc + px * 2.0, OUTLINE)
	_taper(ci, a, b, wa, wb, col1)
	_taper(ci, b, c, wb2, wc, col2)
	_shade(ci, a, b, wa, wb, col1)
	_shade(ci, b, c, wb2, wc, col2)


## Rolled gi sleeve just past the elbow.
func _sleeve(ci: CanvasItem, elbow: Vector2, hand: Vector2, col: Color) -> void:
	var e2 := elbow.lerp(hand, 0.38)
	_taper(ci, elbow, e2, 5.6 + px * 2.0, 5.4 + px * 2.0, OUTLINE)
	_taper(ci, elbow, e2, 5.6, 5.4, col)
	_shade(ci, elbow, e2, 5.6, 5.4, col)


## Wrist wrap.
func _band_on(ci: CanvasItem, elbow: Vector2, hand: Vector2, col: Color) -> void:
	var a := hand.lerp(elbow, 0.42)
	var b := hand.lerp(elbow, 0.2)
	_quad(ci, a, b, 4.6 + px * 2.0, 4.4 + px * 2.0, OUTLINE)
	_quad(ci, a, b, 4.6, 4.4, col)
	_quad(ci, a.lerp(b, 0.5), b, 4.4, 4.4, col.lightened(0.25))


## Trouser hem above the ankle.
func _cuff(ci: CanvasItem, knee: Vector2, foot: Vector2, col: Color) -> void:
	var a := knee.lerp(foot, 0.72)
	var b := knee.lerp(foot, 0.86)
	_quad(ci, a, b, 7.4 + px * 2.0, 7.6 + px * 2.0, OUTLINE)
	_quad(ci, a, b, 7.4, 7.6, col.darkened(0.12))
	_quad(ci, a, a.lerp(b, px * 1.4), 7.4, 7.4, col.lightened(0.12))


## Cloth crease on the thigh.
func _fold(ci: CanvasItem, hip: Vector2, knee: Vector2, col: Color) -> void:
	var d := knee - hip
	var n := Vector2(-d.y, d.x).normalized()
	var p := hip.lerp(knee, 0.55)
	ci.draw_line(p + n * 1.5, p - n * 2.0 + d * 0.15, col.darkened(0.35), px)
	ci.draw_line(p + n * 2.5 + d * 0.2, p + d * 0.32, col.darkened(0.3), px)


func _fist(ci: CanvasItem, p: Vector2, col: Color, f: float) -> void:
	ci.draw_circle(p, 2.8 + px, OUTLINE)
	ci.draw_circle(p, 2.8, col)
	ci.draw_circle(p + Vector2(0.6 * f, -0.8), 1.4, col.lightened(0.18))
	ci.draw_line(p + Vector2(1.4 * f, -1.8), p + Vector2(1.4 * f, 1.6), col.darkened(0.32), px)
	ci.draw_line(p + Vector2(-0.4 * f, 1.4), p + Vector2(1.2 * f, 1.4), col.darkened(0.25), px)


func _foot(ci: CanvasItem, p: Vector2, col: Color, f: float) -> void:
	var rel := [Vector2(-2.2, 0.6), Vector2(-2.4, -2.4), Vector2(1.2, -3.6), Vector2(4.6, -2.4),
		Vector2(7.2, -1.0), Vector2(7.2, 0.6)]
	var pts := PackedVector2Array()
	for r in rel:
		pts.append(p + Vector2(r.x * f, r.y))
	var out := PackedVector2Array()
	for r in rel:
		var e: Vector2 = r + (r - Vector2(2.4, -1.4)).normalized() * px * 1.2
		out.append(p + Vector2(e.x * f, e.y))
	ci.draw_colored_polygon(out, OUTLINE)
	ci.draw_colored_polygon(pts, col)
	ci.draw_line(p + Vector2(-1.6 * f, -2.2), p + Vector2(2.0 * f, -3.0), col.lightened(0.2), px)
	ci.draw_line(p + Vector2(5.4 * f, -1.2), p + Vector2(5.4 * f, 0.4), col.darkened(0.3), px)


func _torso(ci: CanvasItem, hip: Vector2, chest: Vector2, f: float, c: Dictionary, frame: int) -> void:
	var gi: Color = c["gi"]
	var skin: Color = c["skin"]
	var skind: Color = c["skin_dark"]
	var belt: Color = c["belt"]
	var axis := chest - hip
	var ln := maxf(axis.length(), 0.01)
	var u := axis / ln
	var n := Vector2(-u.y, u.x)
	var left := [hip + n * 5.8, hip + axis * 0.35 + n * 5.4, hip + axis * 0.82 + n * 7.6, chest + u * 2.6 + n * 6.4]
	var right := [hip - n * 5.8, hip + axis * 0.35 - n * 5.4, hip + axis * 0.82 - n * 7.6, chest + u * 2.6 - n * 6.4]
	var poly := PackedVector2Array()
	for p in left:
		poly.append(p)
	for i in range(right.size() - 1, -1, -1):
		poly.append(right[i])
	# outline: same shape grown by one pixel
	var center := hip + axis * 0.5
	var grown := PackedVector2Array()
	for p in poly:
		grown.append(p + (p - center).normalized() * px * 1.4)
	ci.draw_colored_polygon(grown, OUTLINE)
	ci.draw_colored_polygon(poly, gi)
	# side shading
	var ln_side := n if n.dot(LIGHT) > 0.0 else -n
	_quad(ci, hip + axis * 0.1 - ln_side * 4.2, chest - ln_side * 5.4, 2.6, 3.2, gi.darkened(0.28))
	_quad(ci, hip + axis * 0.15 + ln_side * 4.4, chest + ln_side * 5.8, 1.2, 1.6, gi.lightened(0.22))
	if data["sleeves"]:
		# crossed gi lapels with chest showing
		var top := chest + u * 2.4
		ci.draw_colored_polygon(PackedVector2Array([top + n * 3.0, top - n * 3.0, chest - u * 5.5]), skin)
		ci.draw_line(top + n * 3.2, hip + u * 3.0 - n * 2.6, gi.darkened(0.35), px * 1.4)
		ci.draw_line(top - n * 3.2, chest - u * 5.5, gi.darkened(0.35), px * 1.4)
		ci.draw_line(top + n * 3.6, chest - u * 4.0 + n * 0.5, gi.lightened(0.3), px)
		ci.draw_line(chest - u * 2.0, chest - u * 3.4 + n * 1.0, skind, px)
	else:
		# open vest: bare chest and abs
		var top := chest + u * 2.4
		ci.draw_colored_polygon(PackedVector2Array([top + n * 4.2, top - n * 4.2, hip + u * 5.0 - n * 1.4, hip + u * 5.0 + n * 1.4]), skin)
		var pec := chest - u * 2.6
		ci.draw_line(pec + n * 3.4, pec + n * 0.3 + u * 0.4, skind, px * 1.4)
		ci.draw_line(pec - n * 3.4, pec - n * 0.3 + u * 0.4, skind, px * 1.4)
		ci.draw_line(chest - u * 3.4, hip + u * 5.4, skind, px)
		for k in 2:
			var ab := chest - u * (5.6 + k * 2.6)
			ci.draw_line(ab + n * 1.6, ab - n * 1.6, skind, px)
		ci.draw_line(top + n * 3.8, pec + n * 3.0 + u * 1.0, skin.lightened(0.2), px)
	# belt with knot and tails
	var b0 := hip + u * 2.4
	_quad(ci, b0 - n * 6.4, b0 + n * 6.4, 3.4 + px * 2.0, 3.4 + px * 2.0, OUTLINE)
	_quad(ci, b0 - n * 6.0, b0 + n * 6.0, 3.0, 3.0, belt)
	_quad(ci, b0 - n * 6.0 + u * 0.8, b0 + n * 6.0 + u * 0.8, px * 1.4, px * 1.4, belt.lightened(0.3))
	var knot := b0 + Vector2(1.6 * f, 0.0)
	var sway := sin(frame * 0.2 + idx) * 1.2
	for t in 2:
		var tip := knot + Vector2((-1.2 + t * 2.4 + sway) * f, 6.5 - t * 0.6)
		_taper(ci, knot, tip, 1.6 + px * 2.0, 1.2 + px * 2.0, OUTLINE)
		_taper(ci, knot, tip, 1.6, 1.2, belt)
	ci.draw_circle(knot, 1.3 + px, OUTLINE)
	ci.draw_circle(knot, 1.3, belt.lightened(0.15))


func _head(ci: CanvasItem, h: Vector2, chest: Vector2, f: float, c: Dictionary, frame: int, hurt: bool) -> void:
	var skin: Color = c["skin"]
	var skind: Color = c["skin_dark"]
	var hair: Color = c["hair"]
	var band: Color = c["band"]
	# neck
	var neck_top := h + Vector2(-0.4 * f, 4.0)
	_taper(ci, chest, neck_top, 4.6 + px * 2.0, 4.0 + px * 2.0, OUTLINE)
	_taper(ci, chest, neck_top, 4.6, 4.0, skin)
	_quad(ci, chest, neck_top, 1.6, 1.4, skind)
	var face_c := h + Vector2(1.4 * f, 1.2)
	var chin := h + Vector2(3.2 * f, 4.0)
	# spikes (TORA)
	var spikes: Array = []
	if data["hair"] == "spiky":
		for i in 6:
			var ang := deg_to_rad(-170.0 + i * 26.0)
			var base := h + Vector2(cos(ang) * 4.5 * f, sin(ang) * 4.5)
			var dirv := Vector2(cos(ang) * f, sin(ang)).rotated(-0.5 * f) * (6.5 + (i % 2) * 2.0)
			spikes.append([base, base + dirv + Vector2(-2.0 * f, -1.0)])
		for s in spikes:
			_taper(ci, s[0], s[1], 4.0 + px * 2.0, 0.4 + px * 2.0, OUTLINE)
	else:
		# short hair tufts at the back
		for i in 3:
			var base := h + Vector2((-4.0 - i * 0.6) * f, -3.0 + i * 2.6)
			spikes.append([base, base + Vector2(-3.4 * f, 0.8 + i * 0.8)])
		for s in spikes:
			_taper(ci, s[0], s[1], 3.0 + px * 2.0, 0.4 + px * 2.0, OUTLINE)
	ci.draw_circle(h, 6.1 + px, OUTLINE)
	ci.draw_circle(chin, 2.2 + px, OUTLINE)
	for s in spikes:
		_taper(ci, s[0], s[1], 4.0 if data["hair"] == "spiky" else 3.0, 0.4, hair)
	ci.draw_circle(h, 6.1, hair)
	ci.draw_circle(face_c, 4.9, skin)
	ci.draw_circle(chin, 2.2, skin)
	# cheek shadow and highlight
	ci.draw_circle(face_c + Vector2(-1.6 * f, 1.6), 2.0, skin.darkened(0.1))
	ci.draw_circle(face_c + Vector2(1.6 * f, -1.4), 1.4, skin.lightened(0.12))
	# fringe
	var fringe := PackedVector2Array([h + Vector2(-2.0 * f, -6.2), h + Vector2(5.6 * f, -4.0),
		h + Vector2(4.8 * f, -2.0), h + Vector2(2.6 * f, -3.0), h + Vector2(1.0 * f, -2.2)])
	ci.draw_colored_polygon(fringe, hair)
	for s in spikes:
		_quad(ci, s[0], s[0].lerp(s[1], 0.7), 0.8, 0.3, hair.lightened(0.35))
	ci.draw_arc(h + Vector2(-0.5 * f, -0.5), 5.0, -PI * 0.85 if f > 0 else -PI * 0.65, -PI * 0.35 if f > 0 else -PI * 0.15, 8, hair.lightened(0.3), px * 1.4)
	# ear
	ci.draw_circle(h + Vector2(-0.8 * f, 1.0), 1.1 + px, OUTLINE)
	ci.draw_circle(h + Vector2(-0.8 * f, 1.0), 1.1, skind)
	# eye, brow, nose, mouth
	var ex := h.x + 3.6 * f
	if hurt:
		ci.draw_line(Vector2(ex - 1.2, h.y - 0.6), Vector2(ex + 1.2, h.y + 0.4), OUTLINE, px * 1.4)
		ci.draw_rect(Rect2(h.x + (3.6 if f > 0 else -5.0), h.y + 2.6, 1.4, 1.2), OUTLINE)
	else:
		ci.draw_rect(Rect2(ex - 1.0, h.y - 0.8, 2.0, 1.4), Color(0.97, 0.95, 0.9))
		ci.draw_rect(Rect2(ex + (0.2 if f > 0 else -0.9), h.y - 0.8, 0.7, 1.4), OUTLINE)
		ci.draw_line(Vector2(h.x + 3.4 * f, h.y + 3.3), Vector2(h.x + 5.0 * f, h.y + 3.0), skind.darkened(0.3), px)
	ci.draw_line(h + Vector2(1.8 * f, -2.4), h + Vector2(4.9 * f, -1.5), hair.darkened(0.4), px * 2.0)
	ci.draw_line(h + Vector2(5.8 * f, -0.2), h + Vector2(6.3 * f, 1.5), skind, px * 1.4)
	# headband with fluttering tails
	var b1 := h + Vector2(-6.3 * f, -2.0)
	var b2 := h + Vector2(5.9 * f, -3.6)
	_quad(ci, b1, b2, 2.0 + px * 2.0, 2.0 + px * 2.0, OUTLINE)
	_quad(ci, b1, b2, 2.0, 2.0, band)
	_quad(ci, b1 + Vector2(0, -0.5), b2 + Vector2(0, -0.5), px, px, band.lightened(0.35))
	var wave := sin(frame * 0.3 + idx * 2.0) * 2.0
	var knot := h + Vector2(-6.0 * f, -2.0)
	for t in 2:
		var tip := knot + Vector2((-7.0 - t * 2.0) * f, 2.0 + t * 3.0 + (wave if t == 0 else -wave))
		_taper(ci, knot, tip, 1.8 + px * 2.0, 1.0 + px * 2.0, OUTLINE)
		_taper(ci, knot, tip, 1.8, 1.0, band)
	ci.draw_circle(knot, 1.0 + px, OUTLINE)
	ci.draw_circle(knot, 1.0, band.darkened(0.2))
