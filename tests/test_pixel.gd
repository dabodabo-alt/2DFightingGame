extends SceneTree
## ドット絵: 全ポーズにコマがあるか、描く計算の時間、絵の切り替えで試合の結果が変わらないか
const Config = preload("res://scripts/config.gd")
const Sprites = preload("res://scripts/sprites.gd")
const Poses = preload("res://scripts/poses.gd")
var main

func _run(pixel: bool, c1 := 0) -> Array:
	Config.pixel_art = pixel
	main.next_seed = 4242
	main.demo = true
	main._start_match(c1, 1, 0, 0)
	main.set_physics_process(false)
	var out := []
	for i in 1500:
		main._update_game()
		if main.mode == "matchend":
			break
		for f in main.fighters:
			if pixel:
				var sh: Dictionary = Sprites.sheet(f.data["name"])
				Sprites.pick(sh, f.pose_name(), f.draw_pose, f.anim_t)
			out.append([f.pos, f.hp, f.state, f.meter])
	return out

func _process(_d: float) -> bool:
	if main == null:
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		return false
	for nm in ["REN", "TORA", "PAMUO"]:
		var t := Time.get_ticks_usec()
		var sh: Dictionary = Sprites.sheet(nm)
		var load_ms := (Time.get_ticks_usec() - t) / 1000.0
		var missing := []
		var set_name := "pamuo" if nm == "PAMUO" else ("ren" if nm == "REN" else "")   # PAMUO は専用の骨格（poses_pamuo.gd）
		for p in (Poses.SETS["pamuo"] if nm == "PAMUO" else Poses.RAW.merged(Poses.SETS.get(set_name, {}))):
			var pose := Poses.get_pose(p, set_name)
			var i := Sprites.pick(sh, p, pose, 0)
			var fr: Dictionary = sh["frames"][i]
			if not p.begins_with("walk") and Sprites._dist(fr["j"], pose) > 40.0:
				missing.append(p)
		t = Time.get_ticks_usec()
		for i in sh["frames"].size():
			Sprites.texture(nm, sh, i, main.chars[0]["pals"][0])
		var tex_ms := (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		for r in 200:
			Sprites.pick(sh, "idle", Poses.get_pose("hk1"), r)
		print("%s frames %d missing %s load %.1f ms, texture avg %.2f ms, pick %.3f ms" % [nm, sh["frames"].size(), str(missing), load_ms, tex_ms / sh["frames"].size(), (Time.get_ticks_usec() - t) / 200000.0])
	var a := _run(true)
	var b := _run(false)
	print("frames compared %d / %d, same match with and without pixel art: %s" % [a.size(), b.size(), str(a == b)])
	a = _run(true, 2)
	b = _run(false, 2)
	print("PAMUO: frames compared %d / %d, same match with and without pixel art: %s" % [a.size(), b.size(), str(a == b)])
	return true
