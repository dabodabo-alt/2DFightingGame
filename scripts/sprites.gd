extends RefCounted
## Pixel art fighters (試作). art/<name>.dat holds every frame as palette indices (made by tools/sprites).
## Drawing only: the frame is chosen from the fighter's pose and timers, nothing here feeds back into the match.
##
## A frame belongs to a target pose ("to"): "key" = the pose itself, "mid" = on the way to it, "loop" = idle / walk /
## crouch / win cycles, "roll" = the ukemi roll. The one whose skeleton is closest to draw_pose is shown.

const TONES := 6
const FIXED := ["140c14", "6e1420", "b8a8a0", "f8f4ea", "ffdc64", "d89620"]   # eyes, mouth, teeth, gold
const COOL := Color(0.10, 0.04, 0.16)
const WARM := Color(1.0, 0.97, 0.84)
const LOOP_STEP := {"idle": 6, "walk": 2, "crouch": 12, "win": 10}   # game frames per picture
const LOOP_NEAR := 40.0   # squared joint distance at which a settled pose starts its loop

static var sheets := {}      # name -> {scale, frames, by, data}
static var textures := {}    # "name|palette key" -> {frame index: ImageTexture}


static func sheet(char_name: String) -> Dictionary:
	if sheets.has(char_name):
		return sheets[char_name]
	var out := {}
	var f := FileAccess.open("res://art/%s.dat" % char_name.to_lower(), FileAccess.READ)
	if f != null:
		var head = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var raw := f.get_buffer(f.get_length() - f.get_position()).decompress(int(head["size"]), FileAccess.COMPRESSION_DEFLATE)
		if raw.size() == int(head["size"]):
			out = _index(head, raw)
	if out.is_empty():
		push_warning("no pixel art for " + char_name)
	sheets[char_name] = out
	return out


static func _index(head: Dictionary, raw: PackedByteArray) -> Dictionary:
	var frames := []
	var by := {}
	var at := 0
	for fr in head["frames"]:
		var j := PackedVector2Array()
		for i in range(0, fr["j"].size(), 2):
			j.append(Vector2(fr["j"][i], fr["j"][i + 1]))
		var w := int(fr["w"])
		var h := int(fr["h"])
		var to: String = fr["to"]
		if not by.has(to):
			by[to] = {"loop": [], "still": []}
		by[to]["loop" if fr["k"] in ["loop", "roll"] else "still"].append(frames.size())
		frames.append({"w": w, "h": h, "off": Vector2(fr["ox"], fr["oy"]), "at": at, "j": j, "name": fr["n"]})
		at += w * h
	return {"scale": float(head["scale"]), "frames": frames, "by": by, "data": raw}


static func _dist(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var d := 0.0
	for i in a.size():
		d += a[i].distance_squared_to(b[i])
	return d


## Index of the frame to show for this pose name and blended skeleton. t = animation clock, back = walking backwards,
## turn = 0..1 through a roll.
static func pick(sh: Dictionary, pose_name: String, pose: PackedVector2Array, t: int, back := false, turn := -1.0) -> int:
	var pn := pose_name
	if pn == "idle2":
		pn = "idle"
	elif pn.begins_with("walk"):
		pn = "walk"
	if not sh["by"].has(pn):
		pn = "idle"
	var set_: Dictionary = sh["by"][pn]
	var loop: Array = set_["loop"]
	if pn == "roll" and turn >= 0.0:
		return loop[int(roundf(turn * loop.size())) % loop.size()]
	var at := 0
	if not loop.is_empty():
		at = int(t / float(LOOP_STEP.get(pn, 6))) % loop.size()
		if back:
			at = loop.size() - 1 - at
		if pn == "walk":
			return loop[at]
	var best := -1
	var bd := INF
	if not loop.is_empty():
		best = loop[at]
		bd = _dist(sh["frames"][best]["j"], pose) - LOOP_NEAR
	for i in set_["still"]:
		var d := _dist(sh["frames"][i]["j"], pose)
		if d < bd:
			bd = d
			best = i
	return best


static func _ramp(base: Color, shade: Color) -> Array:
	return [shade.lerp(COOL, 0.80), shade.lerp(COOL, 0.42), shade.lerp(base, 0.12), base, base.lerp(WARM, 0.26), base.lerp(WARM, 0.58)]


## 37 colours (index 0 = transparent). mode: "" = normal, "white" = hit flash, "flat" = plain white silhouette.
static func palette(pal: Dictionary, mode: String) -> PackedInt32Array:
	var cols: Array = [Color(0, 0, 0, 0)]
	for p in [[pal["gi"], pal["gi_dark"]], [pal["skin"], pal["skin_dark"]], [pal["hair"], pal["hair"].lerp(COOL, 0.35)],
			[pal["band"], pal["band"].lerp(COOL, 0.35)], [pal["belt"], pal["belt"].lerp(COOL, 0.35)]]:
		cols.append_array(_ramp(p[0], p[1]))
	for h in FIXED:
		cols.append(Color(h))
	var out := PackedInt32Array()
	for i in cols.size():
		var c: Color = cols[i]
		if i > 0 and mode == "flat":
			c = Color.WHITE
		elif i > 0 and mode == "white":
			c = c.lerp(Color(0.97, 0.97, 1.0), 0.35 if (i - 1) % TONES == 0 else 0.86)
		out.append(c.to_abgr32())
	return out


static func texture(char_name: String, sh: Dictionary, idx: int, pal: Dictionary, mode := "") -> ImageTexture:
	var key := char_name + "|flat"
	if mode != "flat":
		key = "%s|%s|%s%s%s%s%s" % [char_name, mode, pal["gi"].to_html(), pal["hair"].to_html(), pal["band"].to_html(), pal["belt"].to_html(), pal["skin"].to_html()]
	if not textures.has(key):
		textures[key] = {"pal": palette(pal, mode)}
	var got: Dictionary = textures[key]
	if got.has(idx):
		return got[idx]
	var fr: Dictionary = sh["frames"][idx]
	var n: int = fr["w"] * fr["h"]
	var src: PackedByteArray = (sh["data"] as PackedByteArray).slice(fr["at"], fr["at"] + n)
	var lut: PackedInt32Array = got["pal"]
	var px := PackedInt32Array()
	px.resize(n)
	for i in n:
		px[i] = lut[src[i]]
	var tex := ImageTexture.create_from_image(Image.create_from_data(fr["w"], fr["h"], false, Image.FORMAT_RGBA8, px.to_byte_array()))
	got[idx] = tex
	return tex


static func blit(ci: CanvasItem, origin: Vector2, facing: int, sh: Dictionary, idx: int, tex: Texture2D, tint := Color.WHITE) -> void:
	var fr: Dictionary = sh["frames"][idx]
	var size := Vector2(fr["w"], fr["h"]) / float(sh["scale"])
	var off: Vector2 = fr["off"]
	if facing >= 0:
		ci.draw_texture_rect(tex, Rect2(origin + off, size), false, tint)
	else:
		# a negative width mirrors the picture; the rectangle still starts at its left edge
		ci.draw_texture_rect(tex, Rect2(origin + Vector2(-off.x - size.x, off.y), Vector2(-size.x, size.y)), false, tint)
