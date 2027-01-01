extends RefCounted
## Simple CPU opponent. Produces the same input dictionary a human player would
## (six attack buttons: lp mp hp lk mk hk, plus "special" / "str" shortcuts for special moves).

const STEP_RATE := 0.3     # chance to PHANTOM STEP through an incoming fireball when it has two stocks (times skill)
const TS_RATE := 0.15      # chance to cancel a landed normal into TIME STOP with three stocks (times skill)
const SUB_RATE := 0.02     # chance per block-stun frame to use RESET STRIKE when it has a stock (times skill)
const JG_RATE := 0.25      # share of its guards that are just guards (times skill)

var skill := 0.65          # 0.0 (easy) .. 1.0 (hard)
## all of the CPU's chance rolls; main hands it the match RNG (`sim_rng`) so a match replays from its seed
var rng := RandomNumberGenerator.new()
var hold := 0
var plan := {}
var handled_serial := -1
var handled_proj := -1


func _neutral() -> Dictionary:
	return {"x": 0, "y": 0, "special": "", "str": "m", "dash": "", "jg": false,
		"lp": false, "mp": false, "hp": false, "lk": false, "mk": false, "hk": false}


func _set_plan(p: Dictionary, frames: int) -> void:
	plan = p
	hold = frames


## Pick a strength: up close lights are favoured (fast), further out mediums and heavies (reach).
func _strength(dist: float) -> String:
	var r := rng.randf()
	if dist < 34.0:
		return "l" if r < 0.55 else ("m" if r < 0.85 else "h")
	if dist < 50.0:
		return "l" if r < 0.25 else ("m" if r < 0.7 else "h")
	return "l" if r < 0.1 else ("m" if r < 0.5 else "h")


func _special(inp: Dictionary, name: String) -> void:
	inp["special"] = name
	var r := rng.randf()
	inp["str"] = "l" if r < 0.3 else ("m" if r < 0.7 else "h")


## Characters without a fireball (data["specials"] has "slide"): what to cancel a landed normal into.
func _rush_confirm(me, inp: Dictionary) -> Dictionary:
	if rng.randf() >= 0.6 * skill:
		return inp
	if me.meter >= 100.0 and rng.randf() < 0.3:
		_special(inp, "super")
	elif me.meter >= 50.0 and rng.randf() < 0.25:
		_special(inp, "super2")
	else:
		var r := rng.randf()
		_special(inp, "fireball" if r < 0.6 else ("upper" if r < 0.8 else "slide"))
		if me.move_name.ends_with("lp") or me.move_name.ends_with("lk"):
			inp["str"] = "l"   # only the light versions are fast enough after a light normal
	return inp


## The same characters away from the opponent: close in with dashes and lunges. {} = nothing special this frame.
func _rush_approach(me, opp, inp: Dictionary, dist: float, fwd: int) -> Dictionary:
	var r := rng.randf()
	if dist > 150.0:
		if r < 0.10:
			inp["dash"] = "f"
		else:
			_set_plan({"x": fwd}, rng.randi_range(8, 20))
		return inp
	if me.meter >= 100.0 and not opp.airborne and r < 0.01:
		_special(inp, "super")
	elif r < 0.02 + 0.01 * skill:
		_special(inp, "fireball")
		inp["str"] = "h" if dist > 110.0 else ("m" if dist > 80.0 else "l")
	elif r < 0.05:
		_special(inp, "slide")
		inp["str"] = "h" if dist > 100.0 else ("m" if dist > 80.0 else "l")
	elif r < 0.062 and dist < 95.0:
		_special(inp, "flip")
	elif r < 0.10:
		inp["dash"] = "f"
	else:
		return {}
	return inp


func think(me, opp, projectiles: Array) -> Dictionary:
	var inp := _neutral()
	var dx: float = opp.pos.x - me.pos.x
	var dist := absf(dx)
	var fwd := 1 if dx >= 0.0 else -1

	var rusher: bool = me.data.has("specials")

	# wakeup: pick a rise once per knockdown (the frame after landing)
	if me.state == "down":
		if int(me.state_t) == 0:
			var w := rng.randf()
			if w < 0.3:
				inp["rise"] = "quick"
			elif w < 0.55:
				inp["rise"] = "back"
			elif w < 0.55 + 0.2 * skill:
				inp["rise"] = "fwd"
		return inp

	# jump-in: attack on the way down
	if me.state == "air":
		if not me.air_attacked and dist < 58.0 and me.vel.y > -1.5:
			# right above or already past the opponent: j.MK, the cross-up
			var over: bool = dist < 18.0 or fwd != int(me.facing)
			inp["mk" if over else ["mk", "hk", "hp"][rng.randi() % 3]] = true
		return inp

	# confirm a landed normal into a special
	if me.state == "attack" and me.move_hit and (me.move_name.begins_with("st_") or me.move_name.begins_with("cr_")):
		if me.meter2 >= 99.9 and rng.randf() < TS_RATE * skill:
			inp["hp"] = true   # TIME STOP cancel (22 + HP+HK; the CPU skips the motion with inp["ts"])
			inp["hk"] = true
			inp["ts"] = true
			return inp
		if rusher:
			return _rush_confirm(me, inp)
		if rng.randf() < 0.3 * skill:
			_special(inp, "upper" if (me.projectile_out or rng.randf() < 0.4) else "fireball")
		return inp

	# stop a lunge halfway now and then, to throw or go low instead
	if rusher and me.state == "attack" and str(me.move_name).begins_with("rush_") and int(me.move_t) == int(me.move["s"]) - 3:
		if dist < 60.0 and rng.randf() < 0.12 * skill:
			inp["mk"] = true
		return inp

	# RESET STRIKE (HP+HK) from block stun, or as a wakeup reversal
	if me.meter2 >= 33.3:
		var wake: bool = me.state == "getup" and int(me.state_t) == 12
		if (me.state == "blockstun" and rng.randf() < SUB_RATE * skill) or (wake and rng.randf() < 0.25 * skill):
			inp["hp"] = true
			inp["hk"] = true
			return inp
	if not me.is_actionable():
		hold = 0
		return inp

	# incoming projectile
	for pr in projectiles:
		if pr["owner"] == me:
			continue
		var rel: float = float(pr["x"]) - me.pos.x
		if rel * float(pr["vx"]) < 0.0 and absf(rel) < 150.0 and int(pr["id"]) != handled_proj:
			handled_proj = int(pr["id"])
			if me.meter2 >= 66.6 and absf(rel) < 110.0 and rng.randf() < STEP_RATE * skill:
				inp["mp"] = true
				inp["mk"] = true
				inp["x"] = fwd
				return inp
			if rusher and dist < 125.0 and rng.randf() < 0.45 * skill:
				_special(inp, "slide")   # under the fireball
				inp["str"] = "h" if dist > 95.0 else "m"
				return inp
			var roll := rng.randf()
			if roll < 0.3 * skill + 0.1:
				_set_plan({"x": fwd, "y": -1}, 1)
			elif roll < 0.85:
				_set_plan({"x": -fwd, "y": 0, "jg": rng.randf() < JG_RATE * skill}, 34)

	# incoming attack: try to block
	if opp.state == "attack" and int(opp.move_serial) != handled_serial and dist < 115.0:
		handled_serial = int(opp.move_serial)
		if rng.randf() < skill * 0.85:
			var low: bool = opp.move.get("lvl", "mid") == "low"
			var high: bool = opp.move.get("lvl", "mid") == "high"
			# a grounded overhead sometimes fools it into crouching
			var fooled: bool = high and not opp.airborne and rng.randf() < 0.35
			var until: int = int(opp.move["s"]) + int(opp.move["a"]) - int(opp.move_t) + 2
			_set_plan({"x": -fwd, "y": 1 if (low or fooled or (not high and rng.randf() < 0.4)) else 0,
				"jg": rng.randf() < JG_RATE * skill, "read": rng.randf() < 0.3 + 0.5 * skill}, maxi(20, until))

	# anti-air: rising uppercut or crouching heavy punch
	if opp.airborne and not (opp.state in ["juggle", "ko", "air_reset"]) and dist < 78.0 and dist > 12.0 and opp.vel.y > -2.5:
		if rng.randf() < 0.07 * skill:
			if rng.randf() < 0.6:
				_special(inp, "upper")
			else:
				inp["y"] = 1
				inp["hp"] = true
			hold = 0
			return inp

	# punish a whiffed attack with a sweep
	if opp.state == "attack" and not opp.airborne and dist < 64.0 and hold <= 0:
		var recov: bool = int(opp.move_t) > int(opp.move["s"]) + int(opp.move["a"])
		if recov and rng.randf() < 0.25 * skill:
			inp["y"] = 1
			inp["hk"] = true
			return inp

	if hold > 0:
		hold -= 1
		inp["x"] = plan.get("x", 0)
		# a jump attack crossing over: guard the new side only if it reads the cross-up
		if plan.has("read") and plan["read"] and opp.airborne and int(plan["x"]) != 0:
			inp["x"] = -fwd
		inp["y"] = plan.get("y", 0)
		inp["jg"] = plan.get("jg", false)
		return inp

	# super when charged
	if me.meter >= 100.0 and dist < (130.0 if rusher else 220.0) and not me.projectile_out and rng.randf() < 0.012:
		_special(inp, "super")
		return inp
	# level 1 super (1 stock) up close, more often against a jump
	if me.meter >= 50.0 and dist < 70.0 and rng.randf() < (0.05 if opp.airborne else 0.006) * skill:
		_special(inp, "super2")
		return inp

	if rusher and dist > 62.0:
		var go := _rush_approach(me, opp, inp, dist, fwd)
		if not go.is_empty():
			return go
	var r := rng.randf()
	if dist > 170.0:
		if r < 0.025 + 0.02 * skill and not me.projectile_out:
			_special(inp, "fireball")
		elif r < 0.04:
			_set_plan({"x": fwd, "y": -1}, 1)
		else:
			_set_plan({"x": fwd}, rng.randi_range(10, 30))
	elif dist > 62.0:
		if r < 0.02 and not me.projectile_out and not rusher:
			_special(inp, "fireball")
		elif r < 0.03:
			inp["dash"] = "f"
		elif r < 0.035:
			_set_plan({"x": fwd, "y": -1}, 1)
		elif r < 0.12:
			_set_plan({"x": -fwd}, rng.randi_range(6, 16))
		elif r < 0.55:
			_set_plan({"x": fwd}, rng.randi_range(8, 20))
		else:
			_set_plan({}, rng.randi_range(4, 12))
	else:
		# throw a grounded opponent who is standing still or blocking
		if dist < 30.0 and not opp.airborne and (opp.state == "idle" or opp.state == "crouch" or opp.guarding) and rng.randf() < 0.05 * skill:
			inp["lp"] = true
			inp["lk"] = true
			return inp
		# overhead against someone crouching
		if opp.crouching and not opp.airborne and dist < 50.0 and rng.randf() < 0.03 * skill:
			inp["x"] = fwd
			inp["mp"] = true
			return inp
		if r < 0.10 + 0.08 * skill:
			var st := _strength(dist)
			var a := rng.randf()
			if a < 0.3:
				inp[st + "p"] = true
			elif a < 0.55:
				inp[st + "k"] = true
			elif a < 0.75:
				inp["y"] = 1
				inp[st + "p"] = true
			else:
				inp["y"] = 1
				inp[st + "k"] = true
		elif r < 0.13:
			inp["dash"] = "b"
		elif r < 0.16:
			_set_plan({"x": -fwd}, 10)
		elif r < 0.19:
			_set_plan({"x": -fwd, "y": 1}, 12)
		else:
			_set_plan({}, 3)
	return inp
