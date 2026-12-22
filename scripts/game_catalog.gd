class_name GameCatalog
extends RefCounted
## games/直下の設定を読み取り、有効なゲームだけを返す。

const CONFIG_NAME := "config.cfg"
const SECTION := "game"
const KEYS: Array[String] = [
	"title",
	"description",
	"version",
	"executable_path",
	"icon_path",
	"preview_path",
]


## ディレクトリ名順にゲームを読み込む。[br]
## [param games_directory]: 走査するgamesディレクトリの絶対パス。
func load_games(games_directory: String) -> Array[GameEntry]:
	var games: Array[GameEntry] = []
	var directory := DirAccess.open(games_directory)
	if directory == null:
		push_warning("ゲーム一覧: ディレクトリを開けない: %s" % games_directory)
		return games
	var names := directory.get_directories()
	names.sort()
	for name in names:
		var game_directory := games_directory.path_join(name)
		if directory.is_link(name):
			_reject(game_directory, "ゲームディレクトリのリンクは未対応")
			continue
		var game := _load_game(game_directory)
		if game != null:
			games.append(game)
	return games


## 1件の設定を検証してゲーム情報へ変換する。[br]
## [param directory]: ゲームディレクトリの絶対パス。
func _load_game(directory: String) -> GameEntry:
	var config := ConfigFile.new()
	var error := config.load(directory.path_join(CONFIG_NAME))
	if error != OK:
		_reject(directory, "config.cfgの読み込み失敗: %s" % error_string(error))
		return null
	var values: Dictionary[String, String] = {}
	for key in KEYS:
		var value: Variant = config.get_value(SECTION, key, "")
		if not value is String:
			_reject(directory, "%sはStringが必要" % key)
			return null
		values[key] = value
	for key in ["title", "executable_path"]:
		if values[key].strip_edges().is_empty():
			_reject(directory, "%sが未指定または空白のみ" % key)
			return null
	var paths: Dictionary[String, String] = {}
	for key in ["executable_path", "icon_path", "preview_path"]:
		var relative: String = values[key]
		if relative.is_empty() and key != "executable_path":
			paths[key] = ""
			continue
		var resolved := _resolve_path(directory, relative)
		if resolved.is_empty():
			_reject(directory, "%sが不正な相対パス: %s" % [key, relative])
			return null
		paths[key] = resolved
	var executable: String = paths["executable_path"]
	if executable.get_extension().to_lower() != "exe" or not FileAccess.file_exists(executable):
		_reject(directory, "実行ファイルが存在しない、または.exeではない: %s" % executable)
		return null
	return GameEntry.new(values["title"], values["description"], values["version"],
		executable, paths["icon_path"], paths["preview_path"])


## 相対パスを階層単位で検証し、ゲーム内の絶対パスへ解決する。[br]
## [param directory]: ゲームディレクトリ。[br]
## [param relative]: 設定内の相対パス。不正な場合は空文字列を返す。
func _resolve_path(directory: String, relative: String) -> String:
	var normalized := relative.replace("\\", "/")
	# Windowsのドライブ相対パス、代替データストリーム、UNCも拒否する。
	if normalized.is_absolute_path() or ":" in normalized or normalized.begins_with("/"):
		return ""
	var parts: Array[String] = []
	for part in normalized.split("/", false):
		if part == ".":
			continue
		if part == "..":
			if parts.is_empty():
				return ""
			parts.pop_back()
		else:
			# Windowsで別名として解釈される末尾の空白・ピリオドを避ける。
			if part.ends_with(" ") or part.ends_with("."):
				return ""
			for index in part.length():
				if part.unicode_at(index) < 32 or part[index] in '<>"|?*':
					return ""
			parts.append(part)
	if parts.is_empty():
		return ""
	var resolved := directory.simplify_path()
	# 正規化後だけでなく途中のリンク経由による外部参照も拒否する。
	for part in normalized.split("/", false):
		if part == ".":
			continue
		var parent := DirAccess.open(resolved)
		if parent != null and parent.is_link(part):
			return ""
		resolved = resolved.path_join(part).simplify_path()
	return directory.path_join("/".join(parts)).simplify_path()


## 除外理由を設定の所在とともに記録する。[br]
## [param directory]: 設定ディレクトリ。[br]
## [param reason]: 除外理由。
func _reject(directory: String, reason: String) -> void:
	push_warning("ゲームを除外: %s: %s" % [directory, reason])
