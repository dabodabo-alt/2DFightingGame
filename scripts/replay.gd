extends RefCounted
## Replays: the match's settings and seed plus what each human player's fighter received every game frame.
## CPU sides are not stored: they are rebuilt with the same level and the same seed, so they decide the same way.
## Files live in user://replays (JSON). The newest KEEP matches (and KEEP_DEMO CPU VS CPU matches) are kept.

const VER := 1
static var DIR := "user://replays"   # tests point this elsewhere so they never touch the player's replays
const KEEP := 10
const KEEP_DEMO := 2
const BYTES := 4   # per game frame: player 1 and player 2, 2 bytes each (pack_sim)

## Fighter input (x, y, lp..hk presses, srhold) -> 11 bits: l r u d, lp mp hp lk mk hk (pressed this frame), srhold.
static func pack_sim(inp: Dictionary) -> int:
	var x := int(inp.get("x", 0))
	var y := int(inp.get("y", 0))
	var c := int(x < 0) | int(x > 0) << 1 | int(y < 0) << 2 | int(y > 0) << 3
	var n := 4
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		if inp.get(b, false):
			c |= 1 << n
		n += 1
	if inp.get("srhold", false):
		c |= 1 << 10
	return c


static func unpack_sim(c: int) -> Dictionary:
	var r := {"x": (c >> 1 & 1) - (c & 1), "y": (c >> 3 & 1) - (c >> 2 & 1), "special": "", "srhold": c >> 10 & 1 == 1}
	var n := 4
	for b in ["lp", "mp", "hp", "lk", "mk", "hk"]:
		r[b] = c >> n & 1 == 1
		n += 1
	return r


## Saves a finished match. head: the settings (see main._rp_begin); frames: BYTES per game frame.
static func save(head: Dictionary, frames: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var d := head.duplicate()
	d["ver"] = VER
	d["n"] = frames.size()
	d["frames"] = "" if frames.is_empty() else Marshalls.raw_to_base64(frames.compress(FileAccess.COMPRESSION_ZSTD))
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var path := "%s/replay_%s_%03d.json" % [DIR, stamp, Time.get_ticks_msec() % 1000]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(d))
	f.close()
	_prune()
	return path


## Newest first. Each entry is the saved dictionary (frames still packed) plus "path".
static func list() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(DIR):
		return out
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	var names := Array(dir.get_files()).filter(func(s): return s.begins_with("replay_") and s.ends_with(".json"))
	names.sort()
	names.reverse()
	for nm in names:
		var d = _read(DIR + "/" + nm)
		if d is Dictionary:
			d["path"] = DIR + "/" + nm
			out.append(d)
	return out


## The frames of a listed replay (empty when the file is broken).
static func frames_of(d: Dictionary) -> PackedByteArray:
	var raw := Marshalls.base64_to_raw(str(d.get("frames", "")))
	if raw.is_empty() or int(d.get("n", 0)) <= 0:
		return PackedByteArray()
	return raw.decompress(int(d.get("n", 0)), FileAccess.COMPRESSION_ZSTD)


static func code_at(frames: PackedByteArray, f: int, side: int) -> int:
	var at := f * BYTES + side * 2
	if at + 1 >= frames.size():
		return 0
	return frames.decode_u16(at)


static func _read(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d


static func _prune() -> void:
	var kept := {"demo": 0, "other": 0}
	for d in list():
		var g := "demo" if str(d.get("mode", "")) == "demo" else "other"
		kept[g] += 1
		if kept[g] > (KEEP_DEMO if g == "demo" else KEEP):
			DirAccess.remove_absolute(str(d["path"]))
