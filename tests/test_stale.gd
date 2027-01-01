extends SceneTree
## 前の試合の変数をわざと変な値にしてから同じ試合を始め、開始時の状態に残るものを調べる（通信の照合と同じ state_hash）
var main
var n := 0
func _st() -> Dictionary:
	main.vs_cpu = false
	main.demo = false
	main.training = false
	main.next_seed = 77
	main._start_match(0, 1, 0, 0)
	return main.save_state()
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
	if n < 4:
		return false
	main.set_physics_process(false)
	var a := _st()
	var ha: int = main.state_hash(a)
	var left := []
	for k in a["main"]:
		var v = main.get(k)
		if v is int or v is float:
			_st()
			main.set(k, v + 3)
			var b := _st()
			if var_to_str(b["main"][k]) != var_to_str(a["main"][k]):
				left.append(k)
	main.tech_at = 4
	print("STALE left over: ", left, " / hash same after CPU throw: ", main.state_hash(_st()) == ha)
	return true
