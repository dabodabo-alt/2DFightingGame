extends "res://scripts/stage.gd"
## Shared base of the newer stages (stage_fjord.gd, stage_neon.gd). Everything that does not move is painted into
## images by `_build` (safe to run on a thread: main builds these stages in the background) and becomes textures on
## the first draw. The crowd is a sprite atlas and the floor one strip per row, so a frame needs few draw calls.
## Painting helpers take game units; image x 0 is X0 (a few units left of the screen, for the screen shake).

const PF = preload("res://scripts/pixel_font.gd")
const X0 := -8.0
const FAN_W := 20.0        # one crowd sprite cell
const FAN_H := 36.0
const FAN_KINDS := 10

var layers := {}           # name -> Image until the first draw, then ImageTexture
var strips: Array = []     # floor rows: {y, h, par, tex}
var fan_y := 194.0         # height of the crowd's heads
var fan_gap := Vector2(7.0, 11.0)


func _init() -> void:
	super()
	_build_lights()


## White pictures for `_glow` and `_fade`. Pasting a small picture is much cheaper than sending the engine a new
## polygon every frame (each one is its own upload to the GPU), and neighbours share a draw call.
func _build_lights() -> void:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5) / (n * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	layers["glow"] = img
	for k in 2:
		var g := Image.create_empty(1, n, false, Image.FORMAT_RGBA8)
		for y in n:
			var a := (y + 0.5) / n
			g.set_pixel(0, y, Color(1, 1, 1, a if k == 0 else 1.0 - a))
		layers[["fade_in", "fade_out"][k]] = g


## An empty layer wide enough to scroll at parallax `par`.
func _layer(par: float) -> Image:
	return Image.create_empty(int(W + (STAGE_W - W) * par - X0 * 2.0) * S, H * S, false, Image.FORMAT_RGBA8)


func _upload() -> void:
	for k in layers:
		if layers[k] is Image:
			layers[k] = ImageTexture.create_from_image(layers[k])
	for r in strips:
		if r["tex"] is Image:
			r["tex"] = ImageTexture.create_from_image(r["tex"])


func _draw_layer(ci: CanvasItem, key: String, cam_x: float, par: float, y: float) -> void:
	_tex(ci, layers[key], Vector2(X0 - _px(cam_x * par), y))


# ------------------------------------------------------------------ painting

## _fr for layers: x is a screen coordinate at scroll 0.
func _r(img: Image, x: float, y: float, w: float, h: float, c: Color) -> void:
	_fr(img, x - X0, y, w, h, c)


## Any simple polygon.
func _fill(img: Image, pts: Array, c: Color, off := Vector2(-X0, 0)) -> void:
	var tp: Array = []
	var y0 := INF
	var y1 := -INF
	for p in pts:
		var q: Vector2 = ((p as Vector2) + off) * S
		tp.append(q)
		y0 = minf(y0, q.y)
		y1 = maxf(y1, q.y)
	for ty in range(maxi(0, int(floor(y0))), mini(img.get_height(), int(ceil(y1)))):
		var sy := ty + 0.5
		var xs: Array = []
		for i in tp.size():
			var a: Vector2 = tp[i]
			var b: Vector2 = tp[(i + 1) % tp.size()]
			if (a.y <= sy) != (b.y <= sy):
				xs.append(a.x + (sy - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			var l := int(roundf(xs[i]))
			var r := int(roundf(xs[i + 1]))
			if r > l:
				img.fill_rect(Rect2i(l, ty, r - l, 1), c)


func _disc(img: Image, ctr: Vector2, r: float, c: Color, off := Vector2(-X0, 0)) -> void:
	var pts: Array = []
	for i in 16:
		pts.append(ctr + Vector2.from_angle(TAU * i / 16.0) * r)
	_fill(img, pts, c, off)


func _bar(img: Image, a: Vector2, b: Vector2, w: float, c: Color, off := Vector2(-X0, 0)) -> void:
	var n := (b - a).orthogonal().normalized() * w * 0.5
	_fill(img, [a + n, b + n, b - n, a - n], c, off)


## Vertical gradient, dithered between 48 levels.
func _paint_sky(img: Image, cols: Array, h: float) -> void:
	var q := 48
	var levels: Array = []
	for i in q + 1:
		levels.append(_grad(cols, float(i) / q))
	for y in mini(int(h * S), img.get_height()):
		var g := float(y) / (h * S) * q
		var k := mini(int(g), q - 1)
		img.fill_rect(Rect2i(0, y, img.get_width(), 1), levels[k])
		for x in img.get_width():
			if g - k > _dither(x, y):
				img.set_pixel(x, y, levels[k + 1])


## Text of the pixel font as solid dots of `d` units; vertical = one letter under the other.
func _letters(img: Image, x: float, y: float, text: String, d: float, c: Color, vertical := false) -> void:
	for ch in text:
		var rows: Array = PF.G.get(ch, [])
		for ry in rows.size():
			for rx in (rows[ry] as String).length():
				if rows[ry][rx] == "#":
					_r(img, x + rx * d, y + ry * d, d, d, c)
		if vertical:
			y += 8.5 * d
		else:
			x += 6.0 * d


# ------------------------------------------------------------------ crowd and floor

## Paints the atlas (FAN_KINDS looks, second row = arms up) and scatters the spectators.
func _build_fans(seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create_empty(int(FAN_W * S) * FAN_KINDS, int(FAN_H * S) * 2, false, Image.FORMAT_RGBA8)
	for k in FAN_KINDS:
		for up in 2:
			_paint_fan(img, Vector2(k * FAN_W + FAN_W * 0.5, up * FAN_H + 14.0), k, up == 1)
	layers["fans"] = img
	crowd.clear()
	var x := -10.0
	while x < W + (STAGE_W - W) * 0.8 + 20.0:
		crowd.append({"x": x, "h": rng.randf_range(0.0, 5.0), "k": rng.randi_range(0, FAN_KINDS - 1),
			"ph": rng.randf() * TAU, "arm": rng.randi_range(0, 2) == 0})
		x += rng.randf_range(fan_gap.x, fan_gap.y)


## One spectator with the head centred on `o` (image position in units).
func _paint_fan(_img: Image, _o: Vector2, _kind: int, _up: bool) -> void:
	pass


func _draw_fans(ci: CanvasItem, cam_x: float, frame: int) -> void:
	var off := -_px(cam_x * 0.8)
	for p in crowd:
		var x: float = float(p["x"]) + off
		if x < -12.0 or x > W + 12.0:
			continue
		var bob := -absf(sin(frame * 0.22 + float(p["ph"]))) * excite * 2.5
		bob += 0.5 if sin(frame * 0.05 + float(p["ph"])) > 0.0 else 0.0   # breathing
		var up := 1 if excite > 1.2 and p["arm"] else 0
		ci.draw_texture_rect_region(layers["fans"], Rect2(_px(x - FAN_W * 0.5), _px(fan_y + float(p["h"]) + bob - 14.0), FAN_W, FAN_H),
			Rect2(int(p["k"]) * FAN_W * S, up * FAN_H * S, FAN_W * S, FAN_H * S))


## Same rows as the first stage's planks: taller and faster toward the viewer.
func _build_floor_rows() -> void:
	var y := float(FLOOR_TOP)
	var h := 4.0
	var row := 0
	while y < H:
		var par := 0.9 + 0.2 * (y - FLOOR_TOP) / float(H - FLOOR_TOP)
		var img := Image.create_empty(int(W + (STAGE_W - W) * par - X0 * 2.0) * S, int(h * S), false, Image.FORMAT_RGBA8)
		_paint_row(img, row, h)
		strips.append({"y": y, "h": h, "par": par, "tex": img})
		y += h
		h += 1.0
		row += 1


func _paint_row(_img: Image, _row: int, _h: float) -> void:
	pass


func _draw_rows(ci: CanvasItem, cam_x: float) -> void:
	for r in strips:
		_tex(ci, r["tex"], Vector2(X0 - _px(cam_x * float(r["par"])), float(r["y"])))


# ------------------------------------------------------------------ live drawing

## Vertical colour fade. One end must be transparent (same colour, alpha 0).
func _fade(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	if top.a <= 0.0:
		ci.draw_texture_rect(layers["fade_in"], r, false, bottom)
	else:
		ci.draw_texture_rect(layers["fade_out"], r, false, top)


## Soft round light (transparent at the rim).
func _glow(ci: CanvasItem, c: Vector2, rad: Vector2, col: Color) -> void:
	ci.draw_texture_rect(layers["glow"], Rect2(c - rad, rad * 2.0), false, col)


## Repeatable pseudo random 0..1.
static func _hash(n: int) -> float:
	return fposmod(sin(n * 12.9898) * 43758.547, 1.0)
