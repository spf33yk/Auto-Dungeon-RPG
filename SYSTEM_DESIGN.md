# 骸の旅路 ― システム設計書

更新日：2026-11-25。保存v16。現行仕様は[SPEC.md](SPEC.md)、企画は[DESIGN.md](DESIGN.md)。

## 1. 構成と責務

ビルド不要のJavaScript ES modulesとCanvas。server.jsで静的配信し、index.htmlのimport mapで内容ハッシュ付きURLを指定する。ゲーム進行の乱数と視覚表現の時計を分離する。


| 分野 | 実装 | 責務 |
|---|---|---|
| 定義 | data.js、field-events.js | 敵・装備・強化・エリア・階数・異変・次階ヒント |
| 本編 | game-engine.js（入口engine.js） | 状態・地形配置・行動・戦闘・拾得・周回・保存正規化 |
| 地形 | dungeon-layout.js、boss-arena.js、crypt-obstacles.js | 通常階ランダム・対称ボス部屋・墓石と到達可能性 |
| 指示 | card-orders.js、card-placement.js、orders.js、directive-safety.js | カード判定・配置・旧指示互換・停滞検出と基本行動への復帰 |
| 回復互換 | healing-items.js | 泉と回復ポーション・取得カード・選択待ち候補・プリセットの固定移行 |
| 所持 | card-access.js、card-catalog.js、card-inventory.js、retired-cards.js、directive-card-migration.js | 初期6枚・52カード・抽選・図鑑・旧カード移行 |
| 罠 | traps.js、art/props/traps-v1/format.json | 6種類・接触検知・破損抽選・期限付き状態・共通64px素材 |
| 成長・報酬 | progression.js、drop-system.js、reinforcements.js | EXP・二段階ドロップ・保存RNG・増援 |
| オーグメント | augments.js、augment-view.js、augment-art.js | 30効果・3択・計算・共通画像付き表示・配信URL |
| 画面統括 | app.js、index.html、style.css、screens.css、antique-ui.css | 入力・フェイズ表示・ダイアログ停止・描画・保存 |
| 図鑑 | codex-book.js、codex-book-view.js、codex-opening.js、codex-page-turn.js | 一覧・詳細・背表紙固定の開閉・ページ送り・中断制御 |
| 共通UI装飾 | gold-ui.js、gold-art.js、art/ui/antique-gold-v1 | 共通アイコン・見出しの別描画・同一階層の外枠接続タブ・通常/または条件の同画像・無移動色変換・反復面と固定角の分離・古金縁・通常操作のグレー面と土台・スクロールの固定端・反復面・種類別全面色・ホバー強調・共通スクロール素材・画像ハッシュ配信 |
| 指示UI | card-editor.js、editor-scroll.js | ドラッグ／タップ・行ゴースト・再描画前後の位置保持 |
| 準備予測 | exploration-forecast.js、forecast-view.js | 複製状態の非同期試行、比較表と指示行の診断 |
| 表示・設定 | display-mode.js、ui-settings.js、screen-tutorial.js | 16:9拡縮・全画面要求・端末設定・古金共通テーマ・案内 |
| 視界・地図 | map-view.js、map-discovery.js、scene-lighting.js、scene-depth.js | 追従カメラ・入室式地図・明暗・足元ソート |
| 素材描画 | skill-effects.js、character-animation.js、terrain-view.js、wall-tileset.js、entrance-view.js、prop-view.js、readable-props.js、enemy-view.js | 形式検証・セル切出し・統合壁・小物・敵HP表示 |
| 演出 | awakening.js、normal-ending.js、subtitle-player.js、opening.js、thought-view.js、story-text.js、damage-view.js、log-visibility.js、field-messages.js | 回想・終了・文字送り・タイトル版・思考・ダメージ・5秒ログ |
| 音 | scene-music.js、game-sfx.js、sfx-assets.js、app.js | 場面BGM・ループ・音量・ブラウザの再生許可、Web Audio効果音 |
| 検証 | *.test.js、test-support/ | Node標準テスト。画面確認は隔離したローカル保存で実施 |

## 2. 状態と遷移

本編の新規開始はversion16・shortJourney=true・floor6（B25）・phase awakening。旧セーブも同じ表示階の25階ルートへ移行し、B30〜B26にいる場合はB25へ移す。初期所持6種類と自分→階段の1行、Lv1・HP54・記憶の欠片12を設定。profileは複製して引き継ぐ。初回通常エンドで実所持カードをcarryCards、指示枠・複数条件・「または」の解放をcarryInstructionsに記録し、以後は更新せず各旅の開始で復元する。新ルートのボス固有技は敵インスタンスの発動済みフラグで再発動を防ぐ。

app.jsのshowingTitleはエンジンphaseと別。タイトル中はtick・自動保存を止め、hasSaveでLoadGame可否を管理。開始前映像・開始字幕も一時UI状態。開始3択の候補と未選択状態はエンジン状態として保存する。

awakening → 字幕・開始選択 → explore → cleared → prepare → explore。B1の撃破後はオーグメント候補を作らず、B1 clearedからascendするとending。初回・古びた遺書なしはnormalClearsを増やし、周回後の古びた遺書所持はprofile.trueEndingを設定する。runEndingにfirst／will／missedを保存して再読込時に同じ字幕を表示。古びた遺書は既存のletter項目を使用し、旧セーブの未取得箱はB15から外す。開始階で未取得ならwillChestRevisionで一度だけ箱を補う。取得済みフラグは引き継ぐ。dead／あきらめる／次の旅ではprofileを引き継いでnewGame。field-messages.jsはボス生存から撃破への変化と古びた遺書取得を検知し、既存キューで回想を報酬選択に先行させる。古びた遺書は同じキューから中央の文書ダイアログへ分岐する。古びた遺書の字幕はfield-messages.jsがSubtitlePlayerを使用し、段落ごとに描画時計で進める。古びた遺書のダイアログの背面だけに4pxのぼかしを適用する。紙面画像のデコードと登場アニメーションを待ち、描画時計で250ms経過してから字幕を始める。紙面の描画は字幕から分離し、全面のページ送りボタンと独立した閉じるボタンを重ねる。オーグメント選択中の所持スキルは所持カードをテーマで分類する。エリアの壁色はterrain-view.jsで元アトラスと色ごとに一度合成し、既存の壁描画・照明処理で使用する。デバッグはルートの開始階に一時解錠フラグ付きで移動し、探索再開後の通常tickと古びた遺書取得通知を通る。debugWillChestは取得または階再生成で消去する。運命の賽の当落用乱数は所持・未発動のカード箱に限り1回使い、候補生成の乱数とは別に処理する。

tickはexploreかつaugmentOffer・cardOfferなしでのみ実行。turnは旅の累計、stepsは階ごとの経過。カード行を判定し、隣接戦闘またはスキル・退避・移動を実行、拾得・罠・敵行動・Clear・増援の順に処理する。ボス撃破の3択発生時はその先の処理を停止する。

罠はtriggerTrapで骸と敵の双方を処理。骸の行動後、各敵の行動後（操作済みの敵も1回）に接触を判定する。trapContactは同じマス上の再発動を防ぎ、空き床へ出ると解除。転移の着地点を記録し連鎖を防ぐ。trapStatusのsnare／weaken／mistは階のstepsによる絶対解除期限、trapAlarmは誘導先と期限。状態判定・攻撃倍率・視界減算は実戦と予測で共用。棘の撃破は既存defeatEnemyへ合流し報酬を一度だけ処理する。種類・状態・接触位置はv16の任意フィールドとして検証し、旧罠の種類省略は棘として扱う。tickの任意コールバックで作動地点と転移先を描画側に通知する。trap-effects.jsは128pxセルを足元基準で描画し、深度順のキャラ描画後、敵ラベル前に重ねる。視界外の敵の演出は描画しない。予測・セーブは演出キューを扱わない。

## 3. 保存・移行

状態本体の進行、grid・敵・品物・seen・visited、装備、levels、level／experience、orders、ownedCards／newCards、augments／augmentOffer、seed／rngState、profile等をJSON化しabyss-normal-v2へ保存。normalizeSaveがv2〜v15を順次移行しvalidateSaveで検証する。全データ初期化と旅だけの初期化はデバッグで区別する。

旧鍵・廃止カード・常時スキルは互換移行で処理し、新規取得とは分ける。data.jsの旧rewardDefinitions・chestRewards、orders.jsの旧形式、非公開の旧図鑑経路が残っていても、現在の画面で利用する新規カード箱・4図鑑とは区別する。

ゲーム保存とui-settings.jsの端末設定を分離。設定はミニマップ・映像スキップ・BGM・効果音・画面揺れ・明るさ・オプションの高コントラスト・画面別案内閲覧フラグ。optionsContrastが未定義ならOFF。手動保存とタイトルに戻る際の保存は既存saveを共用し、保存形式はv16。案内やスクロールのためゲーム保存版を上げない。視覚時計、ドラッグ・選択、スクロール、ダメージ演出は一時状態。

## 4. 乱数・地形・到達性

地形用random(seed＋floor×997)、異変用fieldPlan、戦闘・報酬用rngStateを区別。保存済みの敵・品物・3択は読み直しで再抽選しない。地形は47×35、通常階は接続グラフと部屋、ボスはbossArena。通常ルートは6エリアを選び、定義上の10エリアすべてを均等配分しない。

routeは既知床を使う幅優先探索で、敵側の経路だけ未知床も利用できる。障害物・敵・目的地を考慮する。視界は四角い範囲と遮蔽、MAPの部屋公開は別モデル。canSeeを敵対象・図鑑登録・描画の共通根拠として使う。

## 5. 描画と座標

ワールドは1マス64px。UI設計座標は1280×720で等倍率拡縮、Canvas描画面は1920×1080。cameraForが通常時の固定倍率と主人公位置から追従カメラを計算し、視覚上の移動補間を使う。身体64px、保存セル128px、ワールド64px、画面倍率を混同しない。

主人公はdata-heroからmukuro-march64-v1/sprites.jsonを読込。character-minimal-4dir/v1は3列互換を保ち、4列ではanimation.cycleDurationsMsの4要素を検証する。4列の接地A／足上げA／接地B／足上げB、行は下・左・右・上。128pxセル・足元原点[64,96]・displayScale1.71875。appの独立したidleClockをsample.cycleElapsedへ渡し、characterActionFrameで120/280/120/280msの連続周期を選ぶ。攻撃・死亡・reduced-motionは接地0。攻撃の踏み込み・斬撃は表示だけで、判定やグリッド座標を変えない。旧3列屈伸・character-4dir/v1は互換維持。[足踏み版採用](docs/characters/MARCH64_INTEGRATION.md)。

床はシームレスfloor-texture/v2、壁はwall-material/v1入力・wall-autotile/v2配信。北1・東2・南4・西8で接続番号を求め、入口と角も同じ壁PNG・光源・riseで描く。15は埋め壁で外枠なし。旧entrance-parts/v1を別材質として重ねない。前景壁は通行床からはみ出さず、足元深度で描画順を決定する。明暗は実視界に合わせ、既知地形を薄暗く残す。

敵の攻撃はcontrolledHitHeroがdamageEventsへsource座標を付加し、enemy-attack-animation.jsが対象個体の参照を解決する。app.jsのenemyAttacksは描画専用で、combat.actorTimeを共用して停止・倍速・動きを減らす設定へ対応。身体・影を同じoffsetで動かし、攻撃マークはラベルより後ろへ描く。種IDではなくオブジェクト参照で複数個体を区別。damageEventsは保存・予測署名から除外、読込時に消去。フロア／旅の切替と個体消滅で演出を破棄する。

## 6. 準備UI・スクロール

renderOrderEditorは折返し可能な操作欄とorder-history.jsの準備内履歴を同期する。instruction-upgradesはorder-expansion-dialogへ配置し、購入後に残高と非活性状態を更新する。履歴は指示とfixedOrderExpandedだけをJSONスナップショット化し、購入やゲーム乱数を含めない。

HUDは探索・準備で共用。回復ポーションの残数は探索時だけpotionStockから描画し、アイコンはマップと同じアトラスを使用する。ResizeObserverがHUD下端＋余白を--shared-hud-spaceへ設定。#workspace:beforeの上端をこの値、左右・下端を0にして準備枠を描画する。主枠20px・パネル16px、48pxスライスの9分割、辺repeat、pointer-events:none。画像比率保持・内容の安全余白を設ける。

renderCardEditorは指示・能力・所持・phase等の署名で不要なDOM置換を避ける。変更がある場合だけeditor-scroll.jsがホスト・パネル・一覧の縦横位置を採取し復元。WeakMapで前回の指示オブジェクトと行の対応を保持し、移動後の横位置をその指示へ追従する。保存へDOM情報を含めない。

ドラッグはPointer Eventsで、カード／行の複製ゴーストが掴んだ位置に追従。タップでも選択→配置、番号選択→移動先行に対応。カード列のoverscroll-behavior-yはautoで指示一覧の縦スクロールを遮らず、横だけcontain。カードや行番号以外はpan-x pan-yを許可する。

## 7. 予測・停止・案内

forecastExplorationは入力を複製して本編tickを試行し、実状態や乱数を変えない。入力署名は表示専用ログ・intent等を除外。変更時は世代を更新し古い結果を破棄、短い処理区間ごとにUIへ制御を返す。未選択の将来オーグメントは付与しない。

openDialog／finishDialogは元のpausedを保持し、他のダイアログが残る間も停止。オプションの各カテゴリは同じ設定コントロールを使い、状態表示と探索指示はそれぞれネイティブdialogで開く。設定初期化はui-settings.jsの既定値を使い、対象カテゴリのキーだけを上書きする。オプション・旅の記録は固定枠とヘッダー／フッターを共用し、一覧だけ内部スクロールする。図鑑はcodex-book.jsが専用dialogの表紙・目次・遷移を制御し、codex-book-view.jsが現行stateから左右ページを生成する。保存データを変更せず、未登録レコードを匿名化する。codex-page-turn.jsは7つの参照姿勢を補間し、1200×798の本と上150pxを加えたCanvas座標を固定する。紙の内端全体を中心線へ接続し、裏面は薄い縁にする。古紙素材の紙面に合わせて描画範囲を調整し、曲線制御点を含む範囲へ質感を描く。紙面だけに淡い明色を10%重ね、めくる面と裏縁も同様に明るくする。戻る操作は中心軸で左右を反転する。RAFとトークンで連打・閉じる際の古い遷移を無効化する。CODEX_ARTの画像を起動待機と図鑑readyで読み込み、外装はCODEX_ART.caseの一体型continuous-case.pngを開閉・静止表示で共用する。目次と一覧の枠・ホバー・フォーカスはcodex-book.cssで制御する。update-assets.jsが画像・JS・CSSの配信ハッシュを更新する。探索停止と閉じた後の復帰は共通openDialog／finishDialogを利用する。全件ログは時系列表示で最新位置へスクロールする。宝箱の表示と確定はchestPicksRemainingを共用し、スキルは当たりでも1枚で確定する。normalizeSaveは旧版でスキルを取得済みの当たり選択を閉じる。screenTutorialsはprepare7手順のみ。探索はaugment-dialog内の短い案内に限定し、取得成功時に端末設定tutorials.exploreをtrueへ保存。NewGameで両フラグをfalseへ戻す。オプションは次のオーグメント選択時の案内を再予約する。ログはlog-visibility.jsが5000ms・ホバー／タップ保持を管理する。

## 8. 指示とセット・報酬の共通化

actor-rules.jsが実行者の対応範囲を定義し、敵はenemy-control.jsの状態と通常AIの周期を共有する。HP条件はhp-condition.jsでsubject=self／enemyを独立評価。subject未定義だけ従来の実行者へバインドする。敵参照はcanSeeの現在視認・生存・正の最大HPで絞り、ボス優先→マンハッタン距離→Y→Xの順に選ぶ。条件の重複キーはHPだけID＋有効判定対象とし、他はIDのまま。新規HP配置は明示subjectを保存し、既存セーブ・プリセットの未定義subjectは書き換えない。編集UIのsubject変更はreplaceCardRuleで原子的に確定し、不可なら選択値を戻す。予測署名と履歴はorders全体を含むためsubjectを保持する。directive-safety.jsで待機・停滞・1000ターンを検出し、本編と予測の共通tickで適用する。

active-directive.jsが実際のexecutingRuleから番号・対象・条件・効果を整形し、thought-stack内のmemory-quote直前へ表示する。基本AI時は空欄。ログ消去と分離する。

build-themes.jsが5テーマ・30オーグメント・30スキルを定義。set-bonuses.jsが所持・解放済み・有効配置の異なるスキル数から星を算出し、augmentStatsがaugment-growth.jsの個別表から性能を取得。セット強化はオーグメントに適用する。スキルによる睡眠・移動制限・防御低下・打撃弱化は既存の期限付き効果に格納し、通常敵は個別の状態を使う。augment-strength.jsが基本／星別の説明を整形、augment-view.js／theme-view.js／hover-help.jsを通して選択・図鑑・説明ウィンドウへ共通反映する。探索・準備の共通HUDは同じ効果と星を参照し、効果の説明はHTML popoverで装飾枠より手前に表示する。

card-inventory.jsで宝箱の種類別候補を生成・保存、selectChestCategoryで一度だけ種類を固定しchooseChestCardで取得。取得は次の準備で配置可能。newCardsは初取得の追加カードだけを記録し、準備出発成功時に解除する。

カード内の数値入力は編集groupとinputを分離し、枠のドラッグと競合させない。カード返却はリストへ集約し、編集後に予測を再計算。order-presets.jsが端末の名前付き指示を保存し、現所持・容量・改訂番号を検証する。

個別成長はaugment-growth.jsの数値表を本編・予測・説明で共有する。候補最大8枚とconsolation、能力補正ピークの小数を保存v16で検証し、旧箱の外れ報酬は10個のまま扱う。

## 9. 描画・配信・検証

scene-lighting.jsのexplorationLightGeometryがradius(state)+1.3マスの光半径を生成する。暖色screen＋黒source-overの2グラデーションをカメラのワールド領域全体へ描き、Canvas状態を復元する。app.jsはマス別の床暗転を重ねず、drawSightWallのsmooth経路で原壁を描いて共通照明へ渡す。位置は移動補間へ追従する。照明は表示専用。敵・品物・AI・発見・MAPは四角いcanSeeを参照する。通常カメラ倍率は視界強化に依存せず、霧だけ近づける。準備の外側遮蔽・内側透過・土台の等倍率・レアリティの前景描画はscreens.cssで管理する。

scripts/update-assets.jsがブラウザJS・CSS・対象素材の内容ハッシュを配信URLへ反映。変更時に更新して--checkを通す。Node自動テストとローカル画面確認を基本とし、配信固有の障害がある場合だけ公開走行を追加する。

scripts/verify-clearability.jsは本番ロジックを直接使い、現行UIにある準備操作・報酬選択だけで旅を検証する。初期値・HP・敵・乱数・未所持カードを改変しない。ゲーム内に購入UIのない能力強化は使わない。検証値はdocs/verification/CURRENT_BALANCE.md、実施内容と未確認はIMPLEMENTATION_NOTES.mdへ記録する。

TRUE本編、仲間指定、追加アニメーション、実機スマホは残課題。旧セーブ対応のコードと素材は互換機能として残すが、旧仕様の制作履歴は現行資料へ掲載しない。

回復はheartを新規配置し、BALANCE.heartCount=2／heartHeal=10。isHealingItemは旧potion／herbも認識。migrateHealingItemsはvalidateSave前に行・カード集合・品物・候補を固定置換し、プリセットはhealingRowを使う。図鑑・新規抽選には泉カードを含めない。readable-props.jsのフレーム配置とformat.jsonはテストで照合。新アトラスを先に描画し、未ロード時のみ従来prop-viewへフォールバックする。

回復の表示名・カード名は回復ポーション、アトラスの主フレーム名はpotion。保存中のheart／herbは同じフレームへ別名解決する。名称・絵の変更で回復量・配置数・抽選・指示処理・保存版を変えない。

探索通知はfield-messages.jsがUI直前／直後のgimmick.triggeredとthemeState.usedの差分から抽出。実スキル消費の差分を使い、ログ文言や乱数へ依存しない。FieldMessageQueueはseed・profile.runs・floorの場面キーで同期し、別の階／旅では破棄する。エンジンや予測に通知待ち状態を追加しない。

app.jsはtick完了後に通知を積み、入場通知中だけ次tickと宝箱・オーグメントの自動表示を抑止する。専用native dialogをマップの実矩形へ位置合わせし、下部HUDの上へ配置。入場ダイアログの閉じるイベントには汎用finishDialogを適用せず、paused／dialogWasPausedを書き換えない。最後の確認でlastを更新しrenderを再実行して報酬表示へ引き継ぐ。resizeで位置を再計算、暗転やぼかしを使わず、prefers-reduced-motion時は▼を動かさない。

スキル通知は別の非モーダルDOMとFIFO列で扱い、active（進行停止）は入場通知列だけを参照する。requestAnimationFrameで表示中の実時間3200msを消費。別ダイアログ・画面非表示時はタイマーを止めるが、スキル列の存在はtick・報酬表示・フォーカス・休止フラグへ影響しない。pointer-events:noneで操作を遮らず、階／旅変更で表示と列をともに破棄する。

card-editor.jsのfixedInstructionRowsは隣接攻撃・階段探索の読取専用2行を描画する。data-fixed-order領域への配置を拒否し、説明行はs.ordersに格納しない。FIXED_STAIR_RULEとplanHeroTurnの未踏探索で階段探索を構成する。planHeroTurnから非隣接の可視敵への接近フォールバックを削除し、隣接戦闘と能動指示の優先は維持する。

各行はarticle／divの操作欄・要約欄・本文で構成。有効／無効の隣の開閉ボタンはfoldedを行データへ記録し、再描画と保存を行う。固定行はfixedOrderExpandedへ展開中の添字を保存する。旧保存は未記録を許可。編集行のfoldedは複製・編集・並べ替え・プリセットで保持。閉じたarticle全体へrowのドラッグ元を設定し、行全体を掴んで移動する。音量はabyss-ui-settingsのbgmVolume（初期5）、soundEnabled（初期true）、soundVolume（初期10）で管理する。

app.jsのsyncSceneViewportはany-pointer:coarseからdata-touch-controlsを設定。screens.cssでHUDの押下領域・アイコン・間隔を--game-scene-scaleの逆数で補正し、ResizeObserverで準備領域の開始位置を追従させる。行の有効／無効と折りたたみは同じ詳細度のCSSで寸法を統一する。

INITIAL_CARDSからaction:waitを除外し、カード箱の既存NORMAL抽選へ含める。migrateDirectiveCardsの待機自動付与を廃止し、明示所持・配置済みの互換は維持する。保存v16は変更しない。

## スキルFXのイベントと描画

tick(s,{onSkillEffect})は任意の表示用観測者を受け取る。skill-effect-events.jsが実行直前の使用済み集合・ダメージ列の先頭・使用者座標を取得し、実行直後に新しい消費と実際の命中座標を抽出する。敵の通常行動前に通知するため、後続の敵の攻撃をスキル命中として誤検出しない。敵操作にも同じ観測を適用。コールバック未指定の予測・検証は従来どおり動作し、sには演出列を格納しない。

app.jsは発動前に捕捉した敵の参照へイベント座標を対応づけ、skill-effects.jsのUI列へ渡す。各entity描画と同じ補間・presentation offsetを使って身体中心を計算。生存中はその中心、死亡済みは命中座標に元スプライトの中心補正を適用する。主人公の中心はcharacterDrawBoxと同じ等倍率変換。全FXをワールド描画の後へ置き、名前や数値はその上に描く。

skill-effect-art.jsはscripts/update-assets.jsがformat.jsonから生成し、5テーマ＋ボスの6画像のSHA256付きURLと登録データを一緒に提供する。6枚のアトラスだけを本編へ採用し、原画・試作GIFは配信しない。heroClockで単発2800msを進め、休止では停止、Clear直後の残り再生を許可。動きを減らす時はピーク静止。場面変更でUI列を破棄し、保存へ含めない。

## 起動と準備画面の表示

app.jsは起動時にtitleAssetsReady・gameAssetsReadyと共通UI画像のpreloadAssets、screenFontsReadyを待つ。共通画像はGOLD_ART・AUGMENT_IMAGES・THEME_IMAGESに加え、DOMの画像とdataset、CSSルールのローカル画像URLから収集する。画像通信は最大6並列・同一URLは1Promiseを共有し、失敗キャッシュを捨てて再試行できる。全画像とタイトル映像が準備できてからモジュールimportを完了し、index.htmlが2描画フレーム後にdata-startupを解除する。主人公・壁・スキル・マップ画像の失敗を黙って通過させない。screenFontsReadyはdocument.fonts.readyだけを期限付きで待つ。標準書体構成を使用し、追加のドットフォントは要求しない。CanvasとDOM/CSSの双方から保管フォントへの指定を除く。保管原本/WOFFと変換手順は本編の表示経路へ接続しない。

準備タブはorders／gear。gearの描画にexpedition-summaryのIDを除去したコピーと既存の装備UIを併置し、能力確認と装備操作を統合する。下部のprepare-journalと非表示のprepare-statusボタンを除去。ログ本体の保持と上部ログアイコンは維持する。abandon-runの左autoマージンとprimaryの左0マージンで右側へ2ボタンを隣接配置する。

## 戦闘接触の描画層

combat-feedback.jsが被弾群を最大64件保持し、実時間相当のtimeと姿勢用actorTimeを分離する。advanceCombatFeedbackは次の接触と停止終了を区間積分し、フレームレートに依存せず同じ停止量を適用する。app.jsのheroClockは演出の経過時間、combat.actorTimeはCharacterAnimation・敵の踏み込み・移動補間へ使用する。スキルの8コマと粒子・火花・白化は停止中も進む。1tickにつき先頭の非罠被弾だけに停止枠を与え、同時対象／追撃で加算しない。

damageEventsへ表示用source／impact（melee・skill・splash・trap）とスキル時のskillIdを付記。攻撃・被害の計算や乱数には使わず、保存・予測署名からも従来どおり除外する。UIはtick前の個体参照一覧から被弾者を対応づける。撃破後は短い描画用ghostだけを残す。元のゲーム配列へ戻さない。

敵の純白画像は既存アトラスを起動後のcanvasへ描き、source-inで白くしたものをメモリ内に作る。PNG追加・形状変更・マス矩形のフラッシュは不要。身体描画へ反動を加え、同じ変換をスキル中心へ渡す。背景と世界FXの後で揺れを打ち消してラベル・数字を描き、HUDとミニマップへ伝播させない。damage-view.jsは接触で発行された数字の跳ね・フェード・末尾点滅を管理。新設定screenShakeはui-settings.jsで初期trueを補い、BGM等を維持して保存する。

攻撃用skillIdはtheme-runtimeのhitからattackEnemyまたは敵操作経由のcontrolledHitHeroへ渡し、表示イベントにのみ記録する。combat-feedbackのBLADE_SKILLSで6種の追加軌跡を分類。start（姿勢開始）とcontact（接触）を別に保持し、即時接触のスキルでも軌跡を姿勢へ合わせる。heroAttackAimは実被弾または専用FXの攻撃分類から姿勢方向を返す。外れ時は直前の向きへ姿勢だけを出し、命中キューを増やさない。

## 入場通知と表示座標

field-messages.jsのhouseEntryReadyは移動補間のtime+durationで入場表示の完了を判断。通知はpush時点でactiveとなって次tickを抑止するが、render({ready:false})ではshowModalしない。appの描画時計はその間も進み、完了フレームでrenderしてBGMを同期する。musicSceneのhouseEnteredは既定でgimmick.triggered、UIではtriggeredかつ!fieldMessages.waitingを渡し、論理座標だけ先に入った間の曲変更を抑える。読込時は補間がないため保存されたtriggeredのまま専用曲を使い、過去の通知を再生しない。

idleClockは探索表示中に進む足踏み専用時計。動作中はactorTimeの差分を加算しヒットストップを維持、休止・モーダル中はフレーム経過時間を加算する。idleFootstepSampleは休止中の姿勢だけ待機へ置換し、位置・向きと移動／攻撃状態本体は変更しない。非表示・タイトル・死亡はこの継続対象外。reduced-motionの固定コマも維持する。

fieldMessageLayoutはhostとHUDのgetBoundingClientRectから実画面の幅・高さ・位置・文字サイズ・paddingを一度計算。ダイアログとbody直下へ移したスキル通知へ同じborder-box寸法を適用し、拡縮されたmainの祖先でviewport座標が二重変換されることを避ける。host/HUDのResizeObserver、resize、visualViewport.resize、fullscreenchangeで追従する。

## 霧BGMと指示の一括折りたたみ

scene-music.jsはgimmick.idがfogの場合もphaseを参照し、prepareはdungeon、explore／clearedはfogを返す。霧の視界・描画処理はこの変更で触らない。カード編集のdata-order-fold-allはcard-orders.jsのcollapseAllCardRowsを呼ぶ。prepare以外は変更せず、各orders[].folded=true、fixedOrderExpanded=[]だけを更新する。signatureへfixedOrderExpandedも含め、既存の再描画・スクロール保持・自動保存へ接続する。全行閉じ済みならボタンを無効にし、ゲーム判断・有効状態・カード所持には触れない。

## 霧と敵待機の軽量描画

fog-effect.jsのFOG_EFFECTを描画設定として、fogPixelsで160×90のRGBAを作りcreateFogEffectが1枚のcanvasへキャッシュする。50msの時刻区間と主人公中心で更新を判定し、静止モードでは同じ画像を再利用。固定ハッシュの滑らかなノイズ・正弦帯・密度マスクを使い、ゲーム乱数を呼ばない。描画時だけtransformを単位行列へ戻し1920×1080のマップ空間へ重ね、元の世界変換へ戻ってFX・ラベル・数字を描く。背景の明暗・視界判定は参照・変更しない。

enemy-idle.jsのENEMY_IDLEはperiodMs=1400／amplitudePx=2／footRows=10。敵アトラス読込時のアルファから各64pxセルの足元分割位置を一度計算。drawEnemySpriteの任意crouch／cut引数で足元側と上半身を別々の等倍率矩形として描き、上半身だけ最大2px下げる。createEnemyIdleSamplerのWeakMapへ初期位置とID由来の位相を保持し、敵本体・保存へ追加しない。既存の攻撃・反動を先に評価して屈伸を抑止。スキル中心は有効な屈伸量だけYへ加算し、影とHPは足元座標のまま。未読込・未知画像は従来の描画へフォールバックする。

オーグメント確認はpendingAugmentで候補IDだけ保持し、confirm-augmentで既存chooseAugmentを呼ぶ。確認を閉じても元の候補ダイアログを維持する。

ui-settings.jsのscreenBrightnessが設定値を正規化しread/saveで保持する。scene-lighting.jsのlightingShadeColorsが標準の暗転各段階のアルファを補正する。app.jsはdrawExplorationLightへuiSettings.brightnessを渡し、スライダーinputと標準復帰で保存・表示更新・drawを行う。スライダーは表示0〜100、保存は表示＋50。読込時の表示は保存−50とし、標準は表示50／保存100。既存保存の移行書換えは不要。

extensions.jsは解放・支払い・再抽選・休止回復・交換・任意保存項目の検証を担当する。game-engine.jsのvalidateSaveからvalidExtensionsを呼ぶ。extension-view.jsは既存3強化＋新4機能を3枝と詳細欄へ描画。app.jsはツリー操作・オーグメント再抽選・休止回復、tactics-ui.jsは宝箱再抽選を接続する。各操作は状態／残高・権・ストックを再検証してから対応資源を消費し、再描画と保存を行う。回復はappの明示pausedとイベント・モーダル不在を併せて判定する。候補乱数はnextRandomで進め、未確定交換を保存する。

extensions.jsのnormalizeExtensionsが旧解放をserviceRevision=1の残数へ一度だけ変換する。cardRerolls／augmentRerollsは購入時増加・リロール時減少。potionStockは購入／満タン拾得で増加し、休止使用で減少。game-engine.newGameはfirst-aidとarmor-1・potionStock=1を付与。screen-tutorial.jsのtutorialKey／tutorialStepsで階別手順を選び、app側は本文と進捗を描画し、同じ手順配列で操作完了を判定する。操作中はtutorial-spotlight.jsが可視領域に合わせて暗転キャンバスに穴を開け、対象の再描画・スクロール・リサイズに追従する。キャンバスはポインター入力を通し、操作案内とカードのドラッグ表示はその上に描画する。選択候補のaugmentCardはセット説明とホバー説明を省く。ひとやすみの回復ポーションボタンはpointer-events:autoで背景と独立してクリックを受け付け、extensions.jsで使用条件を判定する。guideは旅のtutorialFloorsへ各階完了を保存し、旧UI設定とは独立する。

augment-rerollはaugment-choices後の兄弟要素。tactics-uiのrb.hiddenは未決定categoriesの有無で切り替え、selectedKindまたはcategoryLockedで種類確定を判定する。

EXTENSIONSは取得前提を持たず、unlockExtensionも前提検査を行わない。forgeの実行関数とUIハンドラは削除し、旧保存のunlocked内forgeだけ許容する。指示拡張は他の項目と同じノード書式とselectedクラスを使う。

拡張入口は準備タブ列に置き、card-editor操作欄には描画しない。ウィンドウは画面寸法から定まる固定幅高と内側スクロールを使う。startExchangeは解放・階別回数を参照せず、同種の異なる2枚を検証し、候補を生成してからカード2枚と費用を消費する。新候補はsources/paidを保存。chooseExchangeは支払済み候補を付与し、旧source形式だけ未消費1枚を取り除く。保存検証は新旧両形式を扱う。pickCandidateを共用し、再取得した元カードが所持されていても保存を拒否しない。

order-capacity.jsのactiveOrderCountを行追加・再有効化・保存検証・プリセット保存読込・行数表示で共用する。無効行を保ったまま有効上限を検査。equipment-panel.jsはgearDeltaとequipmentPanelで装備種別に対応する比較値と原inventory添字の操作ボタンを描画する。app.renderTabは種類別一覧のscrollTopと詳細のopenを維持する。主要ステータスはstatsを使用し、比較は装備個体のgearStats差。元のステータスHTMLは詳細内へ保持する。

data.equipmentのarmor-0は基礎DEF1。他防具は従来どおりrank×2。gearStatsとstatsが所持・装備・表示に共通適用するため、既存保存の個体書換えは不要。

公開処理は.github/workflows/pages.ymlのbuild→deployで管理する。git archive HEADでゲーム用ルートJS・CSS・HTML・favicon・.nojekyll・artを抽出し、テスト・サーバー・scripts・test-supportは除外。制作資料とoutputも公開しない。_siteのimportmap参照先が全て存在することを検査して版識別JSONを追加。configure-pages v6・upload-pages-artifact v5・deploy-pages v5を使用する。pages concurrencyで多重配信を防ぎ、失敗時も旧公開版を維持する。

Pagesの診断入力content_refはcheckoutのrefへ渡す。シェルには環境変数として渡し、非空時はdeploy-version.jsonを付加しない。OIDCの配信版はワークフローのコミット、配信内容はcheckoutしたコミットとして比較する。

Git登録と公開配信は別管理する。Git登録ではdocs・story・テスト・制作スクリプト・再生成入力を保持し、公開配信はゲーム用ファイルのみ。互換主人公のbuild-mukuro-minimal.pyはart/characters/mukuro-minimal64-v1/source/manifest.jsonと原画14枚を参照し、outputへ依存しない。output等のローカル生成物は.gitignoreで除外する。

syncPreparationTabFrameは選択タブのoffsetLeft/offsetWidthから接続開口の左右位置をCSS変数へ同期する。renderTab後およびタブ帯のResizeObserverで再計算し、拡縮と独立した場面内座標を使う。

指示行テーマはorder-row-controls内で描画し、折りたたみ本文から独立する。区切り線はsection-divider.svg、配置先輪郭はcard-drop-outline.svgを共用する。

placeCardのパレット由来スキル配置時に、移動先以外の行のeffect重複を検査する。canPlaceCardも同じ判定を共有する。カード一覧は配置済みスキルを明示的にdisabledとし、カード交換は既存の原子的処理を維持する。

一覧の状態札はalreadyPlacedを用いて配置中と配置不可を区別する。無効カード全体へopacity/filterを掛けず、背景のluminosity合成と状態札以外の減光を分離する。

augmentGrowthTextはAUGMENT_GROWTHから4段階の全パラメータを取得し、augmentStrengthに成長一覧を付加する。割合キーと会心率のstep/capは百分率へ変換する。



カード報酬の種類コンテナは未選択時だけ表示し、候補の説明段落に依存しない。

HUDの成長値は改行ごとにaugment-growth-lineを生成し、nowrapで本文から分離する。カード灰色化は透明な疑似要素上の画像だけに適用する。



またはカードは元の金縁画像を保持し、同じ座標の内側疑似要素だけをクリップして緑化する。

card-editorのfoldSummaryは常時描画し、開閉ではorder-fold-bodyだけを切り替える。旧tray-captionを生成しない。カード配置状態札はpalette-entryのdata-placement-statusと疑似要素に置き、カード画像のgrayscale/opacityから独立する。またはの内側レイヤーは旧マスクを明示解除する。

ui-settingsのtutorialEnabledを読込・保存・初期値へ追加し、maybeTutorial/startTutorialとオーグメント案内を同じ設定で制御する。resetJourneyTutorialsは完了状態だけをリセットし、表示設定を保持する。報酬リロールはchest-reroll-actionsへ移動し、横画面でもグリッド最下段全幅の中央へ配置する。

主外枠は採用済みwindow.pngで全辺・角を維持し、選択タブ直下の内幅だけをマスクする。選択タブも同じ画像と10pxのborder-imageで描画し、外枠再描画用のSVGは生成しない。通常の暗色ボタンはgray-button-faceの複数背景で4つの角・4辺・内面を独立描画し、border-imageを無効にする。

syncPreparationTabFrameの接続マスクは左＋3px・幅−6px。タブ擬似要素の下端は−2px。暗色ボタンはborder-image分割の倍率依存を避ける。

暗色ボタンはbutton-corner-rising/falling.svgの7px固定角とCSSの1px辺を独立背景として描画し、透明borderによる既存寸法は保持する。section-divider.svgは単一の水平パスだけを持つ。

古金共通素材の配信生成対象はPNGとSVGとし、暗色ボタン・区切り線もGOLD_ARTとgold-assetsの内容ハッシュ付きURLを経由する。CSSから未版管理のSVG直指定を行わない。

## 表示素材の共通バリア

screen-assets.jsはデコード・映像準備・30秒期限・先読み・キャッシュとscreen-asset-loadingを提供する。installScreenAssetGuardはMutationObserverを1バッチへまとめ、実表示されるimg/videoを監視。複数の準備要求が重なった時は参照カウントで待機を保ち、全要求完了後に次の描画フレームで解除する。失敗は同じモーダルの再試行で処理する。従来のループのdialog[open]判定により探索ターン・字幕を停止する。開始前動画とending-title-transitionはprepareScreenAssetsを明示awaitし、素材準備前にタイマーを登録しない。

floor-info-view.jsのfloorInfoMarkupで準備とClearの次フロア情報を共通描画する。preparationFloorInfoのfloor引数で次階を指定し、状態を変更しない。報酬のテーマはスキルだけ描画し、指示行ではempty指定により空の銘板を維持する。スキル名ポップアップとアトラスは2800msで、探索ターン速度は変えない。

図鑑のオーグメント詳細はaugment-view.jsのaugmentCardを共用し、augment-inner-clipで黒い背景をフレーム内側へ切り抜く。フレーム・本文・背景の重なりを個別に制御し、紙面は透明な外周越しに見える。

図鑑一覧は画面高550pxを境に10件／6件へ切り替え、codexBookViewとcodexPageの既定は10件とする。開閉はcodex-opening.jsのCanvasへ投影し、各2000ms。動きを減らす設定では描画の終点へ即時移動する。tweenの中断時は待機Promiseも解決し、開閉やページめくりを中断しても次の表示に待機が残らない。再表示後に届いた古いcloseイベントはdialog.openで判別して無視し、新しい紙面を消さない。

codex-case-layout.jsが一枚外装の切り出し座標、codex-case-model.jsが薄い板厚5・標準紙束56・連続した背・一定長542の紙面を登録座標で定義する。codex-case-textures.jsは元の外装を等倍率で準備し、codex-depth-renderer.jsのWebGL2深度判定で遮蔽する。外装のUVは表表紙端844→背844..744→裏表紙端744、上下16..976を連続させる。内部の半透明画素も不透明な革・紙として深度を書き、外周だけ切り抜く。紙の角と上下端を丸め、露出時の紙束内端を綴じ線x=600へ合わせる。codex-opening.jsは1400×1300の面を1200×1200の表示Canvasへ写し、本体上200pxまでを使う。舞台は1000高の表示領域内で上170pxを基準に置き、紙の持ち上がりと端末全体を等倍率で収める。静止背景も同じ全開面から生成する。開閉中はDOM本文を隠し、完了後に目次・詳細を表示する。WebGL2の初期化失敗・喪失時は別の2D Canvasで同じ素材の静止面を作り、開閉を省略する。画面高550px未満は表示倍率に応じて本文相当12pxを保ち、一覧6行と補助札の省略で見切れを防ぐ。演出状態は保存しない。

ボス固有技はgame-engine.jsの実発動分岐でonSkillEffectへboss-b20／boss-b10／boss-b1のenemyイベントと骸の対象座標を渡す。game stateへ演出情報を保存せず、追加乱数も消費しない。boss-skills-v1/format.jsonの3行登録をupdate-assets.jsで既存SKILL_EFFECT_FORMATへ統合し、既存の読込ゲート・enqueueSkillEffects・drawSkillEffectsで描画する。アトラス下3行は互換用の透明領域。

boss-techniques.jsが2周目以降の構え・遅延発動・空振り・回復中断を本編と予測で共用する。bossCastはstartedAt／releaseAt／origin／targetを保存し、開始でbossSkillUsedを立てる。継続中は敵の行動周期に依存せず各floor stepsで処理し、通常攻撃・移動を省く。validateSaveで登録技・正しい待機長・床座標・開始steps・使用済みフラグを検査する。ログのboss-warning／boss-skill／boss-cancel分類からfield-messagesが通知を作り、通常のダメージ由来通知との重複を避ける。boss-techniques-view.jsは見えているボスと床に限って予告を描き、照明の後へ置いて視認性を保つ。空振りFXはground参照を持ち、架空の命中やダメージを追加しない。スキル・罠・頭上名はheroClock、通知はheld付き実時間3200msで進め、speedを掛けない。

## 効果音の接続
GameSfxがハッシュ付きWAVを起動時にfetch・AudioContext.decodeAudioDataで準備する。playは設定・検証・可視状態を確認し、100msの同音抑制と6ボイスの優先度制御を行う。1音ごとのBufferSource/Gainを使い、endedで切断。停止時はepochを進め、resume待ちの古い再生も無効にする。UIは共通操作音と成功イベントを分け、codex-book・tactics-ui・card-editorは任意onSoundコールバックを受ける。判定・乱数・保存処理には接続しない。詳しい対応とゲインはSPECとart/sfx/lumina-v1/README.md。

## Godot制作経路

Godotソースはgodot/で管理し、scripts/godot.mjsがdoctor・公式ツールチェーン取得・素材同期・エディター起動・ヘッドレステスト・Web出力を提供する。Godot 4.7.2の公式アーカイブはconfig/toolchain.jsonのSHA256で検証し、tools/godotへローカル配置する。素材原本はart/、同期先godot/assets/と.godotキャッシュは管理外。出力はoutput/godot-web/。scripts/godot-server.mjsが既存版と/godot/を同時配信する。mainのPagesワークフローは同じコミットからGodotを検査・書き出し、既存版と一緒に公開する。PRにも同じGodot検査を設ける。単一スレッド用テンプレートを明示指定し、SharedArrayBufferとCOOP/COEPに依存しない。詳しい操作はgodot/README.md。GodotとJSの保存・ゲーム実行系は分離する。

GodotのFeedbackButtonはノードに結び付いたTweenでself_modulateを変更し、再入力時に前のTweenを停止する。Theme内でボタン面のテクスチャを共有する。card_view.gdとtray_view.gdは配置先のコールバックからcard_placement.gdのplaceをpreview=trueで実行し、複製した行で確定時と同じ検査を行う。previewではordersとmodeを書き換えない。

native/engine.gdが状態・ターン・戦闘・報酬・周回を、skills.gdが敵味方30スキルを、layout.gd／random.gdが地形と32bit乱数を担当する。native/game.gdがGodot Controlの画面を構成し、map_view.gd・card_view.gd・tray_view.gdが素材を等倍率で描く。forecast_baseline.gdは準備時と編集時の2系統に入力の深い複製と試行別統計・行別イベントを保持する。入力が一致した場合のみ先頭から再利用し、キャンセル時も完了した試行だけを残す。画面の基準リセットで両方を破棄する。予測はengineの状態を複製し、exploration_forecast.gdで各1200ターン上限、24ターンまたは8msごとにGUIフレームへ譲る。試行のseedはinput.rngState+(sample+1)*2654435761の下位32bit。カード報酬を解決し、未選択オーグメントを外す。Clearした試行だけの中央値と全試行の終了HP平均を計算する。forecast_baseline.gdがseed・floor・profile.runsをキーに準備入力の深い複製と基準結果を保持し、reset時の世代番号で非同期の旧処理を無効化する。基準結果は10／20／30試行別に保持。入力編集では現在結果だけ破棄。game.gdは未計算の基準を先に求め、入力が同一なら結果を共用し、異なる場合だけ現在を計算する。試行数・世代・phase変更は中断し、現在入力が変われば現在計算も中断する。旧ジョブ終了後に要求された試行数の再計算を予約する。旅のstate・乱数・保存へ予測を書かず、forecast_inputへ計算済み入力を保持し、refresh_forecast_displayで現在のstateと一致しない旧結果は表示しない。同関数は予測欄と開いているForecastDetailsのみ更新する。forecast_view.gdは比較表・試行数・再計算・有効行2件のページ移動・該当行へのスクロールを管理する。engine.gdのrule_check／rule_action／chest_pickupは保存外の任意Callableで、通常実行時は空。予測時もtickごとにchoose_planを1回呼ぶ。行動決定後はobserver用に下位行を検査し、下位の敵移動だけ訪問・入室記録をローカル複製で扱う。同一計画内の同じ目的地列への経路を座標配列で共有し、実行が決まった行だけ通知。forecasterは試行内の理由を集合として保持し、候補の下位行を当該ターンの実行行と照合し、試行終了時に加算する。宝箱は実pickup通知だけを数える。終了・中断時に観測Callableを解放する。UIの演出用時間とゲームstepsを分離する。game.gdのSPEEDSは設定値0／1／2／3を1／2／4／0.5倍に対応させ、既存設定を維持する。refresh_field_controlsで速度・走行・演出待ち・所持数を反映し、モーダル復帰時はresolving中の描画時計を再開する。floor_summaryは準備とClearの参照エンジンを引数で受け取る。subtitle.gdはLabel.visible_charactersで改行位置を保持する。

scripts/export-godot-reference.mjsは制作時だけ既存JSの定義・承認済み本文・比較fixtureをJSONへ書き出す。Godot実行時にはJSコードを含めず、JavaScriptBridgeはWebのverifyパラメーター取得だけに使用する。--checkで入力ハッシュと定義・比較fixtureの一致を確認する。storage.gdはGodot専用JSONの検査・一時保存・置換・復元を担う。JSセーブを暗黙変換しない。

Godotの検査は旧スモークに加え地形15件・初期3件・188ターンの比較、HP条件・ボス対処、57スキル発動、30オーグメント基本動作、強化能力による50階の進行、保存再開・画面操作を含む。通常能力の参照はexport-godot-journey.mjsが既存の監査方針から合法な装備・購入・指示・報酬・ターン操作を記録し、journey.gdが同じ操作をnativeエンジンへ適用して10,319操作を比較する。参照stateのHP・所持品・能力・乱数をnativeへ注入しない。gzipは展開後JSONで比較し、Windows／Linuxの圧縮差を許容する。通常難易度の全シード一致保証と演出の移植完了は別の完成条件。詳細はgodot/MIGRATION_STATUS.md。

Godotのtab_button.gdは主枠と同じStyleBoxを上辺・左右辺へ描き、game.gdが選択タブ下の主枠上辺のみをシェーダーで開く。book_screen.gdが目次・一覧10行・詳細・固定フッターを構成する。book_motion.gdは制作時に既存case-modelから出力した121姿勢をArrayMesh／SubViewport3Dへ等倍率投影し、固定した裏表紙と連続した背を深度判定して2秒で開閉する。page_turn.gdは7姿勢の既存Bézier輪郭と細い裏面を383.334msで描き、逆送りは左右反転する。augment_view.gdはフレーム・個別画像と内側の黒面を分離描画する。HP/EXPは共有hp枠を端固定で反復する。card_view.gdはカードの描画寸法から子の入力欄を配置し、game.gdのinline_conditionがHP対象・候補選択・Enter入力をルール複製へ反映する。専用編集ダイアログは使わない。固定指示の開閉と一括開閉はcollapsedの行別キーで管理し、ゲーム判定を変更しない。

Godotのextension_view.gdは選択したkind:idをTreeItemへ保持し、purchase_infoで現在の価格・段階・購入不可理由を読み取る。選択と詳細更新はstateへ書かず、buy_selectedだけが既存upgrade／extensionを呼ぶ。exchangeは消費せず選択ダイアログへ接続。成功後の旧ノードはpurchase_pendingで再実行を防ぎ、購入成功時だけ準備画面と予測表示を更新する。selection_treeは拡張と装備の古金色・選択枠・列・ツールチップ・キー操作の共通構成。extensions_ui.gdは選択だけの状態不変、Enterのフォーカス、価格、禁止条件、消耗品と再抽選、古い入力を実ノード検査する。武器／防具・表示順・選択を扱う。TreeItemのmetadataに元のinventory添字を保持し、並べ替えは添字配列だけを変える。選択で比較を更新し、Enter・ダブルクリック・装備ボタンは同じequip_selectedを通す。read_onlyと現在のphaseを実行直前に検査し、装備成功時だけequipment_changedを発行する。探索中の状態確認はread_onlyで作り、装備・強い装備への更新で準備へ移動させない。既存Luminaのui-focus／ui-confirmを共通soundへ接続する。equipment_ui.gdでキー入力・元添字・呪い・空一覧・閲覧・休止復帰を検査する。複製したルールへ原子的に適用し、所有・行容量・同一スキルの重複を検査する。card_return.gdはリスト側の返却先。character_view.gdは骸／倅の寸法・接地・800ms足踏み・方向別踏込を共有し、map_view.gdが休止に追従する演出時計と継続するidle時計を分離する。モーダルはゲームとFXを止め、閉じると以前の走行状態を復元する。orders_dialogは閲覧専用のlive_order_rowを使い、CardView・TrayViewを再利用する。カードのマウス入力・ドラッグ・ドロップと土台の行移動を無効にし、入力欄は作らない。HP対象と値は静止した文字へ変換する。開閉は既存の土台のvisibleだけを変え、stateと準備用collapsedへ書かない。live_theme_plaqueは準備と閲覧で共用する。live_orders.gdで両周回の固定指示・最大6枚の幅・状態不変と休止復帰を検査する。

scripts/export-godot-codex.mjsが紙面・開閉・ページめくり・BGM登録・配置と主人公の比較fixtureを生成する。convert-godot-media.mjsは採用MP4から無音Theoraを、export-godot-burn.mjsは元映像から燃焼開始マップを生成する。変換原本と派生物のSHA256を検査し、CIでFFmpegによる再変換は不要。図鑑座標のgzipはNode／zlibの違いで圧縮バイト列が異なるため、メタデータと展開後の座標JSONを比較する。end_transition.gdは旧タイトルへ燃焼マップを適用し、同じ時系列で倅タイトルを表示する。実行時はJSON・素材とGDScriptだけを使う。

map_presentation.gdが既存JSと同じターン間隔・移動補間・カメラ倍率・敵の踏込・部屋単位オートマップを計算する。presentation.gdは3画面寸法と倍率・霧・両主人公・移動と転移・攻撃姿勢・部屋情報を参照JSONと比較する。描画専用データはゲーム状態と保存へ含めず、pause_effectsの時計で停止する。


Godotのmap_view.gdは地形と身体を描き、exploration_light.gdshaderの暖色screen合成・5段階暗転、forgetting_mist.gdshaderの32×24固定ノイズを重ねる。map_overlay.gdを前景として分離し、FX・ラベル・数値を照明の外へ置く。atmosphere.gdが明るさ・ノイズ・敵待機、map_presentation.gdがダメージの時刻と重なりを計算する。参照JSONとpresentation.gdで既存JS計算を照合し、appearance.gdでレイヤー順と描画によるゲーム状態不変を検査する。verify専用の忘却の霧プレビューは通常保存へ書き込まない。


Godotの探索HUDはgame.gdがstate.memories・intent・turn・logsを参照する。export-godot-reference.mjsが既存版のthoughtTextとopeningThoughtをfield-thoughts.jsonに書き出す。短い記録のTimerは画面内のRichTextLabelに属し、透明時にも入力領域を残す。休止枠はモーダルとは別に管理し、手動ターンの演出待ち中は非表示。

GodotのWindowは1920×1080、viewport・keep・scale 1。NativeGameの1440×810のControlを4/3倍し、描画後に表示領域へ等比拡縮する。配置検査にはグローバル矩形を使う。end_transition.gdのSubViewportは1920×1080で、ロゴの座標とサイズを元の16:9設計の1.5倍で配置する。

Godotのdisplay_guard.gdは独立したCanvasLayerでタッチ端末の縦横を監視する。縦向き案内中だけWindow.content_scale_sizeを実画面に合わせ、終了時に元の基準寸法へ戻す。game.gdの自動／手動tickとmap_viewの演出時計をguardで止め、runningとoverlay自体は変更しない。タッチメニューと右クリックはtoggle_condition_joinを共用し、カード返却は既存Placement.removeを通す。検証時のみ?verify=1&touch=1でタッチ導線を再現可能。touch.gdは切替・返却・行操作・回転前後の進行／ダイアログ維持を実ノードで検査する。


Godotのcombat_feedback.gdは表示専用のtime／actor_time／hold_untilと、接触前後のイベント・敵個体の参照を保持する。game.gdはtick前の敵配列を浅く保持し、tick後のダメージをmap_view.receive_damageへ渡す。罠の表示イベントも受け取り、接触で数値と既存の被弾音を発行する。map_viewはactor_timeで移動／攻撃、timeで数値／FX、独立した待機時計で休止中の足踏みを進める。削除済みの敵はゲーム状態へ戻さず表示参照だけを残す。白アトラスは元アルファから一度生成してキャッシュする。export-godot-combat.mjsの既存JS参照とcombat.gdで16ケースを比較し、combat_map.gdで両主人公の接触・休止・透過・撃破保持を実ノード検査する。?verify=1&combat=1は無音・通常保存から隔離した戦闘表示の検証画面で、通常攻撃／主人公被弾／ボス撃破、骸／倅、1/60秒送り・接触位置・再生停止を切り替える。


effect_presentation.gdが既存skill-effects.js・trap-effects.js・boss-techniques-view.jsの表示計算を担う。skills.gdはキャスト前の地点・発生済みダメージの開始位置を保持し、終了時に実際の対象を重複なく列挙する。engine.gdは転移罠の開始／到着地点とボス技の命中対象／空振り床を表示イベントへ渡す。追加メタデータはengine.eventsだけへ載せ、state・保存・乱数を変更しない。game.gdはtick前の敵個体と座標を保持し、map_viewは生存中の身体中心または記録地点へ解決する。描画コマと不透明度は素材登録から取得する。export-godot-effects.mjsの既存JS描画参照をeffects.gdへ渡し、effect_map.gdで72通りの画面生成と4倍速・休止・消滅・状態不変を検査する。?verify=1&effects=1は通常保存から隔離した無音の演出検証画面。

Godot版のgame.gdはUIの拡大率に合わせてViewportのoversampling_overrideを設定し、1440×810の論理配置を維持して1920×1080向けに文字を描画する。map_view.gdは演出時計と表示対象の座標をcombat_accents.gdへ渡す。火花や技の光はCanvasItemに直接描き、戦闘乱数を消費しない。

Godotのfield_notice.gdは素材コマと独立した3.2秒の通知FIFOを保持する。map_viewは発動ごとに1件だけ追加し、複数命中の重複通知を作らない。game.gdは同ターンのボス通知ログを古い順で渡し、通常tickはFXや通知の有無で待機しない。手動送りと画面遷移だけeffects_remainingで演出完了を待ち、画面を離れた待機処理が次の画面のresolvingを変更しない。骸の通常罠は移動完了から再生し、敵と転移は即時開始する。tempo.gdで両主人公・3速度の連続発動とエンジン状態不変、通知・休止・手動連打・Clearを検査する。verifyの仮マップは旅単位のpresentation_previewで自動／手動保存から除外し、画面遷移後も隔離する。タイトル・新規の旅・JSON読み込みで通常の検証保存へ戻す。


Godotのstorage.gdは現行ブラウザ版v16の生stateとmukuro-godot/1の両方を受け付ける。JSON解析後にsave_guard.gdで深さ・節点数・安全な数値、型・候補・持続効果・敵操作・構え・引継ぎを事前検査し、既存の定義／座標／指示検査へ渡す。ブラウザ版の省略可能な拡張とskillUsesを補い、敵control.stateをcontrol.themeStateへ変換する。既存版のlocalStorageは参照しない。game.gdは確認画面を経てapply_importを呼び、filename.before-importへ現在の旅を退避、原子的な保存成功後だけengine.stateを交換する。復元時は退避を保持する。verifyは別ファイルで、仮プレビューの旅を退避対象にしない。支払済みexchangeOfferはresume_screenから候補を再表示する。export-godot-save-import.mjsは制作時のみの現行JS参照で、460の正規保存地点をsave_import.gdへ渡し、保存地点と次操作、失敗時不変・退避復元を検査する。save_import_ui.gdは実ノードで確認・キャンセル・休止再開・復元を検査する。

game.gdのshow_storyは進行案内LabelをBOTTOM_WIDEへ固定し、上下offsetと中央揃え・折返しOFFを明示する。appearance.gdで案内の全幅・1行・画面内の下端を確認する。

Godotのbuffは敵のcontrol/themeStateをgetで参照し、読み取りで状態を生成しない。theme(actor)は操作状態を生成するとき訪問配列と各回数・フラグを揃える。remember_controlledを指示実行の前後に呼び、tickは操作中の敵の無傷ターンを更新し、mitigateで実被害があればリセットする。skills.gdのtreasure_routeは発動可否と実行で共用し、見える敵を遮蔽床として品物の登録順に経路探索する。export-godot-boundaries.mjsが既存JSを制作時に実行し、973の合成スキルターンと6,510のオーグメント能力計算、複合効果・撃破・増援の957ターンをboundaries.gdで比較する。合成データは難易度・勝率検証から分離する。save_import.gdは移行した旅の次操作後にも保存検証を行い、以前の部分controlの補完を検査する。

Godotのreward_view.gdが報酬画面を組み立てる。候補はGridContainer（3列）をScrollContainerへ置き、所持オーグメントは別のScrollContainer、リロールと所持スキル開閉はスクロール外へ配置する。枠高さは画面内の利用可能高を上限とし、説明による候補の最小高とフォーカス時のensure_control_visibleを使用する。既存offerの同一性と確定済みフラグで古い入力を拒否する。reward_skills_openはUI状態で保存しない。RichTextLabelの説明だけはポインター操作を保持し、絵は候補ボタンへ入力を通す。book_screen.gdは出現場所の名称解決、テーマの定義順と元の添字による安定ソート、所有／発見状態を表示する。augment_view.gdのstatusは枠内下部に配置する。rewards_ui.gdとcodex_details.gdで多候補・多所有・重複入力・表示状態不変を検査する。
