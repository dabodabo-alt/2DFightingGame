extends RefCounted
## Copies an object's script variables into a dictionary and back (for main.save_state / load_state).
## Arrays and dictionaries are copied deeply so later changes don't leak into the saved copy; objects inside
## them (the fighters a projectile or a TIME STOP points at) stay references, which is right because the
## same fighter objects live for the whole match. Names in `shared` are kept by reference: data that is
## never changed in place (character data, palette, the current move's row in MOVES).

static var _names := {}   # script -> its variable names (get_property_list is slow, so it is read once)


static func capture(obj: Object, skip: Array = [], shared: Array = []) -> Dictionary:
	var scr = obj.get_script()
	if not _names.has(scr):
		var names := []
		for p in obj.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(p["name"])
		_names[scr] = names
	var out := {}
	for n in _names[scr]:
		if n in skip:
			continue
		out[n] = copy(obj.get(n), n in shared)
	return out


static func apply(obj: Object, d: Dictionary, shared: Array = []) -> void:
	for n in d:
		obj.set(n, copy(d[n], n in shared))


static func copy(v, shared: bool):
	if shared:
		return v
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	if v is PackedByteArray or v is PackedInt32Array or v is PackedFloat32Array or v is PackedVector2Array \
			or v is PackedStringArray or v is PackedInt64Array or v is PackedFloat64Array:
		return v.duplicate()
	return v


## A copy of v with objects replaced by their index in `known` (so it can be printed or hashed).
static func plain(v, known: Array):
	if v is Object:
		var i := known.find(v)
		return "<obj%d>" % i
	if v is Array:
		return v.map(func(x): return plain(x, known))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = plain(v[k], known)
		return d
	return v
