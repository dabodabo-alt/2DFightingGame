extends SceneTree
# 試合後の再戦メニューの画面（日本語と英語）。--headless なしで動かす
const Loc = preload("res://scripts/loc.gd")
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		main.vs_cpu = true
		main._start_match(0, 1)
		main.p1.wins = 2
		main.mode = "matchend"
		main.mode_t = 0
		main.set_physics_process(false)
	if n > 3 and n < 120:
		main.mode_t += 1
		main.queue_redraw()
		main._redraw_world()
	if n == 110:
		main.end_idx = 1
		Loc.lang = 1
	if n == 118:
		root.get_texture().get_image().save_png("res://tests/shots/rematch_ja.png")
		Loc.lang = 0
	if n == 125:
		root.get_texture().get_image().save_png("res://tests/shots/rematch_en.png")
		return true
	if n >= 118:
		main.queue_redraw()
	return false
