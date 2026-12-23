class_name GameEntry
extends RefCounted
## 検証済みのゲーム情報。生成後はgetterメソッドで参照する。

var _title: String
var _description: String
var _version: String
var _executable_path: String
var _icon_path: String
var _preview_path: String


## 解決済みの情報を保持する。[br]
## [param title]: タイトル。[br]
## [param description]: 説明文。[br]
## [param version]: バージョン。[br]
## [param executable_path]: 実行ファイルの絶対パス。[br]
## [param icon_path]: アイコンの絶対パス、または空文字列。[br]
## [param preview_path]: プレビューの絶対パス、または空文字列。
func _init(
		title: String,
		description: String,
		version: String,
		executable_path: String,
		icon_path: String,
		preview_path: String
) -> void:
	_title = title
	_description = description
	_version = version
	_executable_path = executable_path
	_icon_path = icon_path
	_preview_path = preview_path


## タイトルを返す。
func get_title() -> String:
	return _title


## 説明文を返す。
func get_description() -> String:
	return _description


## バージョンを返す。
func get_version() -> String:
	return _version


## 実行ファイルの絶対パスを返す。
func get_executable_path() -> String:
	return _executable_path


## アイコンの絶対パスを返す。未指定時は空文字列。
func get_icon_path() -> String:
	return _icon_path


## プレビューの絶対パスを返す。未指定時は空文字列。
func get_preview_path() -> String:
	return _preview_path
