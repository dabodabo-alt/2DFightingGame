extends SceneTree
## Unit test for DUMMY GUARD = GUARD FROM 2ND HIT (training.gd). Run with --headless --path <project> -s <this file>

class MockF:
	var airborne := false
	var pos := Vector2.ZERO
	var state := "idle"
	var move := {}
	var projectile_out := false
	var actionable := true
	func is_actionable() -> bool:
		return actionable

var fails := 0

func check(name: String, cond: bool) -> void:
	print(("PASS " if cond else "FAIL ") + name)
	if not cond:
		fails += 1

func _init() -> void:
	var TR = load("res://scripts/training.gd")
	var tr = TR.new()
	tr.settings["guard"] = 3
	var me := MockF.new()
	me.pos = Vector2(100, 0)
	var opp := MockF.new()
	opp.pos = Vector2(60, 0)   # opponent on the left -> guarding = hold right (+1)

	# 1) first attack: not armed, dummy does not guard
	opp.state = "attack"
	opp.move = {"lvl": "mid"}
	var inp: Dictionary = tr.dummy_input(me, opp)
	check("first hit is not guarded", int(inp["x"]) == 0)

	# 2) the dummy gets hit -> armed; in hitstun it can't act, stays armed
	tr.on_hit(1, 3.0, 1.0)
	me.actionable = false
	opp.state = "idle"
	for i in 100:
		tr.dummy_input(me, opp)
	check("stays armed during long hitstun/knockdown", tr.guard_armed)

	# 3) recovers, next attack (not a combo) is guarded
	me.actionable = true
	opp.state = "attack"
	inp = tr.dummy_input(me, opp)
	check("next attack after recovering is guarded", int(inp["x"]) == 1)

	# 4) low attacks are blocked crouching
	opp.move = {"lvl": "low"}
	inp = tr.dummy_input(me, opp)
	check("low attack guarded crouching", int(inp["x"]) == 1 and int(inp["y"]) == 1)

	# 5) quiet for 59 frames: still armed; at 60 frames: disarmed
	opp.state = "idle"
	for i in 59:
		tr.dummy_input(me, opp)
	check("still armed after 59 quiet frames", tr.guard_armed)
	tr.dummy_input(me, opp)
	check("disarmed after 60 quiet frames", not tr.guard_armed)
	opp.state = "attack"
	opp.move = {"lvl": "mid"}
	inp = tr.dummy_input(me, opp)
	check("first hit of a new exchange is not guarded", int(inp["x"]) == 0)

	# 6) other modes unchanged
	tr.settings["guard"] = 1
	inp = tr.dummy_input(me, opp)
	check("ALL still guards", int(inp["x"]) == 1)
	tr.settings["guard"] = 0
	tr.on_hit(1, 3.0, 1.0)
	inp = tr.dummy_input(me, opp)
	check("OFF never guards", int(inp["x"]) == 0)

	print("RESULT: " + ("ALL PASS" if fails == 0 else str(fails) + " FAILED"))
	quit(fails)
