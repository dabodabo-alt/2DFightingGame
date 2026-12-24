extends SceneTree
## BGM：追加2曲の合成時間、長さ、ループの継ぎ目、ステージに合わせた切り替え（フェード・ランダム・M キー・音量0）
## `-- --wav` を付けると3曲を tests/shots/tune_<番号>.wav に保存する（聴いて確かめる用）
const Music = preload("res://scripts/music.gd")
var main
var n := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _wait(f: int) -> void:
	for i in f: main.sfx.want_tune(main._stage_tune())
func _process(_d: float) -> bool:
	n += 1
	if n < 5: return false
	main.set_physics_process(false)
	var sfx = main.sfx
	var t0 := Time.get_ticks_msec()
	sfx.play_music()
	if sfx.music_thread != null: sfx._take_tunes()
	print("MUSIC waited %d ms for the thread" % (Time.get_ticks_msec() - t0))
	for i in 3:
		var w: AudioStreamWAV = sfx.tunes[i]
		var d := w.data
		var c := d.size() / 2
		var sum := 0.0
		var peak := 0
		var jump := 0
		for k in c:
			var v := d.decode_s16(k * 2)
			sum += float(v) * v
			peak = maxi(peak, absi(v))
			if k > 0: jump = maxi(jump, absi(v - d.decode_s16(k * 2 - 2)))
		print("MUSIC tune %d: %.1f s, rms %.3f, peak %.2f, seam jump %d (largest inside %d), loops to %d = %s" % [i, c / 22050.0,
			sqrt(sum / c) / 32768.0, peak / 32768.0, absi(d.decode_s16(0) - d.decode_s16(c * 2 - 2)), jump, w.loop_end, w.loop_end == c])
		if "--wav" in OS.get_cmdline_user_args():
			w.save_to_wav(ProjectSettings.globalize_path("res://") + "tests/shots/tune_%d.wav" % i)
	main.set_stage(1); main.mode = "fight"
	_wait(5)
	print("SWITCH after 5 f: tune ", sfx.tune, " fading ", sfx.fade < 1.0)
	_wait(20)
	print("SWITCH after 25 f: tune ", sfx.tune, " playing ", sfx.bgm.playing, " right stream ", sfx.bgm.stream == sfx.tunes[1], " volume back ", sfx.fade == 1.0)
	main.mode = "stage"; main.stage_cur = 3; main.set_stage(2)
	_wait(40)
	print("SWITCH on RANDOM keeps tune ", sfx.tune)
	sfx.stop_music(); main.mode = "fight"
	_wait(3)
	print("SWITCH while off: tune ", sfx.tune, " silent ", not sfx.bgm.playing)
	sfx.play_music()
	print("SWITCH on again: right stream ", sfx.bgm.stream == sfx.tunes[2], " ", sfx.bgm.playing)
	sfx.set_volumes(0, 5)
	main.set_stage(0)
	_wait(10)
	print("SWITCH volume 0 stays silent: ", sfx.bgm.volume_db <= -80.0)
	return true
