extends SceneTree
const Loc = preload("res://scripts/loc.gd")
var main
var done := false
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	if done:
		return true
	done = true
	main.set_physics_process(false)
	main.training = true
	main.vs_cpu = true
	for c2 in 2:
		main._start_match(0, c2)
		for l in 4:
			Loc.set_lang(l)
			var out := []
			for i in [0, 12, 13, 14, 15, 16, 17, 18]:
				out.append(main.tr.choice_label("rev_move", i))
			print("dummy %s lang %d: %s" % [main.chars[c2]["name"], l, " | ".join(out)])
	Loc.set_lang(0)
	return true
