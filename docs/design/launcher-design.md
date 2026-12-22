# ランチャー設計

## 目的と範囲

展示などで複数のWindowsゲームを選択・起動する軽量なデスクトップアプリをGodot 4.7.x / GDScriptで作る。Compatibility、1280×720を基準とし、Containerによるサイズ変更対応を行う。外部依存、Autoload、登録用データベースは設けない。ゲームエンジンは判別しない。

ゲームの追加・削除・更新はファイル操作で完結させる。起動時に一度だけ検出し、ランチャー自身はゲームの設定・関連データを書き換えない。GUI管理、ダウンロード、常時監視、プレイ時間記録などは対象外とする。

## 配置と検出

配布時は`OS.get_executable_path().get_base_dir()`、エディターから実行するときは`ProjectSettings.globalize_path("res://")`を基準に、固定名`games/`を参照する。`OS.has_feature("editor")`で区別し、エクスポートしたデバッグビルドも実行ファイル側を参照する。

`games/`直下のディレクトリ名を昇順に並べ、1ディレクトリを1ゲームとして読み込む。再帰走査しない。開発用`games/.gdignore`と`.gitignore`でインポート・エクスポート・Git管理から実ゲームを除外する。

## 設定形式

各ディレクトリの`config.cfg`を`ConfigFile`で読み込む。

```ini
[game]
title="ミニゲーム"
description="ゲームの説明文"
executable_path="minigame.exe"
icon_path="icon.png"
preview_path="preview.png"
version="0.0.1"
```

| キー | 型 | 必須 | 内容 |
| --- | --- | --- | --- |
| title | String | 必須 | 空文字列・空白のみを拒否 |
| description | String | 任意 | 説明文 |
| executable_path | String | 必須 | 存在する.exeの相対パス |
| icon_path | String | 任意 | 一覧の画像の相対パス |
| preview_path | String | 任意 | 詳細の画像の相対パス |
| version | String | 任意 | 版数の文字列 |

任意項目の省略時は空文字列とする。指定済みの値は任意項目もString型でなければゲームを除外する。各パスの基準は`config.cfg`のあるディレクトリ。保存する情報は解決済みの絶対パスとする。

パスはWindowsの区切り文字を統一し、階層単位で`.`と`..`を処理する。親へ出る操作、絶対パス、ドライブ相対パス、UNC、リソースパス、代替データストリーム、不正なWindowsファイル名文字を拒否する。単純な前方一致による境界判定は行わない。途中で一度でも親へ出る表記は、後で戻る指定でも受け付けない。

リンク経由の外部参照を避けるため、Godotの`DirAccess.is_link()`で認識できるゲームディレクトリとパス途中のリンクを拒否する。通常のディレクトリへの配置を前提とし、ジャンクション等のWindows固有の挙動は実機確認対象とする。ファイル走査と起動の間に内容が変更される場合まで保護する仕組みではない。

実行ファイルの拡張子は大文字小文字を区別せず確認し、存在を検証する。画像の不在・読込失敗はゲームを無効にせず代替表示する。不正な画像パスの指定は設定不備として除外する。

## クラスと依存関係

| クラス | 継承 | 責務と参照先 |
| --- | --- | --- |
| Main | Control | 参照先決定、Catalog呼び出し、UI接続、起動要求、ウィンドウ制御、エラー表示 |
| GameCatalog | RefCounted | 走査・解析・検証を行い、GameEntryの配列を返す。一覧は保持しない |
| GameEntry | RefCounted | コンストラクタで初期化する情報。外部参照はgetterのみ |
| GameLauncher | Node | GameEntryから実行パスを受け取り、PIDとTimerを管理 |
| GameList | ScrollContainer | 項目を生成し、選択中のGameListItemを管理 |
| GameListItem | Button | 自身のGameEntry、一覧画像、ホバー・クリック入力 |
| GamePreview | VBoxContainer | 渡されたGameEntryの詳細表示と画像読み込み |

GameEntryはUI・ConfigFile・プロセスを参照しない。Mainは一覧の選択状態や実行状態を複製しない。GamePreviewの直前表示情報は画像再読み込み抑制だけに使い、選択の決定や起動には使用しない。

GameLauncherのTimerはMainシーン内で子ノードとして定義する。実行中状態は`is_running()`で問い合わせ、開始結果は`launch()`のErrorで同期的に取得する。`game_started` Signalは追加しない。

## 起動から表示まで

1. MainがGameListの`game_selected`をGamePreviewの`display()`へ接続する。
2. `launch_requested`をMainの起動処理へ、GameLauncherの`game_finished`を復元処理へ接続する。
3. 詳細表示を空の案内に初期化し、ゲームディレクトリを決める。
4. Catalogがディレクトリごとに検証し、正常なGameEntryだけを返す。
5. GameListが項目を生成し、先頭選択を通知する。空なら案内を維持する。

## 選択と起動

`mouse_entered`または標準キーボードフォーカスで項目が選択を要求する。GameListは以前の強調を解除し、新しい項目を強調して詳細を更新する。同一項目の再選択は通知しない。`mouse_exited`では解除しない。

クリックまたはButton標準の決定操作で、項目自身のGameEntryを`launch_requested`として通知する。現在のプレビューから起動対象を取り直さない。項目の子Controlは`MOUSE_FILTER_IGNORE`としてボタン全面で入力を受ける。選択中ボタンのクリック後も強調を維持する。

MainがGameLauncherへ渡し、起動成功時だけ元のWindowモードを保存して最小化する。実行中の要求は`ERR_BUSY`で拒否し、利用者向けエラーダイアログは出さない。それ以外の失敗はAcceptDialogで知らせ、操作可能な状態を維持する。

## プロセス監視と復元

`OS.create_process()`で1プロセスを直接起動し、成功したPIDだけを保持する。0.5秒間隔のTimerで`OS.is_process_running()`を確認する。終了時はTimer停止、PID解除、`game_finished`通知の順とし、一度だけ通知する。Mainが保存していたウィンドウモードへ復元してフォーカスを要求する。選択状態はそのまま残る。

終了コードは区別せず、異常終了でも復元する。非実行中にTimerは動かさない。ランチャー終了時にゲームを強制終了しない。毎フレームの処理・ブロッキング待機・シェル経由の起動は行わない。

標準APIの`OS.create_process()`に作業ディレクトリ指定引数はない。本実装は作業ディレクトリを変更せず、ゲーム自身が実行ファイルの位置を基準に関連データを探す構成を前提とする。Windowsで実際の配布ゲームを確認する。子プロセスへ引き継いで自ら終了するブートストラップ型exeは、元PIDの終了時点でランチャーへ戻る。プロセスツリーの追跡や終了コード取得は初期実装の範囲外とする。

参考: [Godot OS API](https://docs.godotengine.org/en/stable/classes/class_os.html#class-os-method-create-process)

## UIと省電力

左約30%が縦スクロール一覧、右約70%が詳細。Themeで暗色背景に合う明色文字、選択色、フォントサイズを指定する。OS標準の日本語フォントをSystemFontで探し、新しいフォント素材を同梱しない。

一覧タイトルと詳細タイトル・版数は行数上限を設定する。説明文は縦スクロール領域に入れ、長文が全体を押し広げないようにする。プレビューは16:9のAspectRatioContainerと比率維持のTextureRectで表示する。

アイコンは項目初期化時、プレビューは選択変更時に`Image.load()`と`ImageTexture`で読み込む。複雑なキャッシュは設けない。未指定・失敗時は文字による代替表示とする。既存の再生SVGは利用できる環境で読み込み、利用できない場合は再生記号を表示する。既存の`.import`は保持する。

`project.godot`で`application/run/low_processor_mode=true`と`application/run/max_fps=30`を指定する。最小ウィンドウサイズは800×450。初期のウィンドウモードはGodotのプロジェクト設定で選び、終了後の復元では最大化・全画面などの元モードを保存する。全画面切替専用の操作は設けない。

## エラー処理

| 状況 | 処理 |
| --- | --- |
| gamesなし、または正常ゲームなし | 空の一覧と配置方法の案内 |
| configなし、解析失敗、必須不備、型不正、パス不正、exeなし | 所在と理由を警告ログに出して当該ゲームを除外 |
| 画像なし、画像読み込み失敗 | 代替表示で継続 |
| 起動失敗 | ダイアログ表示、状態は非実行中 |
| 実行中の起動要求 | ERR_BUSY、現在の監視を継続 |
| 正常終了、異常終了 | 元モードへ復元 |

設定不備はゲームごとに処理し、他のゲームの読み込みを止めない。展示利用者に設定不備のダイアログを大量表示しない。

## テスト方針

外部フレームワークは導入せず、`tests/game_catalog_test.gd`をSceneTreeスクリプトとしてヘッドレス実行する。専用の一意な一時ディレクトリに設定と実行しないダミーexeを生成し、記録した自身のファイルとディレクトリだけを削除する。

正常設定、任意項目省略、複数件の順序、直下だけの検出、欠落・空白・型不正、解析失敗の分離、exeの不在・拡張子、相対パス解決、Windows表記を含む外部参照拒否、空・不存在のgamesを検証する。UIの座標、色、余白は自動テストの対象にしない。

Windows実機では実ゲームの起動・二重起動防止・終了、最小化とウィンドウ/最大化/全画面への復元、失敗ダイアログ、ホバーとクリック、画像と日本語、サイズ変更、リンク判定、作業ディレクトリ依存、アイドル時CPU/GPU使用率を確認する。Godot 4.7.xでのインポートとテストも確認する。
