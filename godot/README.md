# Godot制作・公開手順

## 制作元

今後のGodot版は `godot/project.godot`、`godot/scenes/`、`godot/native/`、`godot/data/` を制作元とします。AIによる編集もこのソースへ行い、Godotエディターで開いて確認します。Web出力のJS/WASM/PCKは生成物なので直接修正・コミットしません。

既存のJavaScript版は公開URLの入口に保持し、Godot版を `/godot/` に併設します。Godot版はGDScript単独の本編移植プレビューです。制作の入口はscenes/game.tscn。準備・指示・探索・戦闘・初周と2周目TRUE ENDまでの進行を備えます。採用済みの画面・図鑑開閉・ページめくり・映像・音楽を移植しています。通常能力の2組のTRUE END経路と敗北1例を既存版と照合しています。全シードと全画面の完全一致の判定は未完了です。[対応状況](MIGRATION_STATUS.md)で実装と未確認を区別します。既存版のセーブを読み書きせず、旧素材確認シーンはscenes/main.tscnに保持します。

## ローカル

作業ディレクトリはこのREADMEがある公開用ワークツリーです。親ディレクトリには別作業の未コミット変更があるため混ぜません。

1. `npm run godot:doctor` — インストール済みGodotと固定バージョンを確認。
2. `npm run godot:edit` — 採用済み素材を同期してエディターを開く。F6で現在のシーン、F5でプロジェクトを実行。
3. `npm run godot:test` — 素材インポート、定義の照合、地形・初期配置・188ターンの比較、HP条件・3ボス・57スキル・30オーグメント基本動作、50階の強化能力による進行、保存・画面操作、無音起動、12件の配置比較、両主人公の描画比較、照明・霧ノイズ・敵待機・ダメージの参照比較、描画順と状態不変、全121開閉姿勢・各画面の配置検査。
4. `npm run godot:export` — ブラウザ版を `output/godot-web/` へ生成。
5. `npm run godot:serve` — `http://localhost:4320/` が既存版、`http://localhost:4320/godot/` がGodot版。画面確認は `?verify=1` を付けて必ず無音にする。検証用の準備画面と忘却の霧プレビューをタイトルから開ける。 `?verify=1&touch=1`ではPCブラウザでもタッチ用メニューと縦向き案内を検証できる。

初回だけ `node scripts/godot.mjs setup --templates-only` で公式Webテンプレートを取得します。Godotは4.7.2固定です。Windowsではデスクトップの既存インストールを自動検出し、別の場所なら `GODOT_BIN` に実行ファイルのパスを指定します。OSのPATHや既存Godot設定の書き換えは不要です。デスクトップの `Godot_v4.7.2-stable_win64.exe` はフォルダで、その中のconsole.exeを使います。

予測は準備開始時の状態を保持し、指示・装備を編集して「探索の予測」を押すと差分を表示します。次の階・保存再開では基準を取り直し、比較状態は保存しません。10試行・各1500ターンで、既存JS版の試行数選択や統計値の完全一致は残作業です。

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

## ゲーム処理と保存

JavaScript版を呼び出す互換コアは使用しません。native/のGDScriptがゲーム状態・乱数・ターン・技能・UIを実行します。data/は文字・数値・画像登録・既存演出の座標データのJSONです。制作時の参照出力はnode scripts/export-godot-reference.mjs、整合確認は同コマンドの--check。図鑑・UIの参照出力はexport-godot-codex.mjs。通常能力の比較はexport-godot-journey.mjs、表示計算はexport-godot-presentation.mjsで参照を生成し、同じ--checkで検査します。戦闘表示の参照はexport-godot-combat.mjsで生成し、同じ--checkで検査します。動画の再変換にはFFmpegを指定してconvert-godot-media.mjs --bin <実行ファイル>を使い、派生物とmanifestを同時更新します。CIは保存済みハッシュを検査するためFFmpegを要求しません。

Godot専用のnative-journey-v1.jsonと設定をuser://へ保存します。verify=1／--verifyでは別のverification-journey-v1.jsonを使い、BGM・映像内音声・効果音を停止し、通常設定へ書き込みません。既存JS版のlocalStorage・v16は触りません。Godot保存は設定からJSON文字列の出力／読み込みが可能です。既存ブラウザ版の最新版で書き出したv16・25階ルートのJSONも貼り付けて移行できます。出所と進行を確認して確定すると、現在のGodotの旅を1件退避して置き換えます。「読み込み前の旅に戻す」で復元できます。古い形式は既存版の最新版で開いて再出力してください。探索は休止して再開し、敵操作の効果・ボスの構え・報酬と支払済み再抽選の選択待ちも保持します。制作時の比較はexport-godot-save-import.mjs --check、実行時の変換と検証はGDScriptのみで行います。

本編の標準ゴシック体にはNoto Sans JP（OFL）を同梱します。既存JS版の書体は変更せず、PixelGameFontJPを本編へ適用しません。ライセンス・取得元・SHA256はart/fonts/noto-sans-jp/に保持します。

## 完成条件

通常の資源で初周からTRUE ENDまで検証し、既存版の難易度を維持できることを確認します。通常能力の階段重視と敵操作重視の各初周／2周目、敗北1例の計10,319操作を照合しています。固定走行は一般的な勝率を示さず、強化能力の全階検査とも区別します。図鑑の全コマ・映像切替・BGM・紙面演出・各画面の一致確認と残作業は[MIGRATION_STATUS.md](MIGRATION_STATUS.md)で管理します。未完了のGodot版で既存版を置き換えません。既存版の仕様・操作・見た目を再現した後に、Godotアセットを使う改良へ進みます。


演出表示の参照はnode scripts/export-godot-effects.mjsで生成し、--checkで検査します。?verify=1&effects=1ではスキル・罠・デバフ・3ボスの予告を選び、1/60秒・0.4秒送り、再生／停止、対象移動、骸／倅切替を行えます。通常のセーブには反映しません。

?verify=1&tempo=1は通常保存・検証保存から隔離した連続発動プレビューです。休止／再開、1／2／4倍速、1ターン、骸／倅切替で演出中のターン継続と通知を確認できます。通常探索はスキル・罠の表示が残っていても進み、通知は1件3.2秒で順番に表示します。

装備一覧はGodot標準Treeを使用します。武器／防具と表示順を選び、↑↓キーで比較、Enter／ダブルクリック／ボタンで装備できます。探索中の状態確認では変更できません。性能・所持品の保存順は維持します。

装備の無音検証は?verify=1&equipment=1で開けます。武器4個・防具4個の仮の旅で、通常保存・検証保存を上書きしません。

拡張機能は項目の選択と購入を分離します。↑↓やタップで詳細を読み、購入ボタンで確定します。?verify=1&extensions=1は保存から隔離した無音のB24プレビューで、&start=1を付けるとB25の購入禁止を確認できます。

技能境界の参照はnode scripts/export-godot-boundaries.mjsで生成し、--checkで検査します。973の技能ターンと6,510の星段階・HP・経過ターンの能力計算を既存版へ照合します。これらは合成ケースで、通常資源による勝率やクリア所要時間の検証には数えません。既存Godot保存の部分的な敵操作情報は読込時に補完します。

報酬の無音検証は?verify=1&rewards=1（8候補・所持オーグメント30種類）、&augment=1（オーグメント3択・所持スキル30種類）です。通常保存・検証保存へ書き込まない仮の旅です。候補と所持欄の縦スクロール、最終候補のフォーカス、常設のリロール、所持スキル欄の開閉を確認できます。
