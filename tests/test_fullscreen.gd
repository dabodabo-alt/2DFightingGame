extends SceneTree
## Full screen (Alt+Enter / F11 / OPTIONS) and its saving. Needs a window, which covers the screen for a moment.
## It writes settings, so run it with its own APPDATA folder (see tests/README.md); it stops without one.
const Config = preload("res://scripts/config.gd")
var main
var bad := 0


func _initialize() -> void:
	_go()


func _expect(what: String, ok: bool) -> void:
	bad += 0 if ok else 1
	print("%s %s" % ["ok  " if ok else "FAIL", what])


func _full() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


func _key(code: int, alt: bool) -> void:
	for down in [true, false]:
		if alt and down:
			_send(KEY_ALT, true, true)
		_send(code, down, alt)
		if alt and not down:
			_send(KEY_ALT, false, false)
		for i in 6:
			await physics_frame


func _send(code: int, down: bool, alt: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.alt_pressed = alt
	Input.parse_input_event(e)


func _go() -> void:
	if not "fstest" in OS.get_user_data_dir():
		print("FAIL not run: APPDATA must be a folder named fstest")
		quit(1)
		return
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await physics_frame
	_expect("a test launch stays in a window", not _full() and not main._player_launch())
	_expect("the default is full screen", Config.fullscreen)
	await _key(KEY_ENTER, true)
	_expect("Alt+Enter: full screen, size %s of %s" % [DisplayServer.window_get_size(), DisplayServer.screen_get_size()],
		_full() and DisplayServer.window_get_size() == DisplayServer.screen_get_size())
	_expect("Alt+Enter confirms nothing", main.mode == "title" and main.menu_page == "home")
	await _key(KEY_ENTER, true)
	_expect("Alt+Enter again: window %s" % DisplayServer.window_get_size(), not _full() and not Config.fullscreen)
	await _key(KEY_F11, false)
	_expect("F11: full screen", _full() and Config.fullscreen)
	main.open_key_config()
	await _key(KEY_ENTER, true)
	_expect("Alt+Enter in the key config", not _full() and main.kc.active)
	main.kc.active = false
	for i in 6:
		await physics_frame
	await _key(KEY_ENTER, false)
	_expect("Enter alone still confirms", main.menu_page == "battle")
	# saving: only this setting is written, the others stay as they are in the file
	Config.cpu_level = 5
	Config.save_all()
	Config.cpu_level = 1
	Config.fullscreen = false
	Config.save_fullscreen()
	Config.fullscreen = true
	Config.load_all()
	_expect("saved alone", not Config.fullscreen and Config.cpu_level == 5)
	print("RESULT %s" % ("all ok" if bad == 0 else "%d FAILED" % bad))
	quit()
