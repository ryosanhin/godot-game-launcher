class_name GameLauncher
extends Node
## 子プロセス1件の起動と終了監視を担当する。

signal game_finished

var _process_id := -1

@onready var _timer: Timer = $Timer


## 非実行中は停止したTimerで、終了を監視する。
func _ready() -> void:
	_timer.timeout.connect(_on_timeout)


## ゲームを起動する。成功時だけ監視を開始する。[br]
## [param game]: 起動対象。既に実行中の場合はERR_BUSYを返す。
func launch(game: GameEntry) -> Error:
	if is_running():
		return ERR_BUSY
	if game == null or not FileAccess.file_exists(game.get_executable_path()):
		return ERR_FILE_NOT_FOUND
	var process_id := OS.create_process(game.get_executable_path(), PackedStringArray())
	if process_id <= 0:
		return ERR_CANT_FORK
	_process_id = process_id
	_timer.start()
	return OK


## 監視対象のゲームを実行中か返す。
func is_running() -> bool:
	return _process_id > 0


## 終了時は状態を解除してから一度だけ通知する。
func _on_timeout() -> void:
	if not is_running() or OS.is_process_running(_process_id):
		return
	_timer.stop()
	_process_id = -1
	game_finished.emit()
