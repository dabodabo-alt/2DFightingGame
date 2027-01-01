extends SceneTree
## CPU 同士を何試合も戦わせて、勝ち数・1試合の平均フレーム・使った技を数える。引数: -- c1=2 c2=0 games=8 seed=1
var main
var n := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	n += 1
	if n < 3:
		return false
	var o := {"c1": 2, "c2": 0, "games": 8, "seed": 1}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			o[kv[0]] = int(kv[1])
	main.set_physics_process(false)
	main._poll()
	for k in main.gk:
		main.gk[k] = false
	var wins := [0, 0, 0]
	var used := {}
	var hit := {}
	var frames := 0
	for g in o["games"]:
		main.demo = true
		main.vs_cpu = true
		main.training = false
		main.next_seed = int(o["seed"]) * 1000 + g
		# 左右の有利を消すため、1試合ごとに1P側と2P側を入れ替える
		var swap: bool = g % 2 == 1
		main._start_match(o["c2"] if swap else o["c1"], o["c1"] if swap else o["c2"], 0, 1)
		main.rp_recording = false
		var me = main.p2 if swap else main.p1
		var op = main.p1 if swap else main.p2
		var last := -1
		var t := 0
		while main.mode != "matchend" and t < 20000:
			t += 1
			main._update_game()
			if me.state == "attack" and me.move_serial != last:
				last = me.move_serial
				used[me.move_name] = int(used.get(me.move_name, 0)) + 1
			if me.state == "attack" and me.move_hit and not hit.get("s%d" % last, false):
				hit["s%d" % last] = true
				hit[me.move_name] = int(hit.get(me.move_name, 0)) + 1
		hit = hit.duplicate()
		for k in hit.keys():
			if str(k).begins_with("s") and str(k).substr(1).is_valid_int():
				hit.erase(k)
		frames += t
		wins[0 if me.wins > op.wins else (1 if op.wins > me.wins else 2)] += 1
	var line := []
	var ks := used.keys()
	ks.sort()
	for k in ks:
		line.append("%s %d/%d" % [k, int(hit.get(k, 0)), used[k]])
	print("CPUBAL %s vs %s: wins %d - %d (draw %d), avg %d frames" % [main.chars[o["c1"]]["name"], main.chars[o["c2"]]["name"], wins[0], wins[1], wins[2], frames / int(o["games"])])
	print("CPUBAL touched/used: ", ", ".join(line))
	return true
