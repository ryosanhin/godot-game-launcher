extends SceneTree
## 一時ディレクトリ内のダミーexeだけで設定解析を検証する。

const TestHelper := preload("res://utils/test_helper/test_helper.gd")

var _test_helper := TestHelper.new(false)
var _root: String
var _files: Array[String] = []
var _directories: Array[String] = []


## 専用の一時領域を用意し、全検証後に生成物だけを片付ける。
func _initialize() -> void:
	if _setup():
		_test_valid_games()
		_test_invalid_games()
		_test_paths()
		_test_empty()
	_cleanup()
	await _test_helper.finish(self, "GameCatalog")


## 一意な一時領域を作成し、利用可能かを返す。
func _setup() -> bool:
	_test_helper.change_test_name("一時領域の初期化")
	var temporary := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	_test_helper.assert_true(temporary.is_absolute_path(), "一時領域の基準が絶対パス")
	if not temporary.is_absolute_path():
		return false
	_root = temporary.path_join("godot-launcher-test-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	return _mkdir(_root)


## 生成に成功して記録したファイルとディレクトリだけを削除する。
func _cleanup() -> void:
	_test_helper.change_test_name("一時領域の後処理")
	for path in _files:
		_test_helper.assert_equal(DirAccess.remove_absolute(path), OK, "生成ファイルの削除: " + path)
	_directories.reverse()
	for path in _directories:
		_test_helper.assert_equal(DirAccess.remove_absolute(path), OK, "生成ディレクトリの削除: " + path)


## 正常系、任意項目、省略、順序、直下のみの走査を確認する。
func _test_valid_games() -> void:
	_test_helper.change_test_name("正常設定と表示順序")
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
	_test_helper.assert_equal(games.size(), 2, "直下の2ゲームだけ検出")
	if games.size() != 2:
		return
	_test_helper.assert_equal(games[0].get_executable_path(), directory.path_join("a_game/game.exe"), "ディレクトリ名順と絶対パス")
	_test_helper.assert_equal(games[0].get_description(), "", "説明の省略")
	_test_helper.assert_equal(games[0].get_version(), "", "版数の省略")
	_test_helper.assert_equal(games[0].get_icon_path(), "", "アイコンの省略")
	_test_helper.assert_equal(games[0].get_preview_path(), "", "プレビューの省略")
	_test_helper.assert_equal(games[1].get_title(), "テストゲーム", "日本語タイトル")
	_test_helper.assert_equal(games[1].get_description(), "説明文\n2行目", "説明文")
	_test_helper.assert_equal(games[1].get_version(), "0.1", "版数")
	_test_helper.assert_equal(games[1].get_icon_path(), directory.path_join("b_game/missing.png"), "存在しない画像でも有効")
	_test_helper.assert_equal(games[1].get_preview_path(), directory.path_join("b_game/missing-preview.png"), "プレビュー絶対パス")


## 必須・任意の型、欠落、空白、解析失敗が正常ゲームに影響しないことを確認する。
func _test_invalid_games() -> void:
	_test_helper.change_test_name("不正設定の分離")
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
	_test_helper.assert_equal(GameCatalog.new().load_games(directory).size(), 1, "すべての不正設定を除外し正常ゲームを保持")


## Windows表記を含むパスと、正規化後の境界を検証する。
func _test_paths() -> void:
	_test_helper.change_test_name("パスの検証と正規化")
	var paths: Array[String] = [
		"/outside.exe", "C:/outside.exe", "C:outside.exe", "\\\\server\\share\\game.exe",
		"../sibling/game.exe", "..\\sibling\\game.exe", "sub/../../escape.exe",
		"../game-extra/game.exe", "res://game.exe", "user://game.exe",
		"sub/.. /game.exe", "game.exe:stream", "sub./game.exe",
		"sub /game.exe", "sub/<bad/game.exe", "sub/>bad/game.exe",
		"sub/\"bad/game.exe", "sub/|bad/game.exe", "sub/?bad/game.exe",
		"sub/*bad/game.exe", "sub/\u001f/game.exe", ".", "sub/..",
	]
	for key in ["executable_path", "icon_path", "preview_path"]:
		for index in paths.size():
			var directory := _root.path_join("path_%s_%d" % [key, index])
			_mkdir(directory)
			var config := _base_config()
			config.set_value("game", key, paths[index])
			_fixture(directory, "game", config)
			_test_helper.assert_true(GameCatalog.new().load_games(directory).is_empty(), "%sの外部パス拒否: %s" % [key, paths[index]])
	var directory := _root.path_join("normalized")
	_mkdir(directory)
	var config := _base_config()
	config.set_value("game", "executable_path", "sub\\..\\.\\uppercase.EXE")
	_fixture(directory, "game", config)
	_mkdir(directory.path_join("game/sub"))
	_write(directory.path_join("game/uppercase.EXE"), "dummy")
	var games := GameCatalog.new().load_games(directory)
	_test_helper.assert_equal(games.size(), 1, "ゲーム内の正規化と大文字拡張子を許可")
	if games.size() == 1:
		_test_helper.assert_equal(games[0].get_executable_path(), directory.path_join("game/uppercase.EXE"), "Windows区切り文字の正規化")


## 空の一覧と存在しないgamesを確認する。
func _test_empty() -> void:
	_test_helper.change_test_name("空の一覧")
	var directory := _root.path_join("empty")
	_mkdir(directory)
	_test_helper.assert_true(GameCatalog.new().load_games(directory).is_empty(), "空のgames")
	_test_helper.assert_true(GameCatalog.new().load_games(_root.path_join("missing")).is_empty(), "gamesなし")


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
	if not _mkdir(game_directory):
		return
	var path := game_directory.path_join("config.cfg")
	var error := config.save(path)
	_test_helper.assert_equal(error, OK, "設定の生成: " + path)
	if error == OK:
		_files.append(path)
	_write(game_directory.path_join("game.exe"), "dummy; never execute")


## 新規の一時ディレクトリを作成・記録し、成功したかを返す。[br]
## [param path]: 作成済みの一時領域直下、または一時領域自身のパス。
func _mkdir(path: String) -> bool:
	var owned_parent := path == _root or path.get_base_dir() in _directories
	var exists := FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)
	_test_helper.assert_true(owned_parent and not exists, "新規の一時ディレクトリ: " + path)
	if not owned_parent or exists:
		return false
	var error := DirAccess.make_dir_absolute(path)
	_test_helper.assert_equal(error, OK, "一時ディレクトリの作成: " + path)
	if error != OK:
		return false
	_directories.append(path)
	return true


## 所有するディレクトリ内で新規ファイルを作成し、成功時だけ記録する。[br]
## [param path]: 新規ファイルのパス。[br]
## [param content]: 書き込む内容。
func _write(path: String, content: String) -> void:
	var owned_parent := path.get_base_dir() in _directories
	var exists := FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)
	_test_helper.assert_true(owned_parent and not exists, "新規のテストファイル: " + path)
	if not owned_parent or exists:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	_test_helper.assert_not_equal(file, null, "テストファイルの作成: " + path)
	if file == null:
		return
	file.store_string(content)
	var error := file.get_error()
	file.close()
	_test_helper.assert_equal(error, OK, "テストファイルの書き込み: " + path)
	if error == OK:
		_files.append(path)
