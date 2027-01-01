extends RefCounted
## KINTANA (whale shark beastman): his own move table. Same fields as Fighter.MOVES (see there), plus:
##   sp      special move: can be cancelled into TIME STOP on contact
##   dash    [from, to, speed] moves forward on move frames from+1 .. to, until it connects or reaches the opponent
##   step    [move frame, speed] one push forward that dies away (like 6+MP)
##   launch  [vx, vy] leaves the ground on move frame `launch_t` (default s + 1); `landing` = landing recovery
##   hurt    hurtbox [x, y, w, h] while the move is out (grounded)
##   pull    [frames, speed, range] drags a grounded opponent in during the first frames
##   next    [move, delay] goes on to that move `delay` frames after the active frames, if this one connected (hit or block)
##   go      goes on to `next` even when it missed
##   string  follow-up of a guarded hit: an opponent still in block stun keeps guarding by itself
##   cost    power gauge used; `lvl_s` = super level (for the announcement)
## Moves that are not here (throw, TIME STOP, RESET STRIKE) come from Fighter.MOVES: they are common to everyone.

const MOVES := {
	# --- standing punches: a quick jab, a stepping straight, a headbutt.
	# Jabs are +4 and MP +4 on hit on purpose: MP steps forward, so at +5 or more (or jabs at +5) it links into itself for ever
	"st_lp": {"s": 2, "a": 3, "r": 6, "p1": "lp1", "p2": "lp2", "box": [10, -59, 21, 10],
		"dmg": 2.5, "hs": 11, "bs": 10, "push": 2.2, "lvl": "mid", "stop": 6},
	"st_mp": {"s": 4, "a": 3, "r": 12, "p1": "mp1", "p2": "mp2", "box": [12, -56, 24, 13], "step": [3, 2.0],
		"dmg": 5.5, "hs": 17, "bs": 14, "push": 3.0, "lvl": "mid", "stop": 8},
	"st_hp": {"s": 7, "a": 4, "r": 18, "p1": "hp1", "p2": "hp2", "box": [14, -54, 26, 20], "step": [6, 2.4],
		"dmg": 8.5, "hs": 24, "bs": 18, "push": 4.5, "lvl": "mid", "stop": 11},
	# --- standing kicks: shin kick, side kick, tail swing (his longest normal)
	"st_lk": {"s": 3, "a": 3, "r": 10, "p1": "lk1", "p2": "lk2", "box": [12, -28, 22, 12],
		"dmg": 3, "hs": 14, "bs": 10, "push": 2.5, "lvl": "mid", "stop": 6},
	"st_mk": {"s": 6, "a": 3, "r": 16, "p1": "hk1", "p2": "mk2", "box": [14, -47, 27, 13],
		"dmg": 5.5, "hs": 20, "bs": 14, "push": 3.5, "lvl": "mid", "stop": 8},
	"st_hk": {"s": 10, "a": 4, "r": 20, "p1": "tail1", "p2": "tail2", "box": [18, -48, 33, 22],
		"dmg": 9, "hs": 26, "bs": 19, "push": 5.5, "lvl": "mid", "stop": 11},
	# --- overhead (6+MP): rears up and bites down
	"ov_mp": {"s": 19, "a": 3, "r": 17, "p1": "ov1", "p2": "ov2", "p3": "ov3", "box": [10, -58, 30, 34], "step": [18, 3.0],
		"dmg": 6, "hs": 23, "bs": 14, "push": 3.0, "lvl": "high", "stop": 9},
	# --- crouching punches: jab, body blow, rising fin
	"cr_lp": {"s": 2, "a": 2, "r": 7, "p1": "crouch", "p2": "clp2", "box": [12, -40, 18, 10],
		"dmg": 2.5, "hs": 11, "bs": 10, "push": 2.2, "lvl": "mid", "stop": 6, "crouch": true},
	"cr_mp": {"s": 4, "a": 3, "r": 13, "p1": "crouch", "p2": "cmp2", "box": [14, -40, 22, 13], "step": [3, 1.6],
		"dmg": 5.5, "hs": 18, "bs": 16, "push": 3.0, "lvl": "mid", "stop": 8, "crouch": true},
	"cr_hp": {"s": 5, "a": 5, "r": 24, "p1": "crouch", "p2": "chp2", "box": [0, -82, 25, 36],
		"dmg": 8.5, "hs": 22, "bs": 19, "push": 4.0, "lvl": "mid", "stop": 11, "crouch": true},
	# --- crouching kicks (low): toe kick, sliding kick, tail sweep
	"cr_lk": {"s": 2, "a": 2, "r": 9, "p1": "crouch", "p2": "clk2", "box": [12, -11, 21, 11],
		"dmg": 2, "hs": 12, "bs": 9, "push": 2.2, "lvl": "low", "stop": 6, "crouch": true},
	"cr_mk": {"s": 5, "a": 3, "r": 13, "p1": "chk1", "p2": "cmk2", "box": [12, -12, 29, 12], "step": [4, 1.6],
		"dmg": 5, "hs": 16, "bs": 12, "push": 3.0, "lvl": "low", "stop": 8, "crouch": true},
	"cr_hk": {"s": 7, "a": 4, "r": 23, "p1": "ctail1", "p2": "ctail2", "box": [12, -18, 38, 18],
		"dmg": 8.5, "hs": 20, "bs": 14, "push": 3.0, "lvl": "low", "stop": 10, "kd": true, "crouch": true},
	# --- jumping attacks: j.MK (belly press) crosses up, j.HK (tail slam) is the longest and never does
	"j_lp": {"s": 2, "a": 7, "r": 0, "p1": "jlp", "p2": "jlp", "box": [10, -51, 20, 11],
		"dmg": 4, "hs": 14, "bs": 10, "push": 2.0, "lvl": "high", "stop": 6, "air": true},
	"j_mp": {"s": 5, "a": 5, "r": 0, "p1": "jump", "p2": "jmp", "box": [10, -50, 24, 14],
		"dmg": 6, "hs": 17, "bs": 12, "push": 2.5, "lvl": "high", "stop": 8, "air": true},
	"j_hp": {"s": 6, "a": 5, "r": 0, "p1": "jump", "p2": "jhp", "box": [10, -42, 26, 22],
		"dmg": 8, "hs": 20, "bs": 14, "push": 3.0, "lvl": "high", "stop": 10, "air": true},
	"j_lk": {"s": 2, "a": 8, "r": 0, "p1": "jump", "p2": "jlk", "box": [4, -38, 20, 18],
		"dmg": 4, "hs": 14, "bs": 10, "push": 2.0, "lvl": "high", "stop": 6, "air": true},
	"j_mk": {"s": 5, "a": 7, "r": 0, "p1": "jump", "p2": "jmk", "box": [-22, -36, 52, 16], "cross": true,
		"dmg": 6, "hs": 17, "bs": 12, "push": 2.5, "lvl": "high", "stop": 8, "air": true},
	"j_hk": {"s": 7, "a": 6, "r": 0, "p1": "jtail1", "p2": "jtail2", "box": [16, -42, 29, 26],
		"dmg": 8, "hs": 20, "bs": 14, "push": 3.0, "lvl": "high", "stop": 10, "air": true},

	# --- TIDE RUSH (236P): swims in low and punches. Kick during the approach = rush_stop
	"rush_l": {"s": 10, "a": 4, "r": 17, "p1": "rush2", "p2": "rush3", "anim": [[3, "rush1"], [10, "rush2"], [20, "rush3"], [99, "idle"]],
		"sp": true, "dash": [3, 11, 5.4], "box": [8, -54, 34, 24],
		"dmg": 7, "hs": 23, "bs": 17, "push": 3.5, "lvl": "mid", "stop": 9, "chip": 1.0},
	"rush_m": {"s": 15, "a": 4, "r": 18, "p1": "rush2", "p2": "rush3", "anim": [[4, "rush1"], [15, "rush2"], [26, "rush3"], [99, "idle"]],
		"sp": true, "dash": [4, 16, 6.2], "box": [8, -54, 34, 24],
		"dmg": 8, "hs": 24, "bs": 15, "push": 3.5, "lvl": "mid", "stop": 10, "chip": 1.0},
	"rush_h": {"s": 21, "a": 5, "r": 21, "p1": "rush2", "p2": "rush3", "anim": [[5, "rush1"], [21, "rush2"], [34, "rush3"], [99, "idle"]],
		"sp": true, "dash": [5, 23, 6.6], "box": [8, -54, 34, 24],
		"dmg": 10, "hs": 30, "bs": 15, "push": 4.0, "lvl": "mid", "stop": 12, "chip": 1.5, "kd": true},
	"rush_stop": {"s": 1, "a": 1, "r": 7, "p1": "rstop", "p2": "rstop", "p3": "rstop"},

	# --- REEF GLIDE (236K): belly slide, low, goes under fireballs
	"slide_l": {"s": 11, "a": 5, "r": 17, "p1": "slide1", "p2": "slide2", "anim": [[5, "slide1"], [21, "slide2"], [99, "crouch"]],
		"sp": true, "dash": [4, 16, 4.0], "box": [10, -16, 32, 16], "hurt": [-24, -28, 50, 28], "crouch": true,
		"dmg": 5.5, "hs": 22, "bs": 15, "push": 3.0, "lvl": "low", "stop": 8, "chip": 1.0},
	"slide_m": {"s": 13, "a": 6, "r": 19, "p1": "slide1", "p2": "slide2", "anim": [[5, "slide1"], [25, "slide2"], [99, "crouch"]],
		"sp": true, "dash": [4, 19, 4.8], "box": [10, -16, 32, 16], "hurt": [-24, -28, 50, 28], "crouch": true,
		"dmg": 6.5, "hs": 24, "bs": 15, "push": 3.0, "lvl": "low", "stop": 9, "chip": 1.0, "kd": true},
	"slide_h": {"s": 15, "a": 7, "r": 21, "p1": "slide1", "p2": "slide2", "anim": [[5, "slide1"], [29, "slide2"], [99, "crouch"]],
		"sp": true, "dash": [4, 22, 5.6], "box": [10, -16, 32, 16], "hurt": [-24, -28, 50, 28], "crouch": true,
		"dmg": 7.5, "hs": 24, "bs": 15, "push": 3.5, "lvl": "low", "stop": 10, "chip": 1.0, "kd": true},

	# --- SKY BREACH (623P): leaping headbutt, invincible at the start
	"breach_l": {"s": 1, "a": 10, "r": 0, "p1": "crouch", "p2": "up2", "launch": [1.9, -6.2], "landing": 10, "sp": true, "upper": true,
		"box": [2, -84, 32, 66], "dmg": 10, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 10, "kd": true, "inv": 5, "chip": 1.0},
	"breach_m": {"s": 2, "a": 12, "r": 0, "p1": "crouch", "p2": "up2", "launch": [2.5, -7.0], "landing": 14, "sp": true, "upper": true,
		"box": [2, -86, 34, 68], "dmg": 12, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 11, "kd": true, "inv": 7, "chip": 1.0},
	"breach_h": {"s": 3, "a": 14, "r": 0, "p1": "crouch", "p2": "up2", "launch": [3.1, -7.8], "landing": 15, "sp": true, "upper": true,
		"box": [2, -88, 36, 70], "dmg": 13.5, "hs": 30, "bs": 14, "push": 2.0, "lvl": "mid", "stop": 12, "kd": true, "inv": 9, "chip": 1.5},

	# --- TAIL WHEEL (214K): forward flip, the tail comes down as an overhead. Slow enough to see
	"flip_l": {"s": 20, "a": 9, "r": 0, "p1": "flip3", "p2": "flip4", "anim": [[4, "crouch"], [9, "flip1"], [14, "flip2"], [19, "flip3"], [99, "flip4"]],
		"sp": true, "launch": [1.5, -5.0], "launch_t": 5, "landing": 9, "box": [8, -40, 30, 46],
		"dmg": 6.5, "hs": 19, "bs": 11, "push": 2.5, "lvl": "high", "stop": 9, "chip": 1.0},
	"flip_m": {"s": 22, "a": 9, "r": 0, "p1": "flip3", "p2": "flip4", "anim": [[6, "crouch"], [11, "flip1"], [16, "flip2"], [21, "flip3"], [99, "flip4"]],
		"sp": true, "launch": [2.3, -5.0], "launch_t": 7, "landing": 9, "box": [8, -40, 30, 46],
		"dmg": 7, "hs": 19, "bs": 11, "push": 2.5, "lvl": "high", "stop": 9, "chip": 1.0},
	"flip_h": {"s": 24, "a": 9, "r": 0, "p1": "flip3", "p2": "flip4", "anim": [[8, "crouch"], [13, "flip1"], [18, "flip2"], [23, "flip3"], [99, "flip4"]],
		"sp": true, "launch": [3.1, -5.0], "launch_t": 9, "landing": 9, "box": [8, -40, 30, 46],
		"dmg": 7.5, "hs": 19, "bs": 11, "push": 2.5, "lvl": "high", "stop": 9, "chip": 1.0},

	# --- DEEP GULP (236236K, 1 stock): sucks the opponent in, bites, then launches them with the tail
	"gulp1": {"s": 12, "a": 3, "r": 36, "p1": "gulp1", "p2": "gulp2", "p3": "gulp2", "pull": [12, 6.0, 130.0], "inv": 12,
		"cost": 50, "lvl_s": 1, "super": true, "next": ["gulp2", 3], "box": [4, -60, 36, 44],
		"dmg": 5, "hs": 40, "bs": 26, "push": 0.5, "lvl": "mid", "stop": 10, "chip": 1.0},
	"gulp2": {"s": 5, "a": 4, "r": 36, "p1": "tail1", "p2": "gtail", "p3": "gtail", "super": true, "string": true,
		"box": [2, -88, 46, 84], "dmg": 18, "hs": 30, "bs": 16, "push": 3.0, "lvl": "mid", "stop": 14, "kd": true, "hard": true, "chip": 2.0},

	# --- STAR TIDE (236236P, 2 stocks): an invincible charge into a five hit rush
	"star1": {"s": 5, "a": 12, "r": 44, "p1": "rush2", "p2": "rush2", "p3": "rstop", "dash": [0, 17, 6.8], "inv": 12,
		"cost": 100, "lvl_s": 2, "super": true, "next": ["star2", 1], "box": [2, -56, 36, 40],
		"dmg": 3.5, "hs": 34, "bs": 28, "push": 0.6, "lvl": "mid", "stop": 6, "chip": 0.8},
	"star2": {"s": 4, "a": 3, "r": 20, "p1": "lp1", "p2": "rush3", "dash": [0, 4, 5.0], "super": true, "string": true, "go": true, "next": ["star3", 1],
		"box": [2, -62, 40, 44], "dmg": 3.5, "hs": 34, "bs": 28, "push": 0.6, "lvl": "mid", "stop": 6, "chip": 0.8},
	"star3": {"s": 4, "a": 3, "r": 20, "p1": "mp1", "p2": "mp2", "dash": [0, 4, 5.0], "super": true, "string": true, "go": true, "next": ["star4", 1],
		"box": [2, -62, 40, 44], "dmg": 3.5, "hs": 34, "bs": 28, "push": 0.6, "lvl": "mid", "stop": 6, "chip": 0.8},
	"star4": {"s": 5, "a": 3, "r": 20, "p1": "tail1", "p2": "tail2", "dash": [0, 4, 4.0], "super": true, "string": true, "go": true, "next": ["star5", 2],
		"box": [2, -62, 46, 44], "dmg": 3.5, "hs": 38, "bs": 32, "push": 0.6, "lvl": "mid", "stop": 7, "chip": 0.8},
	"star5": {"s": 9, "a": 4, "r": 38, "p1": "rush1", "p2": "sfin", "p3": "sfin", "dash": [4, 10, 6.0], "super": true, "string": true,
		"box": [2, -66, 48, 52], "dmg": 21, "hs": 30, "bs": 26, "push": 5.0, "lvl": "mid", "stop": 16, "kd": true, "hard": true, "chip": 1.5},
}

## Special moves by the name the CPU and the training dummy use -> his move (strength letter added where it ends with "_")
const SPECIALS := {"fireball": "rush_", "upper": "breach_", "slide": "slide_", "flip": "flip_", "super": "star1", "super2": "gulp1"}
