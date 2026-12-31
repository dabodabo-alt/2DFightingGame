extends "res://scripts/stage_layers.gd"
## "Neon Rooftop" stage: the roof of a tower in a future megacity on a rainy night. Skyline full of lit windows,
## flickering signs, a video wall, air traffic, a crowd with umbrellas, and a wet floor that mirrors the lights.

const CYAN := Color("38e8f8")
const PINK := Color("ff3f9c")
const VIOLET := Color("9a5cff")
const LIME := Color("b8f84a")
const AMBER := Color("ffb440")

## Signs on the middle buildings: [x, y, text, dot size, colour, vertical, flicker (0 steady, 1 faulty, 2 blinking)]
const SIGNS := [
	[33.0, 96.0, "NOVA", 1.5, 0, true, 0],
	[112.0, 128.0, "24H", 2.0, 1, false, 2],
	[205.0, 84.0, "VOLT", 1.5, 3, true, 1],
	[394.0, 112.0, "ARCADE", 1.5, 4, false, 0],
	[484.0, 92.0, "ZERO", 1.5, 1, true, 0],
	[561.0, 126.0, "BAR 77", 1.0, 0, false, 1],
	[640.0, 100.0, "LUX", 2.0, 2, true, 0],
]
const SCREEN := Rect2(262, 98, 62, 36)
const COLS := [Color("38e8f8"), Color("ff3f9c"), Color("9a5cff"), Color("b8f84a"), Color("ffb440")]


func _build() -> void:
	for k in 2:   # light trail of a flying car: thins out and fades
		var img := Image.create_empty(64, 9, false, Image.FORMAT_RGBA8)
		for x in 64:
			var u := (x + 0.5) / 64.0
			for y in 9:
				if absf(y - 4.0) <= 4.5 * (1.0 - u):
					img.set_pixel(x if k == 0 else 63 - x, y, Color(1, 1, 1, 0.75 * (1.0 - u)))
		layers[["tail_r", "tail_l"][k]] = img
	_build_sky_img()
	_build_skyline()
	_build_towers()
	fan_y = 195.0
	fan_gap = Vector2(8.0, 12.0)
	_build_fans(33)
	_build_props()
	_build_floor_rows()


func _build_sky_img() -> void:
	var img := Image.create_empty(W * S, 200 * S, false, Image.FORMAT_RGBA8)
	_paint_sky(img, [Color("07061a"), Color("0e0b2c"), Color("1a1244"), Color("2c1a60"), Color("4a2478"), Color("74307e"), Color("a84480")], 196.0)
	# low clouds lit from below by the city
	for cl in [[28, -20, 220, 9.0], [44, 170, 260, 12.0], [70, 330, 210, 9.0], [86, 20, 190, 8.0], [18, 380, 160, 7.0]]:
		var cy: float = float(cl[0]) * S
		var x0 := int(cl[1]) * S
		var cw := int(cl[2]) * S
		for x in range(maxi(x0, 0), mini(x0 + cw, W * S)):
			var u := float(x - x0) / cw
			var th := float(cl[3]) * S * sin(u * PI) * (0.65 + 0.35 * sin(x * 0.035 + cy)) * (0.85 + 0.15 * sin(x * 0.17))
			for y in range(maxi(0, int(cy - th * 0.7)), int(cy + th * 0.3) + 1):
				var v := clampf((y - (cy - th * 0.7)) / maxf(th, 1.0), 0.0, 1.0)
				if 0.35 + 0.6 * v > _dither(x, y):
					_blend(img, x, y, Color("241a52").lerp(Color("8c3c8c"), v * v), 0.6)
	layers["sky"] = img


func _windows(img: Image, rng: RandomNumberGenerator, r: Rect2, step: Vector2, sz: Vector2, on: float, cols: Array) -> void:
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		var floor_on := on * rng.randf_range(0.3, 1.5)
		while x + sz.x <= r.end.x:
			if rng.randf() < floor_on:
				var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
				_r(img, x, y, sz.x, sz.y, c.darkened(rng.randf_range(0.0, 0.45)))
			x += step.x
		y += step.y


func _build_skyline() -> void:
	var img := _layer(0.25)
	var w := img.get_width() / float(S)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for pass_ in 2:
		var body: Color = [Color("3a2468"), Color("261a50")][pass_]
		var x := X0 - 6.0
		while x < w:
			var bw := rng.randf_range(16.0, 34.0)
			var top := rng.randf_range(74.0, 128.0) + pass_ * 24.0
			_r(img, x, top, bw, H - top, body)
			_r(img, x, top, 0.5, H - top, body.lightened(0.2))
			match rng.randi_range(0, 3):
				0:
					_r(img, x + bw * 0.5, top - 14.0, 1.0, 14.0, body)
				1:
					_r(img, x + bw * 0.2, top - 5.0, bw * 0.6, 5.0, body)
				2:
					_fill(img, [Vector2(x, top), Vector2(x + bw, top - 9.0), Vector2(x + bw, top)], body)
			_windows(img, rng, Rect2(x + 2.0, top + 3.0, bw - 3.0, 100.0), Vector2(2.5, 4.0), Vector2(1.0, 1.5),
				0.30 + pass_ * 0.05, [Color("e88cc0"), Color("8cc8f0"), Color("ffd890"), Color("a88cf0")])
			x += bw + rng.randf_range(-3.0, 4.0)
	# the needle tower with its ring
	var tx := 330.0
	_fill(img, [Vector2(tx - 7, 200), Vector2(tx - 2, 70), Vector2(tx - 0.7, 30), Vector2(tx + 0.7, 30), Vector2(tx + 2, 70), Vector2(tx + 7, 200)], Color("5a3f9c"))
	_fill(img, [Vector2(tx - 15, 74), Vector2(tx - 10, 69), Vector2(tx + 10, 69), Vector2(tx + 15, 74), Vector2(tx + 8, 80), Vector2(tx - 8, 80)], Color("4a3488"))
	_r(img, tx - 14.0, 73.0, 28.0, 1.0, CYAN)
	_r(img, tx - 9.0, 76.5, 18.0, 0.5, PINK)
	for k in 9:
		_r(img, tx - 0.5, 86.0 + k * 9.0, 1.0, 4.0, Color("b8a8ff"))
	# street haze
	for y in range(118 * S, H * S):
		var a := clampf((float(y) / S - 118.0) / 72.0, 0.0, 1.0) * 0.72
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, c.lerp(Color("a03c88"), a))
	layers["far"] = img


func _build_towers() -> void:
	var img := _layer(0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# [x, top, width]
	var blds := [[-10, 104, 40], [44, 88, 52], [104, 120, 60], [170, 102, 30], [216, 76, 40], [254, 92, 78], [338, 128, 40],
		[386, 100, 76], [470, 84, 10], [496, 82, 50], [552, 116, 60], [618, 90, 18], [656, 98, 56]]
	for b in blds:
		var x := float(b[0])
		var top := float(b[1])
		var bw := float(b[2])
		var body := Color("150f30").lerp(Color("1d1640"), rng.randf())
		_r(img, x, top, bw, H - top, body)
		_r(img, x, top, bw, 1.0, Color("4a3a80"))
		_r(img, x + bw - 1.0, top, 0.5, H - top, Color("5a3488"))
		_r(img, x, top, 0.5, H - top, Color("2f6a90"))
		_windows(img, rng, Rect2(x + 4.0, top + 6.0, bw - 6.0, 90.0), Vector2(6.0, 7.0), Vector2(3.5, 3.0), 0.26,
			[Color("e0a868"), Color("6cb4d8"), Color("b06cc8"), Color("4a5c98")])
		# roof clutter
		var k := rng.randi_range(0, 2)
		if k == 0 and bw > 30.0:
			_r(img, x + 6.0, top - 9.0, 13.0, 7.0, body)
			_r(img, x + 7.0, top - 2.0, 1.0, 2.0, body)
			_r(img, x + 17.0, top - 2.0, 1.0, 2.0, body)
		elif k == 1:
			_r(img, x + bw * 0.6, top - 22.0, 1.0, 22.0, body)
			_r(img, x + bw * 0.6 - 3.0, top - 16.0, 7.0, 0.5, body)
			_r(img, x + bw * 0.6 - 2.0, top - 12.0, 5.0, 0.5, body)
		else:
			_r(img, x + 4.0, top - 4.0, bw * 0.4, 4.0, body)
	# pipes and a skybridge
	_r(img, 96.0, 150.0, 12.0, 6.0, Color("241a4c"))
	_r(img, 96.0, 151.5, 12.0, 1.5, Color("6cb4d8"))
	_r(img, 332.0, 154.0, 58.0, 7.0, Color("241a4c"))
	_r(img, 332.0, 156.0, 58.0, 2.0, Color("e0a868"))
	# sign boards (unlit tubes; the light itself is drawn live) and the frame of the video wall
	var lit := _layer(0.5)
	for s in SIGNS:
		var c: Color = COLS[s[4]]
		var n := (s[2] as String).length()
		var d: float = s[3]
		var sz := Vector2(5.0 * d, n * 8.5 * d - 1.5 * d) if s[5] else Vector2(n * 6.0 * d - d, 7.0 * d)
		var r := Rect2(Vector2(s[0], s[1]), sz).grow(3.0)
		_r(img, r.position.x, r.position.y, r.size.x, r.size.y, Color("0a0818"))
		_letters(img, s[0], s[1], s[2], d, c.darkened(0.72), s[5])
		_r(lit, r.position.x, r.position.y, r.size.x, 0.5, c)
		_r(lit, r.position.x, r.end.y - 0.5, r.size.x, 0.5, c)
		_r(lit, r.position.x, r.position.y, 0.5, r.size.y, c)
		_r(lit, r.end.x - 0.5, r.position.y, 0.5, r.size.y, c)
		_letters(lit, s[0], s[1], s[2], d, c.lightened(0.35), s[5])
	var f := SCREEN.grow(2.5)
	_r(img, f.position.x, f.position.y, f.size.x, f.size.y, Color("0a0818"))
	_r(img, f.position.x, f.position.y, f.size.x, 0.5, Color("6a5ca8"))
	layers["mid"] = img
	layers["signs"] = lit


func _paint_fan(img: Image, o: Vector2, k: int, up: bool) -> void:
	var z := Vector2.ZERO
	var coat: Color = [Color("1c1838"), Color("241a40"), Color("16203c"), Color("2c1836"), Color("1a1a2c")][k % 5]
	var trim: Color = COLS[k % 5]
	if k in [2, 6, 9]:   # clear umbrella with a lit rim
		trim = {2: CYAN, 6: PINK, 9: VIOLET}[k]
		_bar(img, o + Vector2(5, 9), o + Vector2(2, -13.5), 0.5, Color("a8b0d8"), z)
		var rim := [Vector2(-8, -5), Vector2(-7, -8.5), Vector2(-3.5, -11.5), Vector2(1, -12.5), Vector2(5.5, -11.5), Vector2(8.5, -8.5), Vector2(9.5, -5)]
		_fill(img, rim.map(func(v): return o + v), Color(trim.darkened(0.35), 0.5), z)
		for i in 6:
			_bar(img, o + rim[i], o + rim[i + 1], 0.75, trim, z)
		for i in 3:   # scalloped hem
			_bar(img, o + Vector2(-8 + i * 5.8, -5), o + Vector2(-5.1 + i * 5.8, -6.5), 0.75, trim, z)
			_bar(img, o + Vector2(-5.1 + i * 5.8, -6.5), o + Vector2(-2.2 + i * 5.8, -5), 0.75, trim, z)
		_bar(img, o + Vector2(1, -12.5), o + Vector2(-2.2, -5), 0.5, trim.darkened(0.2), z)
		_bar(img, o + Vector2(1, -12.5), o + Vector2(3.6, -5), 0.5, trim.darkened(0.2), z)
	elif up:
		_bar(img, o + Vector2(4, 8), o + Vector2(6.5, -5), 2.5, coat, z)
		_bar(img, o + Vector2(6.5, -4), o + Vector2(7.5, -12), 1.5, trim.lightened(0.4), z)   # light stick
	_fill(img, [o + Vector2(-3, 4), o + Vector2(3, 4), o + Vector2(5.5, 8), o + Vector2(6, 21), o + Vector2(-6, 21), o + Vector2(-5.5, 8)], coat, z)
	_bar(img, o + Vector2(5, 9), o + Vector2(5.3, 20), 0.5, trim.darkened(0.15), z)
	_bar(img, o + Vector2(-5.5, 8), o + Vector2(-3, 4.5), 0.5, Color("c060b0"), z)
	_disc(img, o, 3.4, Color("5c4058"), z)
	match k % 5:
		0:   # spiked hair
			_fill(img, [o + Vector2(-3.8, 0), o + Vector2(-4.5, -4), o + Vector2(-2, -3.5), o + Vector2(-1, -7), o + Vector2(1, -4), o + Vector2(3.5, -6), o + Vector2(3.8, 0), o + Vector2(0, -1.5)], PINK.darkened(0.25), z)
		1:   # hood
			_fill(img, [o + Vector2(-4, 4), o + Vector2(-4.2, -2), o + Vector2(0, -5), o + Vector2(4.2, -2), o + Vector2(4, 4), o + Vector2(2, 2), o + Vector2(2, -1.5), o + Vector2(-2, -1.5), o + Vector2(-2, 2)], coat.lightened(0.14), z)
		2:   # bob cut
			_fill(img, [o + Vector2(-4.2, 3), o + Vector2(-4, -2.5), o + Vector2(0, -4.6), o + Vector2(4, -2.5), o + Vector2(4.2, 3), o + Vector2(2.4, 3), o + Vector2(2, -1), o + Vector2(-2, -1), o + Vector2(-2.4, 3)], Color("2a7c98"), z)
		3:   # helmet
			_disc(img, o + Vector2(0, -0.5), 4.3, Color("343058"), z)
		4:   # cap
			_fill(img, [o + Vector2(-3.8, -0.5), o + Vector2(-3, -4), o + Vector2(3, -4), o + Vector2(3.8, -1.5), o + Vector2(6.5, -0.5)], Color("48406c"), z)
	if k in [3, 4, 8]:   # glowing visor
		_bar(img, o + Vector2(-3, 0.3), o + Vector2(3, 0.3), 1.5, trim, z)
	if k == 5:           # headphones
		_bar(img, o + Vector2(-4, -1), o + Vector2(-4, 1.5), 1.5, CYAN, z)
		_bar(img, o + Vector2(4, -1), o + Vector2(4, 1.5), 1.5, CYAN, z)


func _build_props() -> void:
	# railing (0.8): dark steel, glass panels and a light tube along the top
	var rail := _layer(0.8)
	var w := rail.get_width() / float(S)
	var x := X0
	while x < w:
		_r(rail, x, 201.0, 2.5, 14.0, Color("2a2448"))
		_r(rail, x, 201.0, 0.5, 14.0, Color("6a5ca8"))
		for y in int(9 * S):
			for px in range(int((x + 4.0 - X0) * S), int((x + 38.0 - X0) * S)):
				if px < rail.get_width():
					rail.set_pixel(px, 204 * S + y, Color(0.5, 0.62, 1.0, 0.16) if (px + y) % 24 < 5 else Color(0.2, 0.2, 0.45, 0.42))
		x += 42.0
	_r(rail, X0, 200.0, w, 3.0, Color("1a1634"))
	_r(rail, X0, 201.0, w, 1.0, CYAN)
	_r(rail, X0, 201.0, w, 0.5, Color("d0fcff"))
	_r(rail, X0, 213.0, w, 2.0, Color("120e26"))
	layers["rail"] = rail

	# props (0.9): light posts and ventilation units
	var img := _layer(0.9)
	for px in [28.0, 262.0, 496.0, 730.0]:
		_r(img, px - 2.0, 140.0, 4.0, 76.0, Color("17132c"))
		_r(img, px + 1.0, 140.0, 0.5, 76.0, Color("5a4c90"))
		_r(img, px - 5.0, 209.0, 10.0, 7.0, Color("17132c"))
		_r(img, px - 6.0, 134.0, 12.0, 7.0, Color("17132c"))
	for vx in [140.0, 392.0, 618.0]:
		_r(img, vx - 17.0, 188.0, 34.0, 28.0, Color("201a3a"))
		_r(img, vx - 17.0, 188.0, 34.0, 1.0, Color("6a5ca8"))
		_r(img, vx - 17.0, 188.0, 0.5, 28.0, Color("4a7ca8"))
		_disc(img, Vector2(vx - 6.0, 202.0), 8.5, Color("0c0a1a"))
		_disc(img, Vector2(vx - 6.0, 202.0), 7.5, Color("2c2450"))
		_disc(img, Vector2(vx - 6.0, 202.0), 6.5, Color("0c0a1a"))
		for k in 5:
			_r(img, vx + 6.0, 193.0 + k * 4.0, 8.0, 1.5, Color("0c0a1a"))
			_r(img, vx + 6.0, 194.5 + k * 4.0, 8.0, 0.5, Color("4a3c78"))
	layers["props"] = img


func _paint_row(img: Image, row: int, h: float) -> void:
	var w := img.get_width() / float(S)
	var base := Color("434270") if row % 2 == 0 else Color("3e3d69")
	_fr(img, 0, 0, w, h, base)
	_fr(img, 0, 0, w, 0.5, Color("222040"))
	_fr(img, 0, 0.5, w, 0.5, Color("7875b4"))
	var x := -fposmod((row / 2) * 27.0, 52.0)
	while x < w:
		_fr(img, x, 0, 0.5, h, Color("222040"))
		_fr(img, x + 0.5, 0.5, 0.5, h - 0.5, Color("5d5b92"))
		if row % 2 == 0:
			_fr(img, x + 3.0, h * 0.5, 1.0, 0.5, Color("8a88c4"))   # rivets
			_fr(img, x + 48.0, h * 0.5, 1.0, 0.5, Color("8a88c4"))
		x += 52.0
	# puddles: smooth, brighter patches
	for i in int(w / 2.0):
		var v := sin(i * 0.071 + row * 0.7) + sin(i * 0.029 + row * 1.1 + 2.0)
		if v > 0.95:
			_fr(img, i * 2.0, 0.5, 2.0, h - 0.5, Color("50528a") if v < 1.15 else Color("5c60a0"))
			if v > 1.3:
				_fr(img, i * 2.0, 1.0, 2.0, 0.5, Color("a8aee4"))
	# the hazard line painted along the back edge
	if row == 1:
		for i in int(w / 8.0):
			_fill(img, [Vector2(i * 8.0 + 2.0, 1.0), Vector2(i * 8.0 + 6.0, 1.0), Vector2(i * 8.0 + 4.0, h), Vector2(i * 8.0, h)], Color("a8803c"), Vector2.ZERO)


# ------------------------------------------------------------------ draw

## 0..1 light of a sign this frame.
func _sign_light(i: int, frame: int) -> float:
	match int(SIGNS[i][6]):
		1:   # a faulty tube: short dropouts now and then
			var slot := frame / 5 + i * 31
			if _hash(slot / 14 + i) > 0.55 and _hash(slot) > 0.55:
				return 0.15
		2:
			return 1.0 if frame % 80 < 56 else 0.1
	return 0.92 + 0.08 * sin(frame * 0.4 + i)


func draw(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	_upload()
	ci.draw_rect(Rect2(0, 0, W, H), Color("07061a"))
	_tex(ci, layers["sky"], Vector2(0, _px(cam_y * 0.15)))
	# search lights
	for k in 2:
		var a := sin(frame * 0.006 + k * 2.2) * 0.45 + (k * 0.3 - 0.15)
		var o := Vector2(120.0 + k * 250.0 - cam_x * 0.2, 190.0 + cam_y * 0.3)
		var d := Vector2(sin(a), -cos(a)) * 230.0
		var n := d.orthogonal().normalized() * 15.0
		var c := Color(0.7, 0.75, 1.0, 0.13)
		ci.draw_polygon(PackedVector2Array([o, o + d - n, o + d + n]), PackedColorArray([c, Color(c, 0.0), Color(c, 0.0)]))
	_draw_layer(ci, "far", cam_x, 0.25, _px(cam_y * 0.3))
	if frame % 70 < 35:
		ci.draw_rect(Rect2(_px(329.0 - cam_x * 0.25), _px(29.0 + cam_y * 0.3), 2.0, 2.0), Color("ff5060"))
	_traffic(ci, cam_x, cam_y, frame)
	_draw_layer(ci, "mid", cam_x, 0.5, _px(cam_y * 0.5))
	_video(ci, cam_x, cam_y, frame)
	_draw_signs(ci, cam_x, cam_y, frame)
	ci.draw_set_transform(Vector2(0, _px(cam_y * 0.85)), 0.0, Vector2.ONE)
	_fade(ci, Rect2(0, 168, W, 46), Color(0.55, 0.2, 0.6, 0.0), Color(0.55, 0.2, 0.6, 0.38))
	_draw_fans(ci, cam_x, frame)
	_draw_layer(ci, "rail", cam_x, 0.8, 0.0)
	_draw_layer(ci, "props", cam_x, 0.9, 0.0)
	var off := -_px(cam_x * 0.9)
	var i := 0
	for px in [28.0, 262.0, 496.0, 730.0]:
		var x: float = float(px) + off
		var c: Color = [PINK, CYAN][i % 2]
		i += 1
		if x < -60.0 or x > W + 60.0:
			continue
		ci.draw_rect(Rect2(x - 5.0, 135.5, 10.0, 4.0), c.lightened(0.5))
		ci.draw_rect(Rect2(x - 1.0, 146.0, 1.5, 58.0), c)
		ci.draw_rect(Rect2(x - 0.5, 146.0, 0.5, 58.0), c.lightened(0.6))
		_glow(ci, Vector2(x, 138), Vector2(44, 34), Color(c, 0.30))
		_glow(ci, Vector2(x, 176), Vector2(16, 44), Color(c, 0.22))
	for vx in [140.0, 392.0, 618.0]:
		var x: float = float(vx) + off - 6.0
		if x < -60.0 or x > W + 60.0:
			continue
		for b in 3:   # fan blades
			var d := Vector2.from_angle(frame * 0.17 + b * TAU / 3.0) * 6.0
			ci.draw_line(Vector2(x, 202) - d, Vector2(x, 202) + d, Color("453a78"), 1.5)
		for k in 4:   # steam
			var t := fposmod(frame * 0.009 + k * 0.25, 1.0)
			_glow(ci, Vector2(x + 14.0 + sin(t * 5.0 + k) * 5.0, 188.0 - t * 44.0), Vector2.ONE * (5.0 + t * 13.0), Color(0.72, 0.66, 0.9, 0.17 * (1.0 - t)))
	_draw_rows(ci, cam_x)
	_reflections(ci, cam_x, frame)
	# rain hitting the floor
	if _drops.is_empty():
		_drops.resize(26)
		_drops.fill(Vector3(-1, 0, 0))
	for k in 26:
		var life := 16
		var t := (frame + k * 7) % life
		var n := (frame + k * 7) / life * 53 + k * 17
		if _drops[k].x != n:   # a new drop: pick its place
			_drops[k] = Vector3(n, _hash(n) * 520.0, FLOOR_TOP + 3.0 + _hash(n + 1) * (H - FLOOR_TOP - 5.0))
		var y := _drops[k].z
		var par := 0.9 + 0.2 * (y - FLOOR_TOP) / float(H - FLOOR_TOP)
		var x := fposmod(_drops[k].y - cam_x * par, 520.0) - 20.0
		var r := 1.0 + t * 0.35
		var a := 0.5 * (1.0 - t / float(life))
		ci.draw_rect(Rect2(_px(x - r), _px(y), r * 2.0, 0.5), Color(0.75, 0.85, 1.0, a))
		if t < 5:
			ci.draw_rect(Rect2(_px(x), _px(y - 2.5 + t * 0.4), 0.5, 2.0), Color(0.85, 0.92, 1.0, 0.7))
	_fade(ci, Rect2(0, 250, W, H - 250), Color(0.02, 0.01, 0.08, 0.0), Color(0.02, 0.01, 0.08, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Three lanes of flying cars between the skyline and the near towers.
func _traffic(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	for i in 13:
		var lane := i % 3
		var dir := -1.0 if lane == 1 else 1.0
		var sp: float = [0.55, 0.8, 1.15][lane]
		var x := fposmod(_hash(i) * 620.0 + frame * sp * dir - cam_x * 0.35, 620.0) - 70.0
		var y: float = _px([64.0, 82.0, 108.0][lane] + 3.0 * sin(frame * 0.02 + i) + cam_y * 0.4)
		x = _px(x)
		var len := 5.0 + lane * 1.5
		var c: Color = [Color("ff5a70"), Color("ffe0a8"), CYAN][i % 3]
		var tail := -dir
		var a := Vector2(x + tail * len * 0.5, y + 0.5)
		var tl := 14.0 + lane * 6.0
		ci.draw_texture_rect(layers["tail_r" if tail > 0.0 else "tail_l"], Rect2(a.x if tail > 0.0 else a.x - tl, a.y, tl, 1.5), false, c)
		ci.draw_rect(Rect2(x - len * 0.5, y, len, 2.0), Color("0e0a22"))
		ci.draw_rect(Rect2(x - len * 0.25, y - 1.0, len * 0.5, 1.0), Color("3c5c90"))
		ci.draw_rect(Rect2(x + dir * len * 0.5 - 0.5, y + 0.5, 1.0, 1.0), Color("fff6d8"))


## Video wall: an equaliser, a radar sweep and a running fighter-stance figure take turns.
func _video(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	var o := Vector2(SCREEN.position.x - _px(cam_x * 0.5), SCREEN.position.y + _px(cam_y * 0.5))
	if o.x < -80.0 or o.x > W + 20.0:
		return
	var show := frame / 260 % 3
	var bg: Color = [Color("0c2040"), Color("0c2c2c"), Color("34103c")][show]
	ci.draw_rect(Rect2(o, SCREEN.size), bg)
	var mid := o + SCREEN.size * 0.5
	match show:
		0:
			for k in 12:
				var h := 4.0 + 26.0 * absf(sin(frame * 0.07 + k * 1.3) * sin(frame * 0.031 + k * 0.7))
				var c := CYAN.lerp(PINK, k / 11.0)
				ci.draw_rect(Rect2(o.x + 3.0 + k * 4.75, o.y + 33.0 - roundf(h / 3.0) * 3.0, 3.5, roundf(h / 3.0) * 3.0), c)
		1:
			for r in 3:
				ci.draw_arc(mid, 5.0 + r * 5.0, 0.0, TAU, 24, Color(LIME, 0.5), 0.5)
			ci.draw_line(mid, mid + Vector2.from_angle(frame * 0.05) * 16.0, LIME, 1.0)
			for k in 4:
				if fposmod(frame * 0.05 - k * 1.7, TAU) < 2.0:
					ci.draw_rect(Rect2(mid + Vector2.from_angle(k * 1.7) * (6.0 + k * 2.5), Vector2(2, 2)), Color("f0ffd0"))
		2:
			var r := 6.0 + fposmod(frame * 0.25, 26.0)
			ci.draw_arc(mid, minf(r, 17.0), 0.0, TAU, 5, AMBER, 1.0)
			ci.draw_arc(mid, minf(r * 0.6, 17.0), frame * 0.03, frame * 0.03 + TAU, 5, PINK, 1.5)
			if frame % 40 < 26:
				PF.draw_centered(ci, mid.x, mid.y - 3.0, "FIGHT", 1, Color.WHITE)
	for k in 12:   # scan lines
		ci.draw_rect(Rect2(o.x, o.y + k * 3.0, SCREEN.size.x, 0.5), Color(0, 0, 0, 0.35))
	_glow(ci, mid, Vector2(58, 40), Color(bg.lightened(0.5), 0.16))


func _sign_rect(i: int) -> Rect2:
	var s: Array = SIGNS[i]
	var n := (s[2] as String).length()
	var d: float = s[3]
	var sz := Vector2(5.0 * d, n * 8.5 * d - 1.5 * d) if s[5] else Vector2(n * 6.0 * d - d, 7.0 * d)
	return Rect2(Vector2(s[0], s[1]), sz).grow(3.0)


func _draw_signs(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	var off := Vector2(-_px(cam_x * 0.5), _px(cam_y * 0.5))
	for i in SIGNS.size():
		var r := _sign_rect(i)
		if r.position.x + off.x > W + 40.0 or r.end.x + off.x < -40.0:
			continue
		var l := _sign_light(i, frame)
		var c: Color = COLS[SIGNS[i][4]]
		_glow(ci, r.get_center() + off, r.size * 0.5 + Vector2(20, 20), Color(c, 0.26 * l))
		ci.draw_texture_rect_region(layers["signs"], Rect2(r.position + off, r.size),
			Rect2((r.position - Vector2(X0, 0)) * S, r.size * S), Color(1, 1, 1, l))


## Smeared mirror images of the lights on the wet floor. All lights together are one mesh.
func _reflections(ci: CanvasItem, cam_x: float, frame: int) -> void:
	if _smears.is_empty():
		for i in SIGNS.size():
			var r := _sign_rect(i)
			_add_smear(r.get_center().x, 0.5, r.size.x * 0.8, Color(COLS[SIGNS[i][4]], 0.36), 38.0, i, i)
		_add_smear(SCREEN.get_center().x, 0.5, 44.0, Color(0.5, 0.6, 1.0, 0.16), 30.0, 9, -1)
		var k := 0
		for px in [28.0, 262.0, 496.0, 730.0]:
			_add_smear(px, 0.9, 8.0, Color([PINK, CYAN][k % 2], 0.6), 46.0, 20 + k, -1)
			k += 1
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for m in _smears:
		_ripple(m, frame)
		pts.append_array(Transform2D(0.0, Vector2(_px(float(m["x"]) - cam_x * float(m["par"])), 0.0)) * (m["pts"] as PackedVector2Array))
		cols.append_array(m["cols"])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _smear_idx, pts, cols)
	_fade(ci, Rect2(0, FLOOR_TOP, W, 9), Color(CYAN, 0.24), Color(CYAN, 0.0))


var _drops: Array[Vector3] = []   # rain on the floor: drop number, x, y
var _smears: Array = []           # one Dictionary per light
var _smear_idx := PackedInt32Array()


## A light at `x` (scrolling at `par`), `w` wide and `h` deep; `sign_i` >= 0: flickers with that sign.
func _add_smear(x: float, par: float, w: float, c: Color, h: float, sd: int, sign_i: int) -> void:
	var n := int(h / 2.0)
	for k in n:
		var b := _smear_idx.size() / 6 * 4
		_smear_idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	_smears.append({"x": x, "par": par, "w": w, "col": c, "n": n, "sd": sd, "sign": sign_i, "step": -1, "pts": null, "cols": null})


## New ripples every 3 frames (the lights take turns).
func _ripple(m: Dictionary, frame: int) -> void:
	var sd: int = m["sd"]
	var step := (frame + sd) / 3
	if m["step"] == step:
		return
	m["step"] = step
	var f := step * 3 - sd
	var n: int = m["n"]
	var w: float = m["w"]
	var c: Color = m["col"]
	var alpha := c.a * (_sign_light(m["sign"], maxi(f, 0)) if m["sign"] >= 0 else 1.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var y := FLOOR_TOP + 1.0
	for k in n:
		var u := k / float(n)
		var ww := w * (0.75 + 0.35 * sin(k * 2.1 + sd + f * 0.05)) * (1.0 - u * 0.35)
		var l := _px(sin(f * 0.09 + k * 1.3 + sd) * (0.8 + u * 2.5) - ww * 0.5)
		var cc := Color(c, alpha * (1.0 - u))
		pts.append_array([Vector2(l, y), Vector2(l + ww, y), Vector2(l + ww, y + 1.5), Vector2(l, y + 1.5)])
		cols.append_array([cc, cc, cc, cc])
		y += 2.0
	m["pts"] = pts
	m["cols"] = cols


## Rain in front of the fighters (replaces the petals).
func draw_front(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> bool:
	var pts := PackedVector2Array()
	for i in 70:
		var near := i % 4 == 0
		var sp := 7.0 + 2.0 * _hash(i) + (3.0 if near else 0.0)
		var y := fposmod(_hash(i + 100) * 300.0 + frame * sp + cam_y, 300.0) - 20.0
		var x := fposmod(_hash(i + 200) * 510.0 - frame * sp * 0.16 - cam_x * (1.1 if near else 0.7), 510.0) - 10.0
		var ln := 13.0 if near else 8.0
		pts.append(Vector2(x, y))
		pts.append(Vector2(x - ln * 0.16, y + ln))
	ci.draw_multiline(pts, Color(0.72, 0.82, 1.0, 0.32), 0.5)
	return true
