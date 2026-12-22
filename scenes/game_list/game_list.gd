class_name GameList
extends ScrollContainer
## 一覧項目の生成と、選択中項目1件を管理する。

signal game_selected(game: GameEntry)
signal launch_requested(game: GameEntry)

const ITEM_SCENE: PackedScene = preload("res://scenes/game_list/game_list_item.tscn")

var _selected_item: GameListItem

@onready var _items: VBoxContainer = $VBoxContainer


## 一覧の生成とSignal接続を完了してから、先頭のフォーカスで選択する。[br]
## [param games]: 表示順に並んだゲーム一覧。
func setup(games: Array[GameEntry]) -> void:
	_selected_item = null
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	for game in games:
		var item := ITEM_SCENE.instantiate() as GameListItem
		_items.add_child(item)
		item.setup(game)
		item.selection_requested.connect(_select_item)
		item.launch_requested.connect(_on_launch_requested)
	if _items.get_child_count() > 0:
		(_items.get_child(0) as GameListItem).grab_focus()


## 以前の強調を解除して選択変更を通知する。[br]
## [param item]: 選択対象の一覧項目。
func _select_item(item: GameListItem) -> void:
	if item == _selected_item:
		return
	if _selected_item != null:
		_selected_item.set_selected(false)
	_selected_item = item
	item.set_selected(true)
	game_selected.emit(item.get_game())


## 項目から渡された起動対象をそのまま通知する。[br]
## [param game]: クリックされた項目のゲーム。
func _on_launch_requested(game: GameEntry) -> void:
	launch_requested.emit(game)

