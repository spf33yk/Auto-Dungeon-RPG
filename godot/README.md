# Godot制作・公開手順

## 制作元

今後のGodot版は `godot/project.godot`、`godot/scenes/`、`godot/scripts/` を制作元とします。AIによる編集もこのソースへ行い、Godotエディターで開いて確認します。Web出力のJS/WASM/PCKは生成物なので直接修正・コミットしません。

既存のJavaScript版は公開URLの入口に保持し、Godot版を `/godot/` に併設します。現在のGodot版は連携確認画面です。本編の探索、戦闘、図鑑、物語、保存データの移植はまだ完了していません。既存版のセーブを読み書きしません。

## ローカル

作業ディレクトリはこのREADMEがある公開用ワークツリーです。親ディレクトリには別作業の未コミット変更があるため混ぜません。

1. `npm run godot:doctor` — インストール済みGodotと固定バージョンを確認。
2. `npm run godot:edit` — 採用済み素材を同期してエディターを開く。F6で現在のシーン、F5でプロジェクトを実行。
3. `npm run godot:test` — インポート、GDScript検査、HP判定対象のテスト、33音の存在、メインシーンの無音起動。
4. `npm run godot:export` — ブラウザ版を `output/godot-web/` へ生成。
5. `npm run godot:serve` — `http://localhost:4320/` が既存版、`http://localhost:4320/godot/` がGodot版。画面確認は `?verify=1` を付けて必ず無音にする。

初回だけ `node scripts/godot.mjs setup --templates-only` で公式Webテンプレートを取得します。Godotは4.7.2固定です。Windowsではデスクトップの既存インストールを自動検出し、別の場所なら `GODOT_BIN` に実行ファイルのパスを指定します。OSのPATHや既存Godot設定の書き換えは不要です。デスクトップの `Godot_v4.7.2-stable_win64.exe` はフォルダで、その中のconsole.exeを使います。

## 素材

`config/assets.json` に指定した原本だけを `godot/assets/` へ同期します。この同期先と `.godot/` キャッシュはGit管理しません。採用済みの原本は既存 `art/` を共有し、勝手に描き直しません。33音はLumina採用済みWAVとライセンスを使用。新規・差し替えはlumina-sfx必須です。2Dの64px基準・等倍率・4方向4姿勢・800msを維持します。

## GitHubとブラウザ公開

ソースと仕様書を同じコミットへ含め、mainへpushします。GitHub Actionsが次を自動実行します。

1. Godot 4.7.2のLinux版とWebテンプレートを公式リリースから取得しSHA256検証（次回以降はキャッシュ）。
2. Godotへの素材同期・インポート・ヘッドレステスト・Web書き出し。
3. 既存版のNodeテストと配信URL整合チェック。
4. 既存版をルート、Godot出力を `/godot/` として同じPages成果物で配信。

ブラウザ向けはGDScript・Compatibility・シングルスレッド用 `web_nothreads_release.zip` を使います。GitHub PagesにCOOP/COEPヘッダーを要求しません。C#やマルチスレッドへの変更はWeb対応を再検証してから行います。HTMLはindex.html。`.wasm` は application/wasm で配信するローカルサーバーを同梱しています。

PRではGodot source checksで同じテスト・書き出しを確認。公開物の `godot/deploy-version.json` にコミットとGodotバージョンを記録します。既存版とGodot版の生成物を混在させず、各コミットから再生成します。

## 次の移植順序

1. 準備画面・カード編集・図鑑のUI。
2. シードとターン処理を含む探索・戦闘。既存JSの検証ケースを比較用に使う。
3. B25〜B1、2周目、TRUE END、旧セーブ移行。

移植完了前にGodot版を本編として扱わず、同一シード・難易度・引き継ぎ・保存の互換を検証してから切り替えます。
