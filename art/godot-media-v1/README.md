# Godot用映像

採用済みMP4原本をGodot標準のVideoStreamTheoraで再生するための派生素材。内容・長さ・縦横比は維持し、1280px幅・30fpsへ変換。原本の音声追加や新しい効果音制作は行わない。タイトル用は黒背景の加算エフェクトを静止背景・ロゴへ重ね、開始映像は画面全体で再生する。

再生成：node scripts/convert-godot-media.mjs --bin <ffmpeg>
検査：node scripts/convert-godot-media.mjs --check

原本・出力SHA256と変換引数はmanifest.json。原本の権利・制作情報を引き継ぐ。変換ツールはFFmpeg公式ダウンロード案内 https://ffmpeg.org/download.html に掲載されたGyanビルドを使用。ツール本体は配信・Git管理しない。
