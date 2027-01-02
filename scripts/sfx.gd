extends Node
## Chiptune sound effects and background music, synthesized at startup (no audio files needed).

const RATE := 22050
const Music = preload("res://scripts/music.gd")

var players: Array[AudioStreamPlayer] = []
var sounds := {}
var bgm: AudioStreamPlayer
var _next := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		players.append(p)
	bgm = AudioStreamPlayer.new()
	bgm.volume_db = -13.0
	add_child(bgm)
	_build_sounds()
	music_thread = Thread.new()
	music_thread.start(func(): return [Music.new().render(1), Music.new().render(2)])


## Volume 0..10 (10 = the original mix, 0 = silent).
func set_volumes(bgm_v: int, se_v: int) -> void:
	for p in players:
		p.volume_db = -4.0 + _vol_db(se_v)
	bgm_db = -13.0 + _vol_db(bgm_v)
	_apply_bgm_volume()


func _vol_db(v: int) -> float:
	return -80.0 if v <= 0 else linear_to_db(v / 10.0)


## Rollback: while main simulates a game frame it sets frame_key to that frame's number (-1 otherwise).
## A sound asked for again in the same game frame (the same name, the same n-th time) after main went back
## and played the frame again is not played twice. A sound the corrected frames add still plays.
var frame_key := -1
var _heard := {}      # game frame -> {"name:n": true}
var _count := {}      # name -> times asked for since the current game frame began
var played := 0       # sounds actually started (tests)


## Forget the game frames heard so far (a new match counts its frames from 1 again).
func reset_heard() -> void:
	_heard.clear()
	_count.clear()


## main calls this as each game frame begins (k = its number; the same k again when the frame is played again).
func begin_frame(k: int) -> void:
	frame_key = k
	_count.clear()


func play(sound_name: String, pitch: float = 1.0) -> void:
	if not sounds.has(sound_name):
		return
	if frame_key >= 0:
		var n: int = _count.get(sound_name, 0)
		_count[sound_name] = n + 1
		var key := "%s:%d" % [sound_name, n]
		if not _heard.has(frame_key):
			_heard[frame_key] = {}
			for f in _heard.keys():
				if int(f) < frame_key - 120:
					_heard.erase(f)
		if _heard[frame_key].has(key):
			return
		_heard[frame_key][key] = true
	played += 1
	var p := players[_next]
	_next = (_next + 1) % players.size()
	p.stream = sounds[sound_name]
	p.pitch_scale = pitch
	p.play()


## One tune per stage. The first is made when the music starts, the others on a thread after start-up.
const FADE := 18              # frames to fade the old tune out
var tunes: Array = [null, null, null]
var tune := 0                 # the tune playing
var bgm_db := -13.0
var fade := 1.0
var music_thread: Thread = null


func play_music() -> void:
	if tunes[0] == null:
		tunes[0] = _build_bgm()
	if bgm.stream == null:
		bgm.stream = tunes[tune]
	if not bgm.playing:
		bgm.play()


func stop_music() -> void:
	bgm.stop()


## Called every frame with the tune the current stage wants: the old one fades out, then the new one starts.
## A tune that is not ready yet is simply waited for while the old one keeps playing.
func want_tune(t: int) -> void:
	if music_thread != null and not music_thread.is_alive():
		_take_tunes()
	if t == tune:
		if fade < 1.0:
			fade = minf(1.0, fade + 2.0 / FADE)
			_apply_bgm_volume()
		return
	if tunes[t] == null:
		return
	fade -= 1.0 / FADE
	if fade <= 0.0 or not bgm.playing:
		fade = 1.0
		tune = t
		var on := bgm.playing
		bgm.stream = tunes[t]
		if on:
			bgm.play()
	_apply_bgm_volume()


func _apply_bgm_volume() -> void:
	bgm.volume_db = bgm_db + linear_to_db(maxf(fade, 0.001))


func _take_tunes() -> void:
	var made: Array = music_thread.wait_to_finish()
	music_thread = null
	for i in 2:
		tunes[i + 1] = _loop(made[i])


func _exit_tree() -> void:
	if music_thread != null:
		Music.cancel = true
		music_thread.wait_to_finish()
		music_thread = null


# ------------------------------------------------------------------ synthesis

func _wav(buf: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := _loop(bytes)
	if not loop:
		w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return w


## A looping stream of 16-bit mono samples.
func _loop(bytes: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = bytes.size() / 2
	return w


## wave: "sq", "tri", "sine", "noise" (for noise, frequency = sample-and-hold rate)
func _tone(dur: float, f0: float, f1: float, wave: String, vol: float, env_pow: float = 2.0,
		duty: float = 0.5, vib: float = 0.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var nz := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := lerpf(f0, f1, t) * (1.0 + vib * sin(float(i) / RATE * TAU * 12.0))
		ph += f / RATE
		var s := 0.0
		if wave == "noise":
			if ph >= 1.0:
				ph -= floorf(ph)
				nz = randf_range(-1.0, 1.0)
			s = nz
		else:
			var p := ph - floorf(ph)
			if wave == "sq":
				s = 1.0 if p < duty else -1.0
			elif wave == "tri":
				s = 4.0 * absf(p - 0.5) - 1.0
			else:
				s = sin(p * TAU)
		out[i] = s * vol * pow(1.0 - t, env_pow)
	return out


## Wind: hiss through a narrow filter whose pitch climbs and falls back, with `pulse` pulses a second.
## base .. base + rise = the pitch of the main band in Hz.
func _gale(dur: float, vol: float, base := 380.0, rise := 1500.0, pulse := 7.5) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	var low2 := 0.0
	var band2 := 0.0
	for i in n:
		var t := float(i) / float(n)
		var climb := sin(pow(t, 0.6) * PI)                     # peaks early, then dies away
		var whirl := 0.5 - 0.5 * cos(t * dur * TAU * pulse)   # 7.5 = two in the 16 frames of the 623P turn
		var hiss := randf_range(-1.0, 1.0)
		var f := 2.0 * sin(PI * (base + rise * climb + 260.0 * whirl) / RATE)
		low += f * band
		band += f * (hiss - low - 0.32 * band)
		var f2 := 2.0 * sin(PI * (base * 2.4 + rise * 1.73 * climb) / RATE)
		low2 += f2 * band2
		band2 += f2 * (hiss - low2 - 0.7 * band2)
		out[i] = (band * 0.42 + band2 * 0.16) * vol * minf(1.0, t * 22.0) * pow(1.0 - t, 1.3) * (0.55 + 0.45 * whirl if pulse > 0.0 else 1.0)
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := a.duplicate() if a.size() >= b.size() else b.duplicate()
	var other := b if a.size() >= b.size() else a
	for i in other.size():
		out[i] += other[i]
	return out


func _concat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out.append_array(p)
	return out


func _build_sounds() -> void:
	sounds["swing"] = _wav(_tone(0.09, 9000, 1500, "noise", 0.22, 1.5))
	sounds["hit_l"] = _wav(_mix(_tone(0.08, 12000, 3000, "noise", 0.6), _tone(0.08, 260, 80, "sq", 0.35)))
	sounds["hit_h"] = _wav(_mix(_tone(0.2, 6000, 600, "noise", 0.75, 1.6), _tone(0.18, 170, 40, "sq", 0.45, 1.5)))
	sounds["block"] = _wav(_mix(_tone(0.07, 1400, 1000, "sq", 0.25, 2.0, 0.25), _tone(0.04, 15000, 8000, "noise", 0.25)))
	sounds["just"] = _wav(_mix(_tone(0.22, 1760, 2640, "sq", 0.2, 1.8, 0.25), _tone(0.05, 15000, 9000, "noise", 0.3)))
	sounds["subrev"] = _wav(_mix(_tone(0.32, 140, 900, "sq", 0.25, 0.9, 0.25, 0.03), _tone(0.3, 9000, 1500, "noise", 0.2, 1.2)))
	# RESET STRIKE slow-in: a tape-stop style drop in pitch with a soft wind
	sounds["slowin"] = _wav(_mix(_tone(0.5, 620, 55, "sq", 0.2, 0.7, 0.5, 0.015), _tone(0.5, 2600, 250, "noise", 0.1, 0.9)))
	sounds["qstep"] = _wav(_mix(_tone(0.2, 4000, 13000, "noise", 0.24, 1.6), _tone(0.18, 700, 2100, "sine", 0.12, 1.3)))
	sounds["risewind"] = _wav(_gale(0.62, 0.75))   # REN 623P: wind whirling up around him
	sounds["ballwind"] = _wav(_gale(0.42, 1.5, 150.0, 330.0, 0.0))   # REN 236P: one low gust as the ball leaves the hand
	# TIME STOP: a deep bell with a glassy shimmer; release: a quick rising sweep
	sounds["tstop"] = _wav(_mix(_mix(_tone(1.1, 220, 200, "sine", 0.3, 1.4), _tone(1.1, 660, 600, "sine", 0.14, 2.0)), _tone(0.5, 6000, 2000, "noise", 0.08, 1.5)))
	sounds["tresume"] = _wav(_mix(_tone(0.3, 300, 1400, "sq", 0.14, 1.2, 0.5, 0.02), _tone(0.25, 2000, 8000, "noise", 0.1, 1.3)))
	sounds["special"] = _wav(_tone(0.2, 300, 700, "sq", 0.22, 1.2, 0.25, 0.04))
	sounds["fireball"] = _wav(_mix(_tone(0.35, 180, 520, "sq", 0.22, 1.0, 0.125, 0.06), _tone(0.35, 4000, 800, "noise", 0.18, 1.0)))
	sounds["super"] = _wav(_mix(_tone(0.7, 120, 1100, "sq", 0.28, 0.8, 0.5, 0.05), _tone(0.7, 2000, 9000, "noise", 0.15, 0.8)))
	sounds["ko"] = _wav(_mix(_tone(1.0, 520, 50, "sq", 0.32, 1.0, 0.5, 0.08), _tone(0.6, 5000, 300, "noise", 0.4, 1.5)))
	sounds["jump"] = _wav(_tone(0.08, 220, 440, "sq", 0.12, 1.0, 0.25))
	sounds["land"] = _wav(_tone(0.06, 3000, 500, "noise", 0.22))
	sounds["knock"] = _wav(_mix(_tone(0.25, 110, 35, "sine", 0.7, 1.5), _tone(0.2, 2500, 300, "noise", 0.4)))
	sounds["select"] = _wav(_tone(0.05, 880, 880, "sq", 0.18, 1.0, 0.25))
	sounds["confirm"] = _wav(_concat([_tone(0.06, 660, 660, "sq", 0.22, 0.5, 0.25), _tone(0.14, 1320, 1320, "sq", 0.22, 1.0, 0.25)]))
	sounds["round"] = _wav(_concat([_tone(0.1, 523, 523, "sq", 0.22, 0.5), _tone(0.1, 659, 659, "sq", 0.22, 0.5), _tone(0.3, 784, 784, "sq", 0.22, 1.0)]))
	var chord := _mix(_mix(_tone(0.6, 523, 523, "sq", 0.15, 1.0, 0.25), _tone(0.6, 659, 659, "sq", 0.15, 1.0, 0.25)), _tone(0.6, 784, 784, "sq", 0.15, 1.0, 0.25))
	sounds["fight"] = _wav(_mix(chord, _tone(0.25, 8000, 2000, "noise", 0.3)))


# ------------------------------------------------------------------ music

func _mtof(m: int) -> float:
	return 440.0 * pow(2.0, (m - 69) / 12.0)


func _note(buf: PackedFloat32Array, start: int, length: int, freq: float, wave: String, vol: float, duty: float = 0.5) -> void:
	var ph := 0.0
	var n := mini(length, buf.size() - start)
	for i in n:
		var t := float(i) / float(length)
		ph += freq / RATE
		var p := ph - floorf(ph)
		var s: float
		if wave == "tri":
			s = 4.0 * absf(p - 0.5) - 1.0
		else:
			s = 1.0 if p < duty else -1.0
		var env := 1.0 - t * 0.6
		var edge := minf(1.0, minf(float(i), float(n - i)) / 120.0)
		buf[start + i] += s * vol * env * edge


func _add(buf: PackedFloat32Array, start: int, src: PackedFloat32Array) -> void:
	var n := mini(src.size(), buf.size() - start)
	for i in n:
		buf[start + i] += src[i]


func _build_bgm() -> AudioStreamWAV:
	var ss := int(60.0 / 150.0 / 4.0 * RATE)   # samples per 16th note at 150 BPM
	var buf := PackedFloat32Array()
	buf.resize(ss * 128)
	var roots := [45, 45, 41, 43, 45, 45, 41, 40]   # Am Am F G Am Am F E
	var bass_pat := [0, 0, 12, 0, 7, 0, 12, 7]
	# 8 bars of 8th notes. 0 = rest, -1 = hold previous note
	var lead := [
		76, -1, 74, 72, 74, -1, 69, -1,
		72, -1, 74, -1, 76, 79, 76, 74,
		72, -1, 69, -1, 65, -1, 69, 72,
		74, -1, 71, -1, 67, 71, 74, 79,
		81, -1, 79, 76, 79, -1, 76, -1,
		74, 76, 72, -1, 69, -1, 72, 74,
		77, -1, 76, -1, 72, -1, 69, 72,
		71, -1, 68, -1, 64, -1, 0, 0,
	]
	for bar in 8:
		for e in 8:
			var m: int = int(roots[bar]) + int(bass_pat[e])
			_note(buf, (bar * 16 + e * 2) * ss, ss * 2, _mtof(m), "tri", 0.30)
	for i in 64:
		var m: int = lead[i]
		if m <= 0:
			continue
		var length := 1
		while i + length < 64 and int(lead[i + length]) == -1:
			length += 1
		_note(buf, i * 2 * ss, length * 2 * ss, _mtof(m), "sq", 0.11, 0.25)
		_note(buf, i * 2 * ss, length * 2 * ss, _mtof(m) * 1.004, "sq", 0.04, 0.5)
	var kick := _tone(0.12, 150, 40, "sine", 0.55, 2.0)
	var snare := _mix(_tone(0.12, 9000, 3000, "noise", 0.28, 2.0), _tone(0.08, 220, 160, "tri", 0.2))
	var hat := _tone(0.03, 16000, 16000, "noise", 0.10, 3.0)
	for s in 128:
		var beat := s % 16
		if beat == 0 or beat == 8 or beat == 10:
			_add(buf, s * ss, kick)
		if beat == 4 or beat == 12:
			_add(buf, s * ss, snare)
		if s % 2 == 1:
			_add(buf, s * ss, hat)
	return _wav(buf, true)
