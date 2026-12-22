extends Control
## 検出、一覧、詳細、プロセス監視とウィンドウ制御を結び付ける。

const GAMES_DIRECTORY := "games"

var _previous_window_mode: Window.Mode = Window.MODE_WINDOWED

@onready var _game_list: GameList = $MarginContainer/HBoxContainer/GameList
@onready var _preview: GamePreview = $MarginContainer/HBoxContainer/GamePreview
@onready var _launcher: GameLauncher = $GameLauncher
@onready var _error_dialog: AcceptDialog = $ErrorDialog


## Signalを接続してから一覧を生成し、先頭ゲームを表示する。
func _ready() -> void:
	_game_list.game_selected.connect(_preview.display)
	_game_list.launch_requested.connect(_launch_game)
	_launcher.game_finished.connect(_on_game_finished)
	_preview.clear()
	var catalog := GameCatalog.new()
	_game_list.setup(catalog.load_games(_get_games_directory()))


## 開発時はプロジェクト直下、配布時はランチャーと同階層を返す。
func _get_games_directory() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join(GAMES_DIRECTORY)
	return OS.get_executable_path().get_base_dir().path_join(GAMES_DIRECTORY)


## 起動成功時のみ最小化する。[br]
## [param game]: クリックされた項目のゲーム。
func _launch_game(game: GameEntry) -> void:
	var error := _launcher.launch(game)
	if error == ERR_BUSY:
		return
	if error != OK:
		_error_dialog.dialog_text = "%s を起動できませんでした。\n%s" % [
			game.get_title(), error_string(error),
		]
		_error_dialog.popup_centered()
		return
	_previous_window_mode = get_window().mode
	get_window().mode = Window.MODE_MINIMIZED


## 終了・異常終了のどちらでも以前のウィンドウモードを復元する。
func _on_game_finished() -> void:
	get_window().mode = _previous_window_mode
	get_window().grab_focus()
