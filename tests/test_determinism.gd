extends SceneTree
# 決定性の調査: 同じシードで CPU 同士の試合を2回動かし、毎フレームの状態が一致するかを見る。
# さらに「見た目だけの乱数（画面揺れ・エフェクト）を余分に引いた」場合に、試合の中身がずれないか（2026-12-20 に sim_rng で分離）を見る。
# 期待値: first diff frame はすべて -1（一致）。
var main
var n := 0
const FRAMES := 3000
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _state() -> String:
	var s := "%s %d %d %d|" % [main.mode, main.round_num, main.timer, main.projectiles.size()]
	for f in [main.p1, main.p2]:
		s += "%s %s %d %.4f,%.4f %.3f %.3f %.3f %d|" % [f.state, f.move_name, f.move_t, f.pos.x, f.pos.y,
			f.hp, f.meter, f.meter2, f.wins]
	return s
## extra_at: frame at which one extra global randf() is drawn (as a screen shake / effect would); -1 = none
func _run(extra_at: int) -> Array:
	seed(12345)
	main.demo = true
	main.vs_cpu = true
	main.training = false
	main._start_match(0, 1)
	var out := []
	for i in FRAMES:
		if i == extra_at:
			randf()
		main._update_game()
		out.append(_state().hash())
	return out
func _first_diff(a: Array, b: Array) -> int:
	for i in a.size():
		if a[i] != b[i]:
			return i
	return -1
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	main.set_physics_process(false)
	main._poll()
	var a := _run(-1)
	var end_a := _state()
	var b := _run(-1)
	print("DET same seed twice: first diff frame = %d (of %d)" % [_first_diff(a, b), FRAMES])
	print("DET end state: %s" % end_a)
	var c := _run(300)
	print("DET one extra cosmetic randf() at frame 300: first diff frame = %d" % _first_diff(a, c))
	# effects only: does clearing the effect list change the match?
	seed(12345)
	main._start_match(0, 1)
	var d := []
	for i in FRAMES:
		main.effects.clear()
		main._update_game()
		d.append(_state().hash())
	print("DET effects cleared every frame: first diff frame = %d" % _first_diff(a, d))
	# the match seed alone decides the match: same next_seed with a different global seed
	var s0: int = main.match_seed
	seed(12345)
	main._start_match(0, 1)
	var seed_a: int = main.match_seed
	seed(999)
	main.next_seed = seed_a
	var e := []
	main._start_match(0, 1)
	for i in FRAMES:
		randf()   # cosmetic rolls every frame (screen shake, petals...)
		main._update_game()
		e.append(_state().hash())
	print("DET replay from match_seed with other global seed + cosmetic rolls: first diff frame = %d (seed used %s)" % [_first_diff(a, e), main.match_seed == seed_a])
	return true
