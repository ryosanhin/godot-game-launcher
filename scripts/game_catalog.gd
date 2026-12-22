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
	var path := relative.replace("\\", "/")
	var normalized := _normalize_relative_path(path)
	if normalized.is_empty():
		return ""
	if _contains_link(directory, path):
		return ""
	return directory.path_join(normalized).simplify_path()


## 相対パスを検証し、階層を正規化する。不正な場合は空文字列を返す。[br]
## [param path]: 区切り文字を/に統一した相対パス。
func _normalize_relative_path(path: String) -> String:
	# Windowsのドライブ相対パス、代替データストリーム、UNCも拒否する。
	if path.is_absolute_path() or ":" in path or path.begins_with("/"):
		return ""
	var parts: Array[String] = []
	for part in path.split("/", false):
		if part == ".":
			continue
		if part == "..":
			if parts.is_empty():
				return ""
			parts.pop_back()
		else:
			if not _is_valid_path_component(part):
				return ""
			parts.append(part)
	return "/".join(parts)


## Windowsのファイル名・ディレクトリ名として許可する構成要素かを返す。[br]
## [param component]: 階層の区切りや.と..を含まない構成要素。
func _is_valid_path_component(component: String) -> bool:
	# Windowsで別名として解釈される末尾の空白・ピリオドを避ける。
	if component.ends_with(" ") or component.ends_with("."):
		return false
	for index in component.length():
		if component.unicode_at(index) < 32 or component[index] in '<>"|?*':
			return false
	return true


## 正規化で消える階層も含めて、経路上にリンクがあるかを返す。[br]
## [param directory]: 基準となるゲームディレクトリ。[br]
## [param path]: 検証済みで区切り文字のみ統一した、階層正規化前の相対パス。
func _contains_link(directory: String, path: String) -> bool:
	var resolved := directory.simplify_path()
	for part in path.split("/", false):
		if part == ".":
			continue
		var parent := DirAccess.open(resolved)
		if parent != null and parent.is_link(part):
			return true
		resolved = resolved.path_join(part).simplify_path()
	return false


## 除外理由を設定の所在とともに記録する。[br]
## [param directory]: 設定ディレクトリ。[br]
## [param reason]: 除外理由。
func _reject(directory: String, reason: String) -> void:
	push_warning("ゲームを除外: %s: %s" % [directory, reason])

