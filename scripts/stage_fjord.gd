extends "res://scripts/stage_layers.gd"
## "Frozen Fjord" stage: a northern harbour at night. Aurora over snowy peaks, a longhouse village and a moored
## longship, a fur-clad crowd behind a log rail, braziers, rune stones and a snow-dusted stone floor.

const INK := Color("0b1626")
const SNOW := Color("b8d4e4")
const SNOW_D := Color("6d8fae")
const FIRE := Color("ffa040")


func _build() -> void:
	_build_sky_img()
	_build_peaks()
	_build_village()
	fan_y = 195.0
	fan_gap = Vector2(8.0, 12.0)
	_build_fans(21)
	_build_props()
	_build_floor_rows()


func _build_sky_img() -> void:
	var img := Image.create_empty(W * S, 200 * S, false, Image.FORMAT_RGBA8)
	_paint_sky(img, [Color("050a1c"), Color("08132e"), Color("0d2244"), Color("14385a"), Color("1f5a70"), Color("3b8488"), Color("6fb0a0")], 184.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 260:
		var x := rng.randi_range(0, W * S - 1)
		var y := rng.randi_range(0, 250)
		var a := rng.randf_range(0.2, 0.95) * (1.0 - y / 300.0)
		_blend(img, x, y, Color("e8f4ff"), a)
		if a > 0.78:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_blend(img, x + o.x, y + o.y, Color("a8d0ff"), a * 0.4)
	layers["sky"] = img


## Jagged ridge line: a few triangle waves of different sizes.
func _ridge(x: float, base: float, amp: float, ph: float) -> float:
	var v := 0.0
	v += absf(fposmod(x / 150.0 + ph, 1.0) * 2.0 - 1.0) * 1.0
	v += absf(fposmod(x / 61.0 + ph * 2.7, 1.0) * 2.0 - 1.0) * 0.42
	v += absf(fposmod(x / 23.0 + ph * 5.1, 1.0) * 2.0 - 1.0) * 0.15
	v += absf(fposmod(x / 7.0 + ph * 3.3, 1.0) * 2.0 - 1.0) * 0.045
	return base - amp * v / 1.6


func _build_peaks() -> void:
	var img := _layer(0.25)
	var pw := img.get_width()
	# [base, amplitude, phase, rock, snow in the light, snow in the shade, share of the height that is snow]
	for m in [[176.0, 96.0, 0.21, Color("1c3a58"), Color("8fc4cc"), Color("3a6484"), 0.95],
			[182.0, 58.0, 0.63, Color("122a46"), Color("7fb0c4"), Color("2a4c70"), 0.6]]:
		for x in pw:
			var ux := float(x) / S
			var top := _ridge(ux, m[0], m[1], m[2])
			var slope := (_ridge(ux + 4.0, m[0], m[1], m[2]) - _ridge(ux - 4.0, m[0], m[1], m[2])) / 8.0
			var depth: float = (float(m[0]) - top) * float(m[6])
			# the snow line drips down in streaks
			var line := depth * (0.55 + 0.3 * absf(fposmod(ux / 9.0, 1.0) * 2.0 - 1.0) + 0.15 * sin(ux * 1.7))
			for y in range(int(top * S), 186 * S):
				var d := float(y) / S - top
				var shade := clampf(slope * 0.9 + 0.35 + 0.35 * sin(ux * 0.55 + d * 0.33), 0.0, 1.0)
				var c: Color = m[3]
				if d < line:
					c = m[4] if shade > _dither(x, y) else m[5]
				elif shade > 0.75 and _dither(x, y) < 0.4:
					c = (m[3] as Color).lightened(0.08)
				# mist over the water
				var mist := clampf((float(y) / S - 146.0) / 34.0, 0.0, 1.0)
				img.set_pixel(x, y, c.lerp(Color("4f98a0"), mist * 0.55))
	# the fjord, with streaks of aurora light
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for y in range(174 * S, H * S):
		var t := clampf((float(y) / S - 174.0) / 20.0, 0.0, 1.0)
		img.fill_rect(Rect2i(0, y, pw, 1), Color("3f8890").lerp(Color("0c2238"), t))
	for i in 420:
		var y := rng.randf_range(174.5, 200.0)
		var c := Color("8fe8c0") if rng.randf() < 0.6 else Color("bfe8ff")
		var a := rng.randf_range(0.15, 0.6)
		var x0 := rng.randi_range(0, pw)
		for k in rng.randi_range(4, 22):
			_blend(img, x0 + k, int(y * S), c, a)
	layers["far"] = img


func _build_village() -> void:
	var img := _layer(0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	# the shore: open water between two snowy banks
	for x in img.get_width():
		var ux := float(x) / S + X0
		var bank := 189.0 + 2.5 * sin(ux * 0.03) + 1.0 * sin(ux * 0.11 + 1.0)
		if ux > 292.0 and ux < 500.0:
			bank += 14.0 * minf(1.0, minf(ux - 292.0, 500.0 - ux) / 14.0)
		var top := int(bank * S)
		img.fill_rect(Rect2i(x, top, 1, H * S - top), Color("35546f"))
		img.fill_rect(Rect2i(x, top, 1, 2), SNOW)
		for y in range(top + 2, mini(top + 12, H * S)):
			if _dither(x, y) > float(y - top) / 12.0:
				img.set_pixel(x, y, SNOW_D)
	for t in [6, 22, 128, 268, 284, 512, 610, 634, 668]:
		_fir(img, float(t), 191.0, rng.randf_range(34.0, 52.0), rng)
	_longhouse(img, 74.0, 192.0, 78.0, 30.0)
	_longhouse(img, 208.0, 191.0, 96.0, 36.0)
	_longhouse(img, 560.0, 191.0, 86.0, 34.0)
	_longship(img, 394.0, 193.0)
	layers["mid"] = img


func _fir(img: Image, x: float, base: float, h: float, rng: RandomNumberGenerator) -> void:
	_r(img, x - 1.0, base - 6.0, 2.0, 6.0, INK)
	var tiers := 5
	for k in tiers:
		var y := base - 5.0 - k * (h - 8.0) / tiers
		var half := (tiers - k) * h * 0.055 + 2.0
		var th := h / tiers * 1.35
		_fill(img, [Vector2(x, y - th), Vector2(x + half, y), Vector2(x - half, y)], Color("12283a"))
		# snow lies on the side of each tier
		_fill(img, [Vector2(x, y - th), Vector2(x + half * 0.45, y - th * 0.45), Vector2(x - 0.2 * half, y - th * 0.55), Vector2(x - half * 0.7, y - th * 0.2)], SNOW_D)
		_r(img, x - half * rng.randf_range(0.3, 0.7), y - 1.0, half * 0.7, 0.5, SNOW)


## Side view: turf-and-timber wall, a steep snowed roof with a sagging ridge and crossed gable beams.
func _longhouse(img: Image, x: float, base: float, w: float, h: float) -> void:
	var wall := h * 0.36
	var hw := w * 0.5
	_r(img, x - hw + 4.0, base - wall, w - 8.0, wall, Color("2a2026"))
	var px := x - hw + 6.0
	while px < x + hw - 5.0:
		_r(img, px, base - wall, 0.5, wall, Color("171219"))
		_r(img, px + 0.5, base - wall, 0.5, wall, Color("46343a"))
		px += 4.0
	# door and windows
	_r(img, x - 5.0, base - wall + 1.0, 10.0, wall - 1.0, Color("140e14"))
	_r(img, x - 4.0, base - wall + 2.0, 8.0, wall - 2.0, Color("c8622a"))
	_r(img, x - 2.5, base - wall + 3.5, 5.0, wall - 3.5, Color("ffb858"))
	for s in [-1.0, 1.0]:
		var wx: float = x + s * w * 0.3
		_r(img, wx - 3.0, base - wall * 0.75, 6.0, 4.0, Color("140e14"))
		_r(img, wx - 2.5, base - wall * 0.75 + 0.5, 5.0, 3.0, FIRE)
		_r(img, wx - 0.25, base - wall * 0.75 + 0.5, 0.5, 3.0, Color("7a3418"))
	# roof
	var ry := base - wall + 2.0
	var peak := base - h
	var pts: Array = [Vector2(x - hw - 3.0, ry)]
	for i in 13:
		var u := i / 12.0
		pts.append(Vector2(lerpf(x - hw + 7.0, x + hw - 7.0, u), peak + 3.0 * sin(u * PI)))
	pts.append(Vector2(x + hw + 3.0, ry))
	_fill(img, pts, Color("5d7f9c"))
	var hi: Array = []
	for p in pts:
		hi.append(p)
	hi[0] = Vector2(x - hw + 3.0, lerpf(peak, ry, 0.42))
	hi[hi.size() - 1] = Vector2(x + hw - 3.0, lerpf(peak, ry, 0.42))
	_fill(img, hi, SNOW_D.lightened(0.12))
	for i in 13:
		var u := i / 12.0
		var a := Vector2(lerpf(x - hw + 7.0, x + hw - 7.0, u), peak + 3.0 * sin(u * PI))
		_r(img, a.x - 3.5, a.y - 0.5, 7.0, 1.5, SNOW)
	var ex := x - hw - 1.0
	while ex < x + hw + 2.0:
		var ice := 1.0 + 2.5 * _hash(int(ex * 3.0))
		_r(img, ex, ry, 1.0, ice, Color("a8d8ec"))   # icicles
		ex += 3.0
	# crossed gable beams with curled tips
	for s in [-1.0, 1.0]:
		var gx: float = x + s * (hw - 7.0)
		_bar(img, Vector2(gx - 4.0, peak + 4.0), Vector2(gx + 5.0, peak - 8.0), 1.5, Color("1a141a"))
		_bar(img, Vector2(gx + 4.0, peak + 4.0), Vector2(gx - 5.0, peak - 8.0), 1.5, Color("1a141a"))
		_r(img, gx + 4.0, peak - 9.5, 2.5, 1.5, Color("1a141a"))
		_r(img, gx - 6.5, peak - 9.5, 2.5, 1.5, Color("1a141a"))


func _longship(img: Image, x: float, water: float) -> void:
	var wood := Color("2c1c1e")
	# mast, yard, furled striped sail and rigging
	for s in [-1.0, 1.0]:
		_bar(img, Vector2(x, water - 66.0), Vector2(x + s * 52.0, water - 12.0), 0.5, Color("22303c"))
	_r(img, x - 1.0, water - 68.0, 2.0, 60.0, Color("1c1418"))
	_bar(img, Vector2(x - 27.0, water - 54.0), Vector2(x + 27.0, water - 54.0), 1.5, Color("1c1418"))
	for i in 13:
		var sx := x - 26.0 + i * 4.0
		var sag := 5.0 + 1.5 * absf(sin(i * 1.3))
		_r(img, sx, water - 53.5, 4.0, sag, Color("8c2c30") if i % 2 == 0 else Color("a8a49c"))
		_r(img, sx, water - 53.5 + sag - 1.0, 4.0, 1.0, Color("54181e") if i % 2 == 0 else Color("6e6e70"))
	_r(img, x + 1.0, water - 68.0, 9.0, 4.0, Color("a83a34"))   # pennant
	# hull: a long curve rising into the carved stem and stern
	var top: Array = []
	var low: Array = []
	for i in 25:
		var u := i / 12.0 - 1.0
		top.append(Vector2(x + u * 62.0, water - 9.0 - 17.0 * pow(absf(u), 3.5)))
		low.append(Vector2(x + u * 56.0, water + 4.0 - 12.0 * pow(absf(u), 5.0)))
	low.reverse()
	_fill(img, top + low, wood)
	for k in 3:
		for i in 24:
			var u := i / 12.0 - 1.0
			var u2 := (i + 1) / 12.0 - 1.0
			_bar(img, Vector2(x + u * 60.0, water - 6.0 + k * 3.0 - 15.0 * pow(absf(u), 3.5)),
				Vector2(x + u2 * 60.0, water - 6.0 + k * 3.0 - 15.0 * pow(absf(u2), 3.5)), 0.5, Color("5a3a32"))
	for i in 24:
		_bar(img, top[i], top[i + 1], 1.0, Color("8c6248"))
	# stem: an animal head; stern: a spiral
	var hx := x + 62.0
	var hy := water - 26.0
	_fill(img, [Vector2(hx - 5.0, hy + 6.0), Vector2(hx - 1.0, hy - 8.0), Vector2(hx + 1.0, hy - 13.0), Vector2(hx + 9.0, hy - 11.0),
		Vector2(hx + 10.0, hy - 8.5), Vector2(hx + 4.0, hy - 7.0), Vector2(hx + 8.0, hy - 5.0), Vector2(hx + 3.0, hy - 4.5), Vector2(hx + 1.0, hy + 4.0)], wood)
	_fill(img, [Vector2(hx + 1.0, hy - 13.0), Vector2(hx - 3.0, hy - 17.0), Vector2(hx + 4.0, hy - 12.5)], wood)
	_r(img, hx + 3.5, hy - 10.5, 1.0, 1.0, FIRE)
	var tx := x - 62.0
	_fill(img, [Vector2(tx + 5.0, hy + 6.0), Vector2(tx - 2.0, hy - 8.0), Vector2(tx - 5.0, hy - 6.0), Vector2(tx - 1.0, hy + 4.0)], wood)
	_disc(img, Vector2(tx - 1.0, hy - 10.0), 4.0, wood)
	_disc(img, Vector2(tx - 0.5, hy - 9.5), 2.0, Color("8c6248"))
	# shields along the rail
	var paint := [Color("9c3434"), Color("c8b48c"), Color("2f6472"), Color("c08a34")]
	for i in 11:
		var u := (i - 5) / 6.2
		var c := Vector2(x + u * 60.0, water - 8.0 - 15.0 * pow(absf(u), 3.5))
		_disc(img, c, 4.2, Color("120e14"))
		_disc(img, c, 3.6, paint[i % 4])
		_fill(img, [c, c + Vector2(0, -3.5), c + Vector2(3.4, 0)], (paint[(i + 1) % 4] as Color))
		_fill(img, [c, c + Vector2(0, 3.5), c + Vector2(-3.4, 0)], (paint[(i + 1) % 4] as Color))
		_disc(img, c, 1.1, Color("d8dce0"))
	# waterline
	_r(img, x - 58.0, water + 3.5, 116.0, 1.0, Color("7fc8c8"))


func _paint_fan(img: Image, o: Vector2, k: int, up: bool) -> void:
	var z := Vector2.ZERO
	var cloak: Color = [Color("33303c"), Color("3c2c2c"), Color("26364a"), Color("463a30"), Color("2c3c3c")][k % 5]
	var fur: Color = [Color("6a625c"), Color("54484a"), Color("7a7a7c")][k % 3]
	var skin := Color("8c6a5c")
	if up:
		_bar(img, o + Vector2(4, 8), o + Vector2(6.5, -5), 2.5, cloak, z)
		if k % 2 == 0:   # a raised axe
			_bar(img, o + Vector2(6.5, -3), o + Vector2(7.5, -13), 1.0, Color("4a3428"), z)
			_fill(img, [o + Vector2(7.5, -13.5), o + Vector2(3.5, -13.5), o + Vector2(3.5, -8.5), o + Vector2(7.0, -10.0)], Color("8ea6b4"), z)
		else:
			_disc(img, o + Vector2(6.5, -5.5), 1.5, skin, z)
	_fill(img, [o + Vector2(-3, 4), o + Vector2(3, 4), o + Vector2(6, 9), o + Vector2(6.5, 21), o + Vector2(-6.5, 21), o + Vector2(-6, 9)], cloak, z)
	_fill(img, [o + Vector2(-3, 3), o + Vector2(3, 3), o + Vector2(6.5, 7), o + Vector2(5, 9.5), o + Vector2(0, 8), o + Vector2(-5, 9.5), o + Vector2(-6.5, 7)], fur, z)
	_disc(img, o, 3.5, skin.darkened(0.25), z)
	if k in [0, 3, 5, 8]:   # beard
		var hair: Color = [Color("8c4a26"), Color("a88850"), Color("3c2a24")][k % 3]
		_fill(img, [o + Vector2(-3.4, 0.5), o + Vector2(3.4, 0.5), o + Vector2(2.4, 5), o + Vector2(0, 7), o + Vector2(-2.4, 5)], hair, z)
	if k in [1, 4, 7, 8]:   # round iron helmet with a nose guard
		_fill(img, [o + Vector2(-4, 0), o + Vector2(-3.5, -3), o + Vector2(0, -5.5), o + Vector2(3.5, -3), o + Vector2(4, 0)], Color("5c6c78"), z)
		_bar(img, o + Vector2(-4, -0.3), o + Vector2(4, -0.3), 1.0, Color("a08848"), z)
		_bar(img, o + Vector2(0, 0), o + Vector2(0, 2.5), 1.0, Color("5c6c78"), z)
	elif k in [2, 6]:   # hood
		_fill(img, [o + Vector2(-4, 3), o + Vector2(-4, -2), o + Vector2(0, -5), o + Vector2(4, -2), o + Vector2(4, 3), o + Vector2(2.2, 2.5), o + Vector2(1.6, -1.5), o + Vector2(-1.6, -1.5), o + Vector2(-2.2, 2.5)], cloak.lightened(0.12), z)
	else:
		_fill(img, [o + Vector2(-3.8, 1), o + Vector2(-3.4, -2.5), o + Vector2(0, -4.2), o + Vector2(3.4, -2.5), o + Vector2(3.8, 1), o + Vector2(2.2, -1), o + Vector2(-2.2, -1)],
			[Color("8c4a26"), Color("a88850"), Color("3c2a24")][k % 3], z)
	# green light of the sky on the shoulders
	_bar(img, o + Vector2(-6, 7.5), o + Vector2(-3.5, 4.5), 0.5, Color("7ad0b0"), z)


## The log rail (0.8) and the standing props (0.9).
func _build_props() -> void:
	var rail := _layer(0.8)
	var w := rail.get_width() / float(S)
	var x := X0
	while x < w:
		_r(rail, x, 198.0, 5.0, 17.0, Color("33262a"))
		_r(rail, x + 0.5, 198.0, 1.0, 17.0, Color("5c4640"))
		_r(rail, x + 4.0, 198.0, 1.0, 17.0, Color("1c1418"))
		_r(rail, x - 0.5, 196.5, 6.0, 2.0, SNOW)
		x += 36.0
	for y in [204.0, 210.0]:
		_r(rail, X0, y, w, 3.5, Color("44322e"))
		_r(rail, X0, y + 2.5, w, 1.0, Color("22181a"))
		for i in int(w / 4.0):
			_r(rail, X0 + i * 4.0, y - 0.5 - _hash(i + int(y)) * 0.9, 4.0, 1.5, SNOW if _hash(i * 3) > 0.35 else SNOW_D)
	layers["rail"] = rail

	var img := _layer(0.9)
	for bx in [70.0, 300.0, 530.0, 760.0]:
		_brazier(img, bx)
	for s in [[178.0, 30.0], [420.0, 38.0], [650.0, 32.0]]:
		_stone(img, s[0], s[1])
	layers["props"] = img
	var glow := _layer(0.9)
	for s in [[178.0, 30.0], [420.0, 38.0], [650.0, 32.0]]:
		_runes(glow, s[0], s[1])
	layers["runes"] = glow


func _brazier(img: Image, x: float) -> void:
	var iron := Color("1a1a22")
	for s in [-1.0, 1.0]:
		_bar(img, Vector2(x + s * 7.0, 216.0), Vector2(x - s * 3.0, 176.0), 1.5, iron)
	_bar(img, Vector2(x, 214.0), Vector2(x, 176.0), 1.5, iron)
	_fill(img, [Vector2(x - 10, 169), Vector2(x + 10, 169), Vector2(x + 6, 178), Vector2(x - 6, 178)], iron)
	_r(img, x - 10.5, 168.0, 21.0, 1.5, Color("4a3a38"))
	_r(img, x - 9.0, 168.0, 18.0, 0.5, Color("ffb060"))


func _stone(img: Image, x: float, h: float) -> void:
	var b := 215.0
	_fill(img, [Vector2(x - 10, b), Vector2(x - 11, b - h * 0.6), Vector2(x - 6, b - h * 0.95), Vector2(x + 2, b - h), Vector2(x + 9, b - h * 0.75), Vector2(x + 11, b)], Color("26323e"))
	_fill(img, [Vector2(x - 9, b), Vector2(x - 10, b - h * 0.58), Vector2(x - 5, b - h * 0.92), Vector2(x + 1, b - h * 0.96), Vector2(x + 5, b - h * 0.8), Vector2(x + 6, b)], Color("3a4a58"))
	_fill(img, [Vector2(x - 11, b - h * 0.6), Vector2(x - 6, b - h * 0.95), Vector2(x + 2, b - h), Vector2(x + 9, b - h * 0.75), Vector2(x + 2, b - h * 0.9), Vector2(x - 6, b - h * 0.84)], SNOW)
	_fill(img, [Vector2(x - 14, b), Vector2(x - 8, b - 3), Vector2(x + 7, b - 3.5), Vector2(x + 14, b)], SNOW_D)


func _runes(img: Image, x: float, h: float) -> void:
	var c := Color("8affe0")
	var n := int((h - 14.0) / 7.0)
	for i in n:
		var o := Vector2(x - 2.5, 208.0 - i * 7.0)
		_bar(img, o, o + Vector2(0, -5), 1.0, c)
		match i % 3:
			0:
				_bar(img, o + Vector2(0, -5), o + Vector2(3, -3), 1.0, c)
			1:
				_bar(img, o + Vector2(-2, -4), o + Vector2(2.5, -1.5), 1.0, c)
			2:
				_bar(img, o + Vector2(0, -3), o + Vector2(3, -5), 1.0, c)
				_bar(img, o + Vector2(0, -3), o + Vector2(3, -0.5), 1.0, c)


func _paint_row(img: Image, row: int, h: float) -> void:
	var w := img.get_width() / float(S)
	var base := Color("50687c") if row % 2 == 0 else Color("4a6176")
	_fr(img, 0, 0, w, h, base)
	_fr(img, 0, 0, w, 0.5, Color("2a3c50"))
	_fr(img, 0, 0.5, w, 0.5, Color("8fb0c4"))
	var x := -fposmod(row * 31.0, 44.0)
	var k := 0
	while x < w:
		var sw := 34.0 + 18.0 * _hash(row * 57 + k)
		var tone := (_hash(row * 91 + k * 7) - 0.5) * 0.14
		var c := base.lightened(tone) if tone > 0.0 else base.darkened(-tone)
		_fr(img, x + 0.5, 1.0, sw - 0.5, h - 1.0, c)
		_fr(img, x, 0, 0.5, h, Color("2a3c50"))
		_fr(img, x + 0.5, 0.5, 0.5, h - 0.5, c.lightened(0.18))
		if _hash(row * 13 + k * 3) > 0.6:   # crack
			var cx := x + sw * 0.4
			for s in int(h):
				_fr(img, cx + s * 0.8, s + 0.5, 1.0, 0.5, Color("33475a"))
		x += sw
		k += 1
	# drifted snow in the joints
	for i in int(w / 3.0):
		var v := sin(i * 0.21 + row * 1.9) + sin(i * 0.083 + row * 4.1) + _hash(i + row * 400) * 0.6
		if v > 0.75:
			var th := clampf((v - 0.5) * 1.6, 0.5, h * 0.6)
			_fr(img, i * 3.0, h - th, 3.0, th, Color("a9c6d8") if v > 1.3 else Color("86a7be"))


# ------------------------------------------------------------------ draw

func draw(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> void:
	_upload()
	ci.draw_rect(Rect2(0, 0, W, H), Color("050a1c"))
	_tex(ci, layers["sky"], Vector2(0, _px(cam_y * 0.15)))
	_aurora(ci, cam_y * 0.15, frame, 96.0, 62.0, Color("4dffb0"), Color("3a7ce8"), 0.0, 0.60)
	_aurora(ci, cam_y * 0.15, frame, 66.0, 48.0, Color("58f0d8"), Color("9a58e0"), 2.4, 0.42)
	_draw_layer(ci, "far", cam_x, 0.25, _px(cam_y * 0.3))
	# glints on the water
	for i in 26:
		var tw := sin(frame * 0.05 + i * 2.4)
		if tw > 0.35:
			var gx := fposmod(_hash(i) * 560.0 - cam_x * 0.3, 500.0) - 10.0
			ci.draw_rect(Rect2(_px(gx), _px(176.0 + _hash(i + 50) * 15.0 + cam_y * 0.3), 3.0 + 5.0 * tw, 0.5), Color(0.75, 1.0, 0.9, 0.55 * tw))
	_draw_layer(ci, "mid", cam_x, 0.5, _px(cam_y * 0.5))
	# smoke from the longhouse roofs
	for hx in [74.0, 208.0, 560.0]:
		for k in 5:
			var t := fposmod(frame * 0.006 + k * 0.2, 1.0)
			var sx: float = float(hx) - cam_x * 0.5 + 10.0 + t * 22.0 + sin(t * 6.0 + float(hx)) * 3.0
			_glow(ci, Vector2(sx, 154.0 - t * 46.0 + cam_y * 0.5), Vector2.ONE * (4.0 + t * 11.0), Color(0.62, 0.76, 0.82, 0.24 * (1.0 - t) * minf(1.0, t * 8.0)))
	ci.draw_set_transform(Vector2(0, _px(cam_y * 0.85)), 0.0, Vector2.ONE)
	_draw_fans(ci, cam_x, frame)
	_draw_layer(ci, "rail", cam_x, 0.8, 0.0)
	var off := -_px(cam_x * 0.9)
	for bx in [70.0, 300.0, 530.0, 760.0]:
		var x: float = float(bx) + off
		if x > -70.0 and x < W + 70.0:
			_glow(ci, Vector2(x, 164), Vector2(62, 56), Color(1.0, 0.5, 0.2, 0.26 + 0.05 * sin(frame * 0.31 + float(bx))))
	_draw_layer(ci, "props", cam_x, 0.9, 0.0)
	ci.draw_texture_rect(layers["runes"], Rect2(Vector2(X0 + off, 0), Vector2(layers["runes"].get_size()) / S), false,
		Color(1, 1, 1, 0.55 + 0.35 * sin(frame * 0.04) + 0.1 * minf(excite, 1.0)))
	for bx in [70.0, 300.0, 530.0, 760.0]:
		var x: float = float(bx) + off
		if x > -20.0 and x < W + 20.0:
			_flame(ci, Vector2(x, 169), frame, int(bx))
	_draw_rows(ci, cam_x)
	# aurora sheen on the stone, warm pools under the braziers
	_fade(ci, Rect2(0, FLOOR_TOP, W, 26), Color(0.35, 1.0, 0.75, 0.16), Color(0.35, 1.0, 0.75, 0.0))
	for bx in [70.0, 300.0, 530.0, 760.0]:
		var x: float = float(bx) - cam_x * 0.93
		if x > -80.0 and x < W + 80.0:
			_glow(ci, Vector2(x, 224), Vector2(66, 12), Color(1.0, 0.55, 0.25, 0.30 + 0.05 * sin(frame * 0.31 + float(bx))))
	_fade(ci, Rect2(0, 250, W, H - 250), Color(0.02, 0.05, 0.12, 0.0), Color(0.02, 0.05, 0.12, 0.4))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _curtains := {}   # phase -> [step, points, colours] of `_aurora`
var _curtain_idx := PackedInt32Array()

## A curtain of light: bright lower hem, long rays fading upwards, slowly folding.
func _aurora(ci: CanvasItem, dy: float, frame: int, y: float, h: float, hem: Color, top: Color, ph: float, a: float) -> void:
	# it folds slowly: a new shape every 3 frames is enough (the two curtains take turns), the camera height is live
	var step := (frame + int(ph)) / 3
	var old: Array = _curtains.get(ph, [])
	if not old.is_empty() and old[0] == step:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _curtain_idx, Transform2D(0.0, Vector2(0.0, dy)) * (old[1] as PackedVector2Array), old[2])
		return
	var n := 97
	if _curtain_idx.is_empty():
		for i in range(1, n):
			var b := (i - 1) * 4
			for k in 3:
				_curtain_idx.append_array([b + k, b + k + 1, b + k + 5, b + k, b + k + 5, b + k + 4])
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var hem0 := Color(hem, 0.0)
	var top0 := Color(top, 0.0)
	var mid := hem.lerp(top, 0.5)
	var t := step * 3 * 0.006 + ph
	for i in n:
		var u := i / float(n - 1)
		var x := u * (W + 20.0) - 10.0
		var hy := y + 17.0 * sin(u * 5.2 + t) + 7.0 * sin(u * 13.0 - t * 1.7) + 2.0 * sin(u * 31.0 + t * 2.3)
		var ray := 0.62 + 0.25 * sin(u * 47.0 + t * 3.1) + 0.13 * sin(u * 111.0 - t * 4.0)
		var env := clampf(0.55 + 0.55 * sin(u * 4.1 - t * 0.8 + ph), 0.05, 1.0)
		var al := a * ray * env
		var hh := h * (0.7 + 0.4 * ray)
		pts.append_array([Vector2(x, hy + 7.0), Vector2(x, hy), Vector2(x, hy - hh * 0.4), Vector2(x - 6.0, hy - hh)])
		cols.append_array([hem0, Color(hem, al), Color(mid, al * 0.5), top0])
	_curtains[ph] = [step, pts, cols]
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _curtain_idx, Transform2D(0.0, Vector2(0.0, dy)) * pts, cols)


func _flame(ci: CanvasItem, o: Vector2, frame: int, sd: int) -> void:
	var cols := [Color("d83a1c"), Color("ff8a2a"), Color("ffe080")]
	for layer in 3:
		var k := 1.0 - layer * 0.28
		var pts := PackedVector2Array([o + Vector2(-8.0 * k, 0)])
		for i in 5:
			var u := (i + 0.5) / 5.0 * 2.0 - 1.0
			var tip := (15.0 - 9.0 * absf(u) + 4.0 * sin(frame * (0.33 + i * 0.04) + i * 1.9 + sd)) * k
			pts.append(o + Vector2(u * 7.5 * k + 1.2 * sin(frame * 0.21 + i + sd), -tip))
			pts.append(o + Vector2((u + 0.2) * 7.0 * k, -tip * 0.55))
		pts.append(o + Vector2(8.0 * k, 0))
		ci.draw_colored_polygon(pts, cols[layer])
	for i in 4:   # sparks
		var t := fposmod(frame * 0.012 + i * 0.27 + sd * 0.1, 1.0)
		ci.draw_rect(Rect2(_px(o.x + sin(t * 9.0 + i * 2.0) * 7.0), _px(o.y - 10.0 - t * 38.0), 1.0, 1.0), Color(1.0, 0.75, 0.35, 1.0 - t))


## Snow in front of the fighters (replaces the petals).
func draw_front(ci: CanvasItem, cam_x: float, cam_y: float, frame: int) -> bool:
	for i in 60:
		var near := i % 5 == 0
		var sp := 0.55 + 0.35 * _hash(i) + (0.35 if near else 0.0)
		var y := fposmod(_hash(i + 100) * 280.0 + frame * sp + cam_y, 280.0) - 5.0
		var x := fposmod(_hash(i + 200) * 500.0 - frame * (0.25 + 0.3 * _hash(i + 300)) - cam_x * (1.1 if near else 0.7) + 5.0 * sin(frame * 0.02 + i), 500.0) - 10.0
		var d := 2.0 if near else (1.5 if i % 3 == 0 else 1.0)
		ci.draw_rect(Rect2(_px(x), _px(y), d, d), Color(0.9, 0.96, 1.0, 0.85 if near else 0.6))
	return true
