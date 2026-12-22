class_name GamePreview
extends VBoxContainer
## 選択されたゲームの詳細だけを表示する。

var _displayed_game: GameEntry

@onready var _image: TextureRect = $AspectRatioContainer/PreviewImage
@onready var _placeholder: Label = $AspectRatioContainer/PreviewImage/Placeholder
@onready var _title: Label = $HBoxContainer/Title
@onready var _version: Label = $HBoxContainer/Version
@onready var _description: Label = $DescriptionScroll/Description


## 同一ゲームの再読み込みを避けて詳細を切り替える。[br]
## [param game]: 表示対象。
func display(game: GameEntry) -> void:
	if _displayed_game == game:
		return
	clear()
	_displayed_game = game
	_title.text = game.get_title()
	_version.text = game.get_version()
	_description.text = game.get_description()
	if not game.get_preview_path().is_empty():
		var image := Image.new()
		if image.load(game.get_preview_path()) == OK:
			_image.texture = ImageTexture.create_from_image(image)
	_placeholder.visible = _image.texture == null
	_placeholder.text = "プレビュー画像なし"


## 以前の画像と文章を消去し、空の一覧の案内を表示する。
func clear() -> void:
	_displayed_game = null
	_image.texture = null
	_placeholder.visible = true
	_placeholder.text = "ゲームが見つかりません"
	_title.text = "ゲームを配置してください"
	_version.text = ""
	_description.text = "games/ の各ゲームディレクトリに config.cfg と実行ファイルを配置してください。"
	$DescriptionScroll.scroll_vertical = 0
