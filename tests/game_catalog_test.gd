extends SceneTree
## 一時ディレクトリ内のダミーexeだけで設定解析を検証する。

var _root: String
var _failures := 0
var _checks := 0
var _files: Array[String] = []
var _directories: Array[String] = []


## 専用の一時領域を用意し、全検証後に生成物だけを片付ける。
func _initialize() -> void:
	var temporary := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	_root = temporary.path_join("godot-launcher-test-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.dir_exists_absolute(_root):
		push_error("一時ディレクトリが既に存在する")
		quit(1)
		return
	_mkdir(_root)
	_test_valid_games()
	_test_invalid_games()
	_test_paths()
	_test_empty()
	for path in _files:
		_check(DirAccess.remove_absolute(path) == OK, "生成ファイルの削除: " + path)
	_directories.reverse()
	for path in _directories:
		_check(DirAccess.remove_absolute(path) == OK, "生成ディレクトリの削除: " + path)
	print("GameCatalog: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


## 正常系、任意項目、省略、順序、直下のみの走査を確認する。
func _test_valid_games() -> void:
	var directory := _root.path_join("valid")
	_mkdir(directory)
	var config := _base_config()
	config.set_value("game", "description", "説明文\n2行目")
	config.set_value("game", "version", "0.1")
	config.set_value("game", "icon_path", "missing.png")
	config.set_value("game", "preview_path", "missing-preview.png")
	_fixture(directory, "b_game", config)
	_fixture(directory, "a_game", _base_config())
	var nested := directory.path_join("a_game/nested")
	_mkdir(nested)
	_fixture(nested, "hidden", _base_config())
	var games := GameCatalog.new().load_games(directory)
	_check(games.size() == 2, "直下の2ゲームだけ検出")
	if games.size() != 2:
		return
	_check(games[0].get_executable_path() == directory.path_join("a_game/game.exe"), "ディレクトリ名順と絶対パス")
	_check(games[0].get_description().is_empty() and games[0].get_version().is_empty(), "任意文字列の省略")
	_check(games[0].get_icon_path().is_empty() and games[0].get_preview_path().is_empty(), "任意パスの省略")
	_check(games[1].get_title() == "テストゲーム", "日本語タイトル")
	_check(games[1].get_description() == "説明文\n2行目" and games[1].get_version() == "0.1", "説明と版数")
	_check(games[1].get_icon_path() == directory.path_join("b_game/missing.png"), "存在しない画像でも有効")
	_check(games[1].get_preview_path() == directory.path_join("b_game/missing-preview.png"), "プレビュー絶対パス")


## 必須・任意の型、欠落、空白、解析失敗が正常ゲームに影響しないことを確認する。
func _test_invalid_games() -> void:
	var directory := _root.path_join("invalid")
	_mkdir(directory)
	_fixture(directory, "valid", _base_config())
	for key in ["title", "executable_path"]:
		var config := _base_config()
		config.erase_section_key("game", key)
		_fixture(directory, "missing_" + key, config)
		for value in ["", " \t "]:
			config = _base_config()
			config.set_value("game", key, value)
			_fixture(directory, "%s_empty_%d" % [key, value.length()], config)
	for key in ["title", "executable_path", "description", "version", "icon_path", "preview_path"]:
		var config := _base_config()
		config.set_value("game", key, 123)
		_fixture(directory, "type_" + key, config)
	var missing := _base_config()
	missing.set_value("game", "executable_path", "absent.exe")
	_fixture(directory, "absent_exe", missing)
	var extension := _base_config()
	extension.set_value("game", "executable_path", "game.txt")
	_fixture(directory, "extension", extension)
	_write(directory.path_join("extension/game.txt"), "dummy")
	_mkdir(directory.path_join("no_config"))
	_mkdir(directory.path_join("broken"))
	_write(directory.path_join("broken/config.cfg"), "[game\ntitle=\"")
	_check(GameCatalog.new().load_games(directory).size() == 1, "すべての不正設定を除外し正常ゲームを保持")


## Windows表記を含むパスと、正規化後の境界を検証する。
func _test_paths() -> void:
	var paths: Array[String] = [
		"/outside.exe", "C:/outside.exe", "C:outside.exe", "\\\\server\\share\\game.exe",
		"../sibling/game.exe", "..\\sibling\\game.exe", "sub/../../escape.exe",
		"../game-extra/game.exe", "res://game.exe", "user://game.exe",
		"sub/.. /game.exe", "game.exe:stream", "sub./game.exe",
	]
	for key in ["executable_path", "icon_path", "preview_path"]:
		for index in paths.size():
			var directory := _root.path_join("path_%s_%d" % [key, index])
			_mkdir(directory)
			var config := _base_config()
			config.set_value("game", key, paths[index])
			_fixture(directory, "game", config)
			_check(GameCatalog.new().load_games(directory).is_empty(), "%sの外部パス拒否: %s" % [key, paths[index]])
	var directory := _root.path_join("normalized")
	_mkdir(directory)
	var config := _base_config()
	config.set_value("game", "executable_path", "sub\\..\\.\\game.EXE")
	_fixture(directory, "game", config)
	_mkdir(directory.path_join("game/sub"))
	_write(directory.path_join("game/game.EXE"), "dummy")
	var games := GameCatalog.new().load_games(directory)
	_check(games.size() == 1, "ゲーム内の正規化と大文字拡張子を許可")
	if games.size() == 1:
		_check(games[0].get_executable_path() == directory.path_join("game/game.EXE"), "Windows区切り文字の正規化")


## 空の一覧と存在しないgamesを確認する。
func _test_empty() -> void:
	var directory := _root.path_join("empty")
	_mkdir(directory)
	_check(GameCatalog.new().load_games(directory).is_empty(), "空のgames")
	_check(GameCatalog.new().load_games(_root.path_join("missing")).is_empty(), "gamesなし")


## 最小限の正常設定を返す。
func _base_config() -> ConfigFile:
	var config := ConfigFile.new()
	config.set_value("game", "title", "テストゲーム")
	config.set_value("game", "executable_path", "game.exe")
	return config


## ゲームの設定と実行しないダミーexeを生成する。[br]
## [param directory]: 親ディレクトリ。[br]
## [param name]: ゲームディレクトリ名。[br]
## [param config]: 保存する設定。
func _fixture(directory: String, name: String, config: ConfigFile) -> void:
	var game_directory := directory.path_join(name)
	_mkdir(game_directory)
	var path := game_directory.path_join("config.cfg")
	_check(config.save(path) == OK, "設定の生成")
	_files.append(path)
	_write(game_directory.path_join("game.exe"), "dummy; never execute")


## 所有する一時ディレクトリだけを作成・記録する。[br]
## [param path]: 新規ディレクトリのパス。
func _mkdir(path: String) -> void:
	_check(DirAccess.make_dir_absolute(path) == OK, "一時ディレクトリの作成")
	_directories.append(path)


## 所有するテストファイルだけを作成・記録する。[br]
## [param path]: 新規ファイルのパス。[br]
## [param content]: 書き込む内容。
func _write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_check(file != null, "テストファイルの作成")
	if file != null:
		file.store_string(content)
		file.close()
		_files.append(path)


## 検証結果を集計する。[br]
## [param condition]: 満たすべき条件。[br]
## [param message]: 失敗時に示す検証内容。
func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
