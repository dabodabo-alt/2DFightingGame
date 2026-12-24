extends RefCounted
## Music of the added stages, composed and synthesized here (the first stage's tune is in sfx.gd).
## render(track) only does arithmetic, so sfx runs it on a thread. The result is a seamless loop: every note tail
## and echo that runs past the end is wrapped to the beginning.

const RATE := 22050
const LOUDNESS := 0.16   # RMS every tune is brought to (about the same as the first stage's)

static var cancel := false         # the game is closing: stop as soon as possible

var buf := PackedFloat32Array()    # the mix
var lead := PackedFloat32Array()   # voices that get the echo
var rng := RandomNumberGenerator.new()


## 16-bit mono samples of tune `track` (1 = FROZEN FJORD, 2 = NEON ROOFTOP).
func render(track: int) -> PackedByteArray:
	rng.seed = track
	if track == 1:
		_fjord()
	else:
		_neon()
	if cancel:
		return PackedByteArray()
	var sum := 0.0
	for v in buf:
		sum += v * v
	var k := LOUDNESS / sqrt(sum / buf.size())
	var out := PackedByteArray()
	out.resize(buf.size() * 2)
	for i in buf.size():
		out.encode_s16(i * 2, int(tanh(buf[i] * k) * 32000.0))   # soft limit
	return out


# ------------------------------------------------------------------ instruments

func _hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


## One note. kind: "saw", "sq" (duty) or "tri"; cut 0..1 = low-pass (1 = open); att / rel in seconds;
## sag = share of the volume lost along the note; vib = vibrato depth (fades in).
func _note(to: PackedFloat32Array, start: int, dur: float, m: float, kind: String, vol: float,
		cut := 1.0, att := 0.005, rel := 0.04, sag := 0.5, duty := 0.5, vib := 0.0) -> void:
	if cancel:
		return
	var n := int(dur * RATE)
	var size := to.size()
	var a := maxf(att * RATE, 1.0)
	var r := maxf(rel * RATE, 1.0)
	var total := n + int(r)
	var step := _hz(m) / RATE
	var ph := 0.0
	var lp := 0.0
	for i in total:
		var st := step
		if vib > 0.0:
			st *= 1.0 + vib * minf(1.0, i / 5000.0) * sin(i * 0.0016)
		ph += st
		if ph >= 1.0:
			ph -= 1.0
		var s := 0.0
		if kind == "tri":
			s = 4.0 * absf(ph - 0.5) - 1.0
		elif kind == "saw":
			s = 2.0 * ph - 1.0 - _blep(ph, st)
		else:
			var q := ph - duty
			if q < 0.0:
				q += 1.0
			s = (1.0 if ph < duty else -1.0) + _blep(ph, st) - _blep(q, st)
		lp += (s - lp) * cut
		var env := minf(1.0, i / a) * (1.0 - sag * minf(1.0, float(i) / n))
		if i > n:
			env *= 1.0 - (i - n) / r
		to[(start + i) % size] += lp * vol * env


## Rounds the jump of a saw / pulse wave (less aliasing on high notes).
func _blep(p: float, dt: float) -> float:
	if p < dt:
		var t := p / dt
		return t + t - t * t - 1.0
	if p > 1.0 - dt:
		var t := (p - 1.0) / dt
		return t * t + t + t + 1.0
	return 0.0


## Drum hit: a falling sine plus filtered noise. bright 0..1: 1 = hiss, low = thud.
func _hit(dur: float, f0: float, f1: float, body: float, noise: float, bright: float, body_pow := 2.0, noise_pow := 3.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		ph += lerpf(f1, f0, pow(1.0 - t, 6.0)) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * bright
		var nz := w - lp if bright > 0.7 else lp
		out[i] = (sin(ph * TAU) * body * pow(1.0 - t, body_pow) + nz * noise * pow(1.0 - t, noise_pow)) * minf(1.0, i / 20.0)
	return out


func _add(start: int, src: PackedFloat32Array, vol := 1.0) -> void:
	if cancel:
		return
	var size := buf.size()
	for i in src.size():
		buf[(start + i) % size] += src[i] * vol


## Plays a line written as one entry per grid step: a note number, 0 = rest, -1 = hold the note before.
func _line(notes: Array, unit: int, fn: Callable) -> void:
	for i in notes.size():
		var m: int = notes[i]
		if m <= 0:
			continue
		var l := 1
		while i + l < notes.size() and int(notes[i + l]) == -1:
			l += 1
		fn.call(i * unit, float(l * unit) / RATE, m)


## Mixes the echo bus in: delay of `d` samples, two repeats.
func _echo(d: int, a: float, b: float) -> void:
	var size := buf.size()
	for i in size:
		buf[i] += lead[i] + lead[(i - d + size) % size] * a + lead[(i - d * 2 + size) % size] * b


func _start(samples: int) -> void:
	buf = PackedFloat32Array()
	buf.resize(samples)
	lead = PackedFloat32Array()
	lead.resize(samples)


# ------------------------------------------------------------------ FROZEN FJORD

## D dorian, a galloping 6/8 at 118: a bowed-string melody over a drone, big skin drums, a low choir in the last part.
func _fjord() -> void:
	var u := int(60.0 / 118.0 / 3.0 * RATE)   # an eighth note
	_start(u * 6 * 24)
	var melody := [
		74, -1, 69, 74, 76, 77,   76, -1, 74, 69, -1, -1,   72, -1, 67, 72, 74, 76,   74, -1, 71, 67, -1, -1,
		74, -1, 69, 74, 76, 77,   81, -1, 77, 72, -1, 77,   79, 77, 76, 72, -1, 76,   74, -1, -1, -1, -1, 0,
		74, 76, 77, 81, -1, 77,   76, 77, 76, 74, -1, 69,   72, 74, 76, 79, -1, 76,   74, -1, 71, 74, -1, -1,
		77, -1, 81, 86, -1, 84,   81, -1, 77, 81, -1, -1,   79, -1, 76, 72, 74, 76,   74, -1, -1, 74, 0, 0,
		81, -1, -1, 84, -1, 81,   79, -1, -1, -1, 76, 79,   83, -1, -1, 81, -1, 79,   81, -1, -1, -1, -1, -1,
		77, -1, 79, 81, -1, 84,   84, -1, 79, 76, -1, 79,   76, -1, 72, 69, -1, 72,   69, -1, 73, 76, -1, 73,
	]
	_line(melody, u, func(at: int, d: float, m: int):
		_note(lead, at, d * 0.95, m, "saw", 0.21, 0.52, 0.018, 0.07, 0.25, 0.5, 0.006)
		_note(lead, at, d * 0.95, m + 0.07, "sq", 0.11, 0.45, 0.03, 0.07, 0.25, 0.3, 0.004))
	# second part: a lower string joins an octave below
	_line(melody.slice(48, 96), u, func(at: int, d: float, m: int):
		_note(lead, at + u * 48, d * 0.95, m - 12, "saw", 0.12, 0.4, 0.02, 0.07, 0.25, 0.5, 0.005))
	# chords: [root, third, fifth] per bar
	var dm := [38, 41, 45]
	var c := [36, 40, 43]
	var g := [43, 47, 50]
	var f := [41, 45, 48]
	var am := [45, 48, 52]
	var a := [45, 49, 52]
	var chords := [dm, dm, c, g, dm, f, c, dm,   dm, dm, c, g, dm, f, c, dm,   f, c, g, dm, f, c, am, a]
	var gallop := [0, -1, 0, 0, 7, 0]
	for b in 24:
		var at := b * 6 * u
		var ch: Array = chords[b]
		for i in 6:
			if gallop[i] >= 0:
				_note(buf, at + i * u, (2 if i == 0 else 1) * u * 0.9 / RATE, int(ch[0]) + int(gallop[i]), "tri", 0.25, 0.8, 0.004, 0.03, 0.55)
		if b < 16:   # plucked strings on the off-beats
			for i in [1, 2, 4, 5]:
				_note(lead, at + i * u, 0.08, int(ch[i % 3]) + 24, "sq", 0.075, 0.7, 0.002, 0.12, 0.7, 0.2)
		else:        # choir
			for k in 3:
				_note(lead, at, u * 5.8 / RATE, int(ch[k]) + 12.05, "saw", 0.10, 0.14, 0.09, 0.15, 0.1, 0.5, 0.004)
				_note(lead, at, u * 5.8 / RATE, int(ch[k]) + 23.94, "tri", 0.07, 0.4, 0.12, 0.15, 0.1, 0.5, 0.004)
	for part in 6:   # drone: the open fifth D-A
		for m in [38.0, 45.0, 50.06]:
			_note(buf, part * 24 * u, 24.0 * u / RATE, m, "saw", 0.05, 0.10, 0.3, 0.3, 0.0)
	var drum := _hit(0.42, 165, 55, 0.5, 0.45, 0.15)
	var tom := _hit(0.26, 220, 110, 0.32, 0.35, 0.25)
	var rim := _hit(0.07, 0, 0, 0.0, 0.45, 0.5)
	var bells := _hit(0.06, 0, 0, 0.0, 0.16, 0.8)
	for b in 24:
		var at := b * 6 * u
		_add(at, drum)
		_add(at + 3 * u, tom, 0.9)
		_add(at + 2 * u, rim, 0.7)
		_add(at + 5 * u, rim, 0.9)
		for i in 6:
			_add(at + i * u, bells, 1.0 if i % 3 == 0 else 0.55)
		if b % 4 == 3:
			_add(at + 4 * u, tom)
			_add(at + 5 * u, tom, 1.1)
		if b >= 16:
			_add(at + 3 * u, drum, 0.8)
	_echo(u * 3, 0.30, 0.12)


# ------------------------------------------------------------------ NEON ROOFTOP

## E minor at 138: a pulsing octave bass that ducks under a four-on-the-floor kick, glassy arpeggios, a wide saw lead.
func _neon() -> void:
	var s := int(60.0 / 138.0 / 4.0 * RATE)   # a sixteenth note
	_start(s * 16 * 16)
	var em := [40, 43, 47]
	var c := [36, 40, 43]
	var g := [43, 47, 50]
	var d := [38, 42, 45]
	var am := [45, 48, 52]
	var b7 := [35, 39, 42]
	var chords := [em, c, g, d, em, c, am, b7,   c, d, em, g, c, d, b7, b7]
	# bass and pads first: they are ducked by the kick
	for b in 16:
		var at := b * 16 * s
		var ch: Array = chords[b]
		for i in 16:
			if i % 4 == 0:
				continue   # the kick's place
			var up := 12 if i % 4 == 2 or i == 15 else 0
			_note(buf, at + i * s, s * 0.8 / RATE, int(ch[0]) + up, "saw", 0.21, 0.26 + 0.10 * sin(b * 0.8 + i * 0.4), 0.003, 0.02, 0.5)
		_note(buf, at, 15.5 * s / RATE, int(ch[0]), "tri", 0.08, 0.7, 0.01, 0.05, 0.2)
		for k in 3:
			_note(buf, at, 15.0 * s / RATE, int(ch[k]) + 24.06, "saw", 0.05, 0.2, 0.05, 0.1, 0.2)
			_note(buf, at, 15.0 * s / RATE, int(ch[k]) + 23.94, "saw", 0.05, 0.2, 0.05, 0.1, 0.2)
	for i in buf.size():
		var t := float(i % (s * 4)) / (s * 4)
		buf[i] *= 0.3 + 0.7 * minf(1.0, t * 1.9)
	var arp := [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 3, 1, 2]
	for b in 16:
		var ch: Array = chords[b]
		for i in 16:
			var k: int = arp[i]
			var m: int = int(ch[k % 3]) + 24 + (12 if k == 3 else 0) + (12 if b >= 8 else 0)
			_note(lead, (b * 16 + i) * s, 0.03, m, "sq", 0.07 if i % 4 != 0 else 0.095, 0.85, 0.002, 0.09, 0.6, 0.125)
	var melody := [
		0, 71, -1, 74, 76, -1, -1, 74,   79, -1, 76, -1, 72, -1, 74, -1,   74, -1, -1, 71, -1, 67, 71, 74,   78, -1, 74, -1, 69, -1, -1, -1,
		0, 71, -1, 74, 76, -1, -1, 79,   84, -1, 83, -1, 79, -1, 76, -1,   81, -1, 79, 76, -1, 72, 76, -1,   75, -1, 78, -1, 83, -1, -1, -1,
		84, -1, 83, 84, -1, 79, -1, 76,   86, -1, 84, 86, -1, 81, -1, 78,   88, -1, -1, 86, -1, 83, -1, 79,   83, -1, 86, -1, 83, 79, 74, -1,
		84, 83, 84, -1, 88, -1, 84, -1,   86, 84, 86, -1, 90, -1, 86, -1,   87, -1, -1, -1, 83, -1, 78, -1,   83, -1, 75, 78, 83, 87, 0, 0,
	]
	_line(melody, s * 2, func(at: int, dur: float, m: int):
		for det in [-0.09, 0.09]:
			_note(lead, at, dur * 0.92, m + det, "saw", 0.14, 0.65, 0.006, 0.06, 0.35, 0.5, 0.004)
		_note(lead, at, dur * 0.92, m - 12, "sq", 0.07, 0.4, 0.006, 0.06, 0.35, 0.35))
	var kick := _hit(0.22, 260, 48, 0.68, 0.14, 0.5)
	var snare := _hit(0.24, 247, 165, 0.16, 0.45, 0.75, 4.0, 1.6)
	var hat := _hit(0.035, 0, 0, 0.0, 0.17, 0.85)
	var open := _hit(0.13, 0, 0, 0.0, 0.17, 0.85, 1.0, 1.8)
	var tom := _hit(0.2, 240, 110, 0.5, 0.1, 0.3)
	var crash := _hit(1.4, 0, 0, 0.0, 0.2, 0.8, 1.0, 2.2)
	_add(0, crash)
	_add(8 * 16 * s, crash)
	for b in 16:
		for i in 16:
			var at := (b * 16 + i) * s
			if i % 4 == 0:
				_add(at, kick)
			if i == 4 or i == 12:
				_add(at, snare)
			if i % 4 == 2:
				_add(at, open)
			else:
				_add(at, hat, 1.0 if i % 2 == 0 else 0.6)
			if b % 8 == 7 and i >= 10:
				_add(at, tom if i % 2 == 0 else snare, 0.55 + (i - 10) * 0.07)
	_echo(s * 3, 0.34, 0.15)
