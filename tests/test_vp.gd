extends SceneTree

var vp: SubViewport
var painter: Node2D
var n := 0


func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	painter = Node2D.new()
	painter.draw.connect(func(): painter.draw_rect(Rect2(8, 8, 40, 40), Color.RED); print("painted"))
	vp.add_child(painter)
	root.add_child(vp)


func _process(_d: float) -> bool:
	n += 1
	if n in [1, 2, 3, 5, 10]:
		var img := vp.get_texture().get_image()
		print("frame ", n, " px=", img.get_pixel(20, 20), " corner=", img.get_pixel(1, 1), " size=", img.get_size())
		var rimg := root.get_texture().get_image()
		print("   root px=", rimg.get_pixel(5, 5), " size=", rimg.get_size())
	return n > 10
