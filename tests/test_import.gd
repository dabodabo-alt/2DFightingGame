extends SceneTree
# 旧名（SIGRUN BOUT、なければ DOT FIST）の設定・リプレイの引き継ぎ: 新しい保存先が空ならコピー、2回目以降は上書きしない、旧データがなくても平気
const Config = preload("res://scripts/config.gd")
func _w(p: String, t: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(t)
	f.close()
func _wipe(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_wipe(d.path_join(s))
	DirAccess.remove_absolute(d)
func _initialize() -> void:
	var base := OS.get_user_data_dir().path_join("test_import")
	if DirAccess.dir_exists_absolute(base):
		_wipe(base)
	var o := base.path_join("old")
	var n := base.path_join("new")
	DirAccess.make_dir_recursive_absolute(n)
	Config.import_old_data(o, n)
	print("IMPORT no old data: nothing copied %s" % DirAccess.get_files_at(n).is_empty())
	_w(o.path_join("settings.cfg"), "old")
	_w(o.path_join("replays/a.json"), "ra")
	_w(o.path_join("replays/b.json"), "rb")
	Config.import_old_data(o, n)
	print("IMPORT copied: settings %s, replays %d" % [FileAccess.get_file_as_string(n.path_join("settings.cfg")) == "old", DirAccess.get_files_at(n.path_join("replays")).size()])
	_w(n.path_join("settings.cfg"), "new")
	Config.import_old_data(o, n)
	print("IMPORT second launch keeps new settings %s" % (FileAccess.get_file_as_string(n.path_join("settings.cfg")) == "new"))
	print("IMPORT old data kept %s" % FileAccess.file_exists(o.path_join("replays/b.json")))
	# which old name is taken
	print("IMPORT no old name: \"%s\"" % Config._old_data_dir(base))
	_w(base.path_join("DOT FIST/settings.cfg"), "1")
	print("IMPORT only DOT FIST: %s" % Config._old_data_dir(base).get_file())
	_w(base.path_join("SIGRUN BOUT/settings.cfg"), "2")
	print("IMPORT both: %s" % Config._old_data_dir(base).get_file())
	_wipe(base)
	quit()
