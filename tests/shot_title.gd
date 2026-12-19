extends SceneTree
var main
var n := 0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://") + "tests/shots/")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 30:
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://") + "tests/shots/title_new.png")
		return true
	return false
