class_name GameListItem
extends Button
## 一覧の1項目。起動対象は常に自身が保持するゲームとする。

signal selection_requested(item: GameListItem)
signal launch_requested(game_entry: GameEntry)

const PLAY_ICON_PATH := "res://third_party/freegameui.net/ic_media_play-in-ring_01.svg"

var _game_entry: GameEntry

@onready var _icon: TextureRect = $MarginContainer/HBoxContainer/GameIcon
@onready var _title: Label = $MarginContainer/HBoxContainer/Title
@onready var _play_icon: TextureRect = $MarginContainer/HBoxContainer/PlayIcon
@onready var _icon_placeholder: Label = $MarginContainer/HBoxContainer/GameIcon/Placeholder


## ボタンの標準入力を自身のSignalへ接続する。
func _ready() -> void:
	mouse_entered.connect(_request_selection)
	focus_entered.connect(_request_selection)
	pressed.connect(_request_launch)
	if (ResourceLoader.exists(PLAY_ICON_PATH)
			and (not OS.has_feature("editor") or FileAccess.file_exists(PLAY_ICON_PATH))):
		_play_icon.texture = load(PLAY_ICON_PATH) as Texture2D
	_play_icon.get_node("Placeholder").visible = _play_icon.texture == null


## ゲーム情報と外部アイコンを設定する。[br]
## [param game]: この項目が表示・起動するゲーム。
func setup(game: GameEntry) -> void:
	_game_entry = game
	_title.text = game.get_title()
	tooltip_text = game.get_title()
	_icon.texture = null
	if not game.get_icon_path().is_empty():
		var image := Image.new()
		if image.load(game.get_icon_path()) == OK:
			_icon.texture = ImageTexture.create_from_image(image)
	_icon_placeholder.visible = _icon.texture == null


## この項目のゲームを返す。
func get_game() -> GameEntry:
	return _game_entry


## 選択中の視覚状態を更新する。[br]
## [param selected]: 選択中かどうか。
func set_selected(selected: bool) -> void:
	set_pressed_no_signal(selected)


## ホバーまたはフォーカスで選択を要求する。
func _request_selection() -> void:
	selection_requested.emit(self)


## クリックまたは標準の決定操作で自身のゲームを起動要求する。
func _request_launch() -> void:
	selection_requested.emit(self)
	# toggle_modeによる解除を防ぎ、選択状態の表示を維持する。
	set_pressed_no_signal(true)
	launch_requested.emit(_game_entry)
