extends RefCounted
## "Sunset Temple" stage. Static layers are pre-rendered at 2x (one texel = one screen pixel)
## and drawn in game units; animated parts (crowd, lanterns, floor) are drawn live.

const W := 480
const H := 270
const STAGE_W := 900.0   # screen-space scroll extent: 480 + max(world 520 * zoom - 480) at zoom 1.7
const FLOOR_TOP := 214
const S := 2   # texels per game unit

var sky: ImageTexture
var far: ImageTexture
var mid: ImageTexture
var excite := 0.0
var crowd: Array = []
var bayer := [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


func _init() -> void:
	_build()


## Prepares everything that does not move. The other stages (stage_layers.gd and up) override this and `draw`.
func _build() -> void:
	_build_sky()
	_build_far()
	_build_mid()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cols := [Color("2a1838"), Color("341c3e"), Color("241430"), Color("3a2040"), Color("2e1a30")]
	var x := -10.0
	while x < W + (STAGE_W - W) * 0.8 + 20.0:
		crowd.append({"x": x, "h": rng.randf_range(0.0, 5.0), "c": cols[rng.randi_range(0, cols.size() - 1)],
			"ph": rng.randf() * TAU, "w": rng.randf_range(8.0, 11.0), "arm": rng.randi_range(0, 2) == 0,
			"hat": rng.randi_range(0, 6) == 0})
		x += rng.randf_range(7.0, 11.0)


func cheer(amount: float = 1.0) -> void:
	excite = minf(excite + amount, 3.0)


func update() -> void:
	excite = maxf(0.0, excite - 0.015)


# ------------------------------------------------------------------ helpers

func _grad(cols: Array, t: float) -> Color:
	t = clampf(t, 0.0, 1.0) * (cols.size() - 1)
	var i := mini(int(t), cols.size() - 2)
	return (cols[i] as Color).lerp(cols[i + 1], t - i)


func _dither(x: int, y: int) -> float:
	var row: Array = bayer[y % 4]
	return (float(row[x % 4]) + 0.5) / 16.0


func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, clampf(a, 0.0, 1.0)))


## Fill a rect given in game units (supports half units).
func _fr(img: Image, x: float, y: float, w: float, h: float, c: Color) -> void:
	img.fill_rect(Rect2i(int(roundf(x * S)), int(roundf(y * S)), int(roundf(w * S)), int(roundf(h * S))), c)


# ------------------------------------------------------------------ prerender

func _build_sky() -> void:
	var cols := [Color("120c2a"), Color("24144c"), Color("44206a"), Color("6e2870"),
		Color("a23a6c"), Color("d65c56"), Color("ee8c4c"), Color("f8bc64"), Color("fbd88a")]
	var pw := W * S
	var ph := 200 * S
	var img := Image.create_empty(pw, ph, false, Image.FORMAT_RGBA8)
	var q := 40
	var levels: Array = []
	for i in q + 1:
		levels.append(_grad(cols, float(i) / q))
	for y in ph:
		var g := float(y) / ph * q
		var k := mini(int(g), q - 1)
		var fr := g - k
		for x in pw:
			img.set_pixel(x, y, levels[k + 1] if fr > _dither(x, y) else levels[k])
	# sun halo
	var cx := 330 * S
	var cy := 150 * S
	var r := 42 * S
	for y in range(cy - r * 2, mini(cy + r * 2, ph)):
		for x in range(maxi(0, cx - r * 2), mini(pw, cx + r * 2)):
			var d := Vector2(x - cx, y - cy).length()
			if d > r and d < r * 2:
				var a := pow(1.0 - (d - r) / r, 2.0) * 0.45
				if a > _dither(x, y) * 0.5:
					_blend(img, x, y, Color("ffd890"), a)
	# striped sun
	for y in range(cy - r, mini(cy + r, ph)):
		var dy := y - cy
		if dy > 0 and (dy % 14) < int(dy / 9.0) + 1:
			continue
		for x in range(cx - r, cx + r):
			var dx := x - cx
			if dx * dx + dy * dy <= r * r:
				var t := clampf(float(y - (cy - r)) / (2.0 * r), 0.0, 1.0)
				var col := Color("fffbd0").lerp(Color("ffd060"), minf(t * 2.0, 1.0)).lerp(Color("ff5a48"), maxf(t * 2.0 - 1.0, 0.0))
				img.set_pixel(x, y, col)
	# lit clouds
	var clouds := [[70, 40, 160, 7.0], [105, 260, 200, 5.0], [130, 30, 120, 4.0], [58, 330, 150, 6.0], [118, 420, 90, 3.5]]
	for cl in clouds:
		var ccy: float = float(cl[0]) * S
		var x0: int = int(cl[1]) * S
		var cw: int = int(cl[2]) * S
		var th: float = float(cl[3]) * S
		for x in range(x0, mini(x0 + cw, pw)):
			var u := float(x - x0) / cw
			var thick := th * sin(u * PI) * (0.6 + 0.4 * sin(x * 0.05 + ccy)) * (0.8 + 0.2 * sin(x * 0.21))
			if thick < 1.0:
				continue
			for yy in range(int(ccy - thick * 0.6), int(ccy + thick * 0.4) + 1):
				var v := (yy - (ccy - thick * 0.6)) / maxf(thick, 1.0)
				var col := Color("6a2a6a").lerp(Color("ffb48a"), clampf(v, 0.0, 1.0))
				if 0.85 > _dither(x, yy) * 0.6:
					_blend(img, x, yy, col, 0.75)
	# stars
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 170:
		var sx := rng.randi_range(0, pw - 1)
		var sy := rng.randi_range(0, 130)
		var br := rng.randf_range(0.25, 0.95) * (1.0 - sy / 160.0)
		_blend(img, sx, sy, Color.WHITE, br)
		if br > 0.75:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_blend(img, sx + o.x, sy + o.y, Color.WHITE, br * 0.35)
	sky = ImageTexture.create_from_image(img)


func _build_far() -> void:
	var pw := (int(W + (STAGE_W - W) * 0.25) + 4) * S
	var img := Image.create_empty(pw, H * S, false, Image.FORMAT_RGBA8)
	var lit := Color("8a3e7c")
	var dark := Color("40205c")
	var tops1: Array = []
	var tops2: Array = []
	for x in pw:
		var ux := float(x) / S
		tops1.append((112.0 + 34.0 * absf(sin(ux * 0.012 + 0.6)) + 6.0 * sin(ux * 0.05) + 0.8 * sin(ux * 0.23)) * S)
		tops2.append((150.0 + 20.0 * absf(sin(ux * 0.021 + 2.0)) + 4.0 * sin(ux * 0.09) + 0.6 * sin(ux * 0.3)) * S)
	for x in pw:
		var t1: float = tops1[x]
		var slope: float = (float(tops1[mini(x + 8, pw - 1)]) - float(tops1[maxi(x - 8, 0)])) / 8.0
		var face := clampf(-slope * 0.6 + 0.35, 0.0, 1.0)   # faces right (toward sun) = lit
		for y in range(int(t1), H * S):
			var depth := (y - t1) / (60.0 * S)
			var base := dark.lerp(lit, face * (1.0 - clampf(depth, 0.0, 1.0)))
			var hz := clampf((y - 150.0 * S) / (40.0 * S), 0.0, 1.0)
			base = base.lerp(Color("c25a6a"), hz * 0.35)
			if y < t1 + 2:
				base = base.lerp(Color("ffb07a"), face * 0.8)
			img.set_pixel(x, y, base)
		var t2: float = tops2[x]
		var slope2: float = (float(tops2[mini(x + 8, pw - 1)]) - float(tops2[maxi(x - 8, 0)])) / 8.0
		var face2 := clampf(-slope2 * 0.6 + 0.3, 0.0, 1.0)
		for y in range(int(t2), H * S):
			var c2 := Color("2e1846").lerp(Color("5a2a62"), face2 * clampf(1.0 - (y - t2) / (30.0 * S), 0.0, 1.0))
			if y < t2 + 1:
				c2 = c2.lerp(Color("e08070"), face2 * 0.6)
			img.set_pixel(x, y, c2)
	far = ImageTexture.create_from_image(img)


func _build_mid() -> void:
	var uw := int(W + (STAGE_W - W) * 0.5) + 4
	var img := Image.create_empty(uw * S, H * S, false, Image.FORMAT_RGBA8)
	var c := Color("24123a")
	var rim := Color("6a3050")
	var lit := Color("ffb04a")
	# hills
	for x in uw * S:
		var ux := float(x) / S
		var top := int((188.0 + 6.0 * sin(ux * 0.025) + 3.0 * sin(ux * 0.07 + 2.0) + 0.7 * sin(ux * 0.5)) * S)
		img.fill_rect(Rect2i(x, top, 1, H * S - top), c)
		img.set_pixel(x, top, rim)
	# pagoda
	var px := 380.0
	var y := 190.0
	for k in 4:
		var bw := 44.0 - k * 9.0
		_fr(img, px - bw / 2.0, y - 12.0, bw, 12.0, c)
		_fr(img, px + bw / 2.0 - 1.0, y - 12.0, 0.5, 12.0, rim)
		var wx := px - bw / 2.0 + 4.0
		while wx < px + bw / 2.0 - 4.0:
			_fr(img, wx, y - 9.0, 2.0, 4.0, lit)
			_fr(img, wx, y - 9.0, 2.0, 1.0, Color("ffe0a0"))
			_fr(img, wx + 0.5, y - 9.0, 0.5, 4.0, Color("c86a2a"))
			wx += 6.0
		y -= 12.0
		var rw := bw + 24.0
		for r in 12:
			var ww := rw - r * 3.0
			_fr(img, px - ww / 2.0, y - r * 0.5 - 0.5, ww, 0.5, c)
		_fr(img, px - rw / 2.0, y - 0.5, rw, 0.5, rim)
		_fr(img, px - rw / 2.0 - 2.0, y - 4.0, 2.0, 3.5, c)
		_fr(img, px + rw / 2.0, y - 4.0, 2.0, 3.5, c)
		_fr(img, px + rw / 2.0 + 1.5, y - 4.0, 0.5, 3.0, Color("e08060"))
		y -= 6.0
	_fr(img, px - 1.0, y - 16.0, 2.5, 16.0, c)
	_fr(img, px + 1.0, y - 16.0, 0.5, 16.0, rim)
	for b in 4:
		_fr(img, px - 3.0, y - 4.0 - b * 4.0, 6.5, 1.5, c)
	# torii
	var tx := 160.0
	_fr(img, tx - 22.0, 150.0, 5.0, 42.0, c)
	_fr(img, tx + 17.0, 150.0, 5.0, 42.0, c)
	_fr(img, tx + 21.5, 150.0, 0.5, 42.0, rim)
	_fr(img, tx - 30.0, 146.0, 60.0, 5.0, c)
	_fr(img, tx - 33.0, 143.0, 66.0, 3.0, c)
	_fr(img, tx - 33.0, 143.0, 66.0, 0.5, Color("e08060"))
	_fr(img, tx - 36.0, 140.5, 4.0, 3.0, c)
	_fr(img, tx + 32.0, 140.5, 4.0, 3.0, c)
	_fr(img, tx - 24.0, 158.0, 48.0, 3.0, c)
	_fr(img, tx - 2.0, 151.0, 4.0, 7.0, c)
	# pine trees with ragged needles
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for t in [30, 70, 250, 290, 480, 530, 580]:
		_tree(img, float(t), 192.0, c, rim, rng)
	mid = ImageTexture.create_from_image(img)


func _tree(img: Image, x: float, base: float, c: Color, rim: Color, rng: RandomNumberGenerator) -> void:
	_fr(img, x - 1.0, base - 10.0, 2.5, 10.0, c)
	for layer in 4:
		var ly := base - 10.0 - layer * 9.0
		for r in 20:
			var ww := (20 - r) * 1.0 + (3 - layer) * 2.0 + rng.randf_range(-1.0, 1.0)
			_fr(img, x - ww / 2.0, ly - r * 0.5, ww, 0.5, c)
			_fr(img, x + ww / 2.0 - 0.5, ly - r * 0.5, 0.5, 0.5, rim)


# ------------------------------------------------------------------ draw

func _tex(ci: CanvasItem, tex: ImageTexture, pos: Vector2) -> void:
	ci.draw_texture_rect(tex, Rect2(pos, Vector2(tex.get_width(), tex.get_height()) / S), false)


func _px(v: float) -> float:
	return roundf(v * S) / S


## cam_x: horizontal scroll in screen units; cam_y: how far the view has risen (screen units, >= 0).
func draw(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color("120c2a"))
	ci.draw_rect(Rect2(0, 190, W, H - 190), Color("24123a"))
	_tex(ci, sky, Vector2(0, _px(cam_y * 0.15)))
	_tex(ci, far, Vector2(-_px(cam_x * 0.25), _px(cam_y * 0.3)))
	_tex(ci, mid, Vector2(-_px(cam_x * 0.5), _px(cam_y * 0.5)))
	ci.draw_set_transform(Vector2(0, _px(cam_y * 0.85)), 0.0, Vector2.ONE)

	# crowd behind the fence
	var off := -_px(cam_x * 0.8)
	for p in crowd:
		var px: float = float(p["x"]) + off
		if px < -12.0 or px > W + 12.0:
			continue
		var bob := -absf(sin(frame * 0.22 + float(p["ph"]))) * excite * 2.5
		var y: float = _px(196.0 + float(p["h"]) + bob)
		var col: Color = p["c"]
		var pw: float = float(p["w"])
		ci.draw_colored_polygon(PackedVector2Array([Vector2(px - pw * 0.3, y + 3.5), Vector2(px + pw * 0.3, y + 3.5),
			Vector2(px + pw * 0.5, y + 7.0), Vector2(px + pw * 0.5, y + 20.0), Vector2(px - pw * 0.5, y + 20.0),
			Vector2(px - pw * 0.5, y + 7.0)]), col)
		ci.draw_circle(Vector2(px, y), 3.4, col)
		ci.draw_line(Vector2(px + pw * 0.5, y + 7.0), Vector2(px + pw * 0.5, y + 16.0), col.lightened(0.18), 0.5)
		ci.draw_arc(Vector2(px, y), 3.2, -PI * 0.5, PI * 0.2, 6, col.lightened(0.22), 0.5)
		if p["hat"]:
			ci.draw_rect(Rect2(px - 5.0, y - 3.5, 10.0, 1.0), col.darkened(0.2))
			ci.draw_rect(Rect2(px - 2.5, y - 5.5, 5.0, 2.0), col.darkened(0.2))
		if excite > 1.2 and p["arm"]:
			ci.draw_line(Vector2(px + 3, y + 6), Vector2(px + 5, y - 5 + bob), col, 2.0)
			ci.draw_circle(Vector2(px + 5, y - 5 + bob), 1.2, col)

	# fence
	ci.draw_rect(Rect2(0, 206, W, 8), Color("3a1c1c"))
	ci.draw_rect(Rect2(0, 206, W, 1.5), Color("7a3c2c"))
	ci.draw_rect(Rect2(0, 207.5, W, 0.5), Color("a85a3a"))
	ci.draw_rect(Rect2(0, 213.5, W, 0.5), Color("200c10"))
	var fx := fposmod(off, 32.0) - 32.0
	while fx < W + 4:
		ci.draw_rect(Rect2(fx, 199, 4, 15), Color("4a2420"))
		ci.draw_rect(Rect2(fx + 3, 199, 1, 15), Color("2a1214"))
		ci.draw_rect(Rect2(fx, 199, 0.5, 15), Color("8a4a32"))
		ci.draw_rect(Rect2(fx - 1, 197.5, 6, 2), Color("7a3a2a"))
		ci.draw_rect(Rect2(fx - 1, 197.5, 6, 0.5), Color("c87a4a"))
		fx += 32.0

	# lanterns
	var loff := -cam_x * 0.9
	for lx in [40.0, 220.0, 400.0, 580.0, 760.0]:
		var x := _px(float(lx) + loff)
		if x < -20.0 or x > W + 20.0:
			continue
		var flick := 0.8 + 0.2 * sin(frame * 0.3 + float(lx)) + 0.05 * sin(frame * 1.7 + float(lx))
		for g in 4:
			ci.draw_circle(Vector2(x + 1, 160), 22.0 - g * 4.0, Color(1.0, 0.6, 0.3, 0.04 * flick * (g + 1)))
		ci.draw_rect(Rect2(x - 1, 150, 3, 64), Color("2a1418"))
		ci.draw_rect(Rect2(x + 1.5, 150, 0.5, 64), Color("5a2a24"))
		ci.draw_rect(Rect2(x - 5, 151, 13, 18), Color("1a0c10"))
		var body := Color("e8483a").lerp(Color("ffb04a"), clampf((flick - 0.75) * 2.5, 0.0, 1.0))
		ci.draw_rect(Rect2(x - 4, 152, 11, 16), body)
		ci.draw_rect(Rect2(x - 1, 153, 5, 14), body.lightened(0.3))
		ci.draw_rect(Rect2(x + 0.5, 154, 2, 12), body.lightened(0.5))
		for rib in 5:
			ci.draw_rect(Rect2(x - 4, 154.5 + rib * 2.8, 11, 0.5), body.darkened(0.3))
		ci.draw_rect(Rect2(x - 2, 149, 7, 2), Color("1a0c10"))
		ci.draw_rect(Rect2(x - 2, 168.5, 7, 1.5), Color("1a0c10"))
		ci.draw_rect(Rect2(x + 1, 170, 1, 3), Color("c83a2a"))

	_draw_floor(ci, cam_x)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Weather in front of the fighters. false = this stage has none of its own: main draws the falling petals.
func draw_front(_ci: CanvasItem, _cam_x: float, _cam_y: float, _frame: int) -> bool:
	return false


func _draw_floor(ci: CanvasItem, cam_x: float) -> void:
	var y := float(FLOOR_TOP)
	var row := 0
	var hgt := 4.0
	while y < H:
		var base := Color("7a4a2e") if row % 2 == 0 else Color("704328")
		ci.draw_rect(Rect2(0, y, W, hgt), base)
		ci.draw_rect(Rect2(0, y, W, 0.5), Color("3e2014"))
		ci.draw_rect(Rect2(0, y + 0.5, W, 0.5), base.lightened(0.12))
		var par := 0.9 + 0.2 * (y - FLOOR_TOP) / float(H - FLOOR_TOP)
		var seg := 56.0
		var shift := -cam_x * par + row * 23.0
		var x := fposmod(shift, seg) - seg
		var plank := int(floor((x - shift) / seg))
		while x < W:
			ci.draw_rect(Rect2(_px(x), y, 0.5, hgt), Color("3e2014"))
			ci.draw_rect(Rect2(_px(x) + 0.5, y, 0.5, hgt), base.lightened(0.08))
			# wood grain, deterministic per plank
			var h := absi((plank * 7919 + row * 104729) % 1000)
			for gr in 2:
				var gx := x + 6.0 + float((h + gr * 337) % 40)
				var gy := y + 1.0 + float((h / 10 + gr * 3) % int(maxf(hgt - 1.5, 1.0)))
				ci.draw_rect(Rect2(_px(gx), _px(gy), 6.0 + (h % 9), 0.5), base.darkened(0.15))
			x += seg
			plank += 1
		y += hgt
		row += 1
		hgt += 1.0
	# warm sheen from the sunset and darkening toward the viewer
	ci.draw_rect(Rect2(0, FLOOR_TOP + 1, W, 0.5), Color(1, 0.8, 0.5, 0.35))
	for i in 6:
		ci.draw_rect(Rect2(0, FLOOR_TOP + 2 + i * 2.0, W, 2.0), Color(1, 0.6, 0.35, 0.10 - i * 0.015))
	ci.draw_rect(Rect2(0, 256, W, 14), Color(0.05, 0.0, 0.08, 0.18))
