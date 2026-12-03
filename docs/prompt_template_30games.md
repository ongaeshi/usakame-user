# Usakame 30本連続制作・再現用マスタープロンプト & 運用ガイド

今回の30本連続制作で培った「途中で止まらず、品質と検証を両立して全30本を完走するためのノウハウ」を反映した、次回以降そのまま流用できるテンプレートです。

---

## 1. 事前準備チェックリスト（制作開始前）

1. **`ROADMAP.md` を用意する**:
   - No.01〜30 の表（`Status` 列 `[ ]`、`File`、`タイトル & コンセプト`、`解像度`、`流用・設計メモ`）を作成する。
2. **`.gitignore` に `tmp/` を入れておく**:
   - 確認用の一時ファイル（`tmp/preview.png` 等）を毎回削除しなくて済むようにする。
3. **検証スクリプト `scripts/verify_game.ps1` を配置する**:
   - 禁止APIチェック + スプライト寸法チェック + `uk check`（通常60F + `-g` 480Fガチャ連打テスト）を1コマンドで回せる状態にしておく。
4. **権限（Auto-Approve）のコツ**:
   - サンドボックス外で実行する必要があるコマンド（環境によっては `git add` / `git commit` 等）は、`a; b` のように `;` で繋げず **単独コマンド** で実行させることで、一度「常に許可」すれば以降の全ゲームで停止せず自動進行できる。

---

## 2. 次回そのまま使える `/goal` プロンプトテンプレート

以下をコピーし、必要に応じてカテゴリや制約を調整してチャットに投入してください。

```markdown
/goal このリポジトリの `ROADMAP.md` に記載された未着手ゲーム（`[ ]`）を順番に、全30本すべて完成するまで連続で制作・検証・コミットしてください。

## 事前確認
作業開始前に `AGENTS.md`、`ROADMAP.md`、`docs/api.md`、`docs/mrubyedge_api.md`、`.agents/skills/usakame-sprite/SKILL.md` を確認し、参考・流用元として `refs/` のファイルを活用してください。

## 各ゲームの制作ルール
1. **品質目標（どちらか必須、理想は両方）**:
   - 目標1: ユーザーが実際に少なくとも5分は夢中で遊べ、繰り返しても楽しいゲーム性（手触り・成長/スコア・リプレイ性）
   - 目標2: SNS などでシェアして喜ばれそうな見た目（カスタムパレット高品質ドット絵・BG演出・パーティクル・無音でも気持ちいいヒットストップ/シェイク/フラッシュ）
2. **絶対制約**:
   - **1ファイル完結**（`games/XX_<name>.rb`、外部画像不使用）
   - **基本API + `bg()` + スプライト + キーボード/マウス入力のみ**を使用
   - **タイルマップ（`map`, `mget`, `mset`, `mdel`, `@MAP`）とサウンド（`sfx`, `music`, `play`, `tone`, `@SFX`）は一切使用しない**
   - **mrubyedge 鉄則**:
     - 未実装メソッド（`sample`, `shuffle`, `reverse`, `delete`, `key?`, `include?` on Hash, `fetch`, `dig`, `gsub`, `sub`, `even?`, `odd?`, `upto`, `downto`, `index`, `fill`, `map`）を使わない
     - `Float` から `Integer` リテラルを引かない（必ず `y - 10.0` のように `.0` を付ける）
     - `.each` ループ中に同じ配列へ `<<` しない（一時配列に溜めてループ後に追加する）
     - `attr_accessor` は1行6シンボル以下、ハッシュ引数は明示的 `({ ... })`、クラス継承/`super` 不使用
3. **1本完成ごとの必須検証＆自動コミット（許可待ちせず自動進行）**:
   - `pwsh -NoProfile -File scripts/verify_game.ps1 games/<file>.rb` を実行し、終了コード 0 を確認する
   - `uk run games/<file>.rb -s tmp/preview.png -f 60`（タイトル確認用、削除不要で毎回上書き）と `uk run games/<file>.rb -s images/<file>.png -f 180 -g`（ギャラリー保存用）でスクリーンショットを撮影し、`read_file` で目視確認する
   - `ROADMAP.md` の該当行を `[x]` に更新し、簡潔な実装メモを追記する
   - `git add` と `git commit` は連結せず**別々の単独コマンド**で実行し、1本ごとに即コミットして休まず次の未着手ゲームへ進む

## 完了条件
- `ROADMAP.md` の 01〜30 がすべて `[x]` になり、全30本と `images/` スクリーンショットが検証済みかつ1本ごとにコミットされていること
- `git status` がクリーンであること
```

---

## 3. 連続制作を高速化するパイプラインのコツ
- **並列オーバーラップ**: 「ゲームNの `verify_game.ps1` ＋スクショ撮影（バックグラウンド実行）」を走らせている間に、「ゲームN+1の設計と `write_file`」を進めることで、待ち時間ゼロで30本を駆け抜けられます。
- **タイトル＆プレイ中チェックの徹底**: タイトル画面（`-f 60`）と実プレイ画面（`-f 180 -g`）の2枚を見ることで、「タイトルでの文字はみ出し」と「プレイ中のHUD被り・背景サイズ不整合」を確実に潰せます。

---

## 4. Phase 2 (31–40) 実行用 `/goal` プロンプトテンプレート

Phase 2（および今後の Phase N）を新規セッションで実行する際は、以下をコピーして投入してください（Phase 3 以降は Phase 番号・連番範囲・フィードバックファイル名のみ書き換えて流用できます）。

```markdown
/goal このリポジトリの `ROADMAP.md` にある `Phase2 (31-40) 2026-11-24` の未着手ゲーム（`[ ]`）を順番に、全10本（No.31〜40）すべて完成するまで連続で制作・検証・コミットし、最後にショーケース追記と Phase 2 フィードバック整理まで完了させてください。

## 事前確認
作業開始前に `AGENTS.md`、`ROADMAP.md`、`docs/api.md`、`docs/mrubyedge_api.md`、`docs/engine_feedback.md`、`.agents/skills/usakame-sprite/SKILL.md` を確認してください。
また、続編DXタイトル（34, 36, 40）を制作する際は対応する前作（05, 10, 26）を参照し、新APIによって見た目と遊び心地が劇的に進化したことがユーザーから一目で分かる仕上がりにしてください。

## Phase 2 の重視ポイント（新APIの積極活用）
`docs/engine_feedback.md` の対応で追加・改善された以下の機能を、各ゲームの核となる演出・ゲーム性に積極的に組み込んでください：
- **`alpha` 半透明描画**: 図形・テキスト・スプライト（`spr` / `spr_ext` / `spr_clip` / `blt`）の残像、ゴースト、フェード、ガラス混色、視界表現
- **`blend(:normal / :add / :mul)`**: `:add` によるレーザー・花火・ネオン・魔法の加算発光、`:mul` による深海・暗闇・影の表現（描画後は必ず `blend(:normal)` に戻す）
- **太線・連続線・塗りつぶし多角形**: `line(..., width:)`、`polyline`、`trifill`、`quadfill`、`polygonfill` による3Dポリゴン描画、滑らかな路面、視界コーン、軌跡スラッシュ、ステンドグラス表現
- **高解像度 `bg()` 自動スケーリング**: `320x240` / `480x270` / `640x480` 解像度での `bg()` 自動フィット（`fit: :auto` / `:screen` 等）とワイド・高精細UIの活用

## 各ゲームの制作ルール
1. **品質目標（どちらか必須、理想は両方）**:
   - 目標1: ユーザーが実際に少なくとも5分は夢中で遊べ、繰り返しても楽しいゲーム性（手触り・成長/スコア・リプレイ性）
   - 目標2: SNS などでシェアして喜ばれそうな見た目（新APIの光/半透明/多角形演出・カスタムパレット高品質ドット絵・無音でも気持ちいいヒットストップ/シェイク/フラッシュ）
2. **絶対制約**:
   - **1ファイル完結**（`games/XX_<name>.rb`、外部画像不使用）
   - **基本API + `bg()` + スプライト + キーボード/マウス入力のみ**を使用
   - **タイルマップ（`map`, `mget`, `mset`, `mdel`, `mclear`, `@MAP`）とサウンド（`sfx`, `music`, `play`, `tone`, `@SFX`, `@MUSIC`）は一切使用しない**
   - **mrubyedge 鉄則**:
     - 未実装メソッド（`sample`, `shuffle`, `reverse`, `delete`, `key?`, `include?` on Hash, `fetch`, `dig`, `gsub`, `sub`, `even?`, `odd?`, `upto`, `downto`, `index`, `fill`）を使わない（`Array#map` と `Float - Integer` は対応済みだが、引き続き安全側に書く）
     - `.each` ループ中に同じ配列へ `<<` しない（一時配列に溜めてループ後に追加する）
     - `attr_accessor` / `attr_reader` は1行6シンボル以下、Ruby側メソッドへのハッシュ引数は明示的 `({ ... })`、クラス継承/`super` 不使用
     - `camera()`・`clip()`・`blend(:normal)` は HUD 描画前に必ずリセットする
3. **1本完成ごとの必須検証＆自動コミット（許可待ちせず自動進行）**:
   - `pwsh -NoProfile -File scripts/verify_game.ps1 games/<file>.rb` を実行し、終了コード 0 を確認する
   - `uk run games/<file>.rb -s tmp/preview.png -f 60`（タイトル確認用）と `uk run games/<file>.rb -s images/<file>.png -f 180 -g`（ギャラリー保存用）でスクリーンショットを撮影し、`read_file` で目視確認する（UI被り・文字切れ・スプライト崩れ・ブレンド戻し忘れがあれば修正して再検証）
   - `ROADMAP.md` の該当行を `[x]` に更新し、簡潔な実装メモを追記する
   - `git add` と `git commit` は連結せず**別々の単独コマンド**で実行し、1本ごとに即コミット（`feat(games): add <file> - <Title>`）して休まず次の未着手ゲームへ進む

## 全10本完了後の仕上げタスク
1. **`docs/games_showcase.md` の更新**:
   - 末尾に `## Phase2 (31-40) 2026-11-24` 見出しを追加し、No.31〜40 の全10本について画像リンク（`../images/<file>.png`）、おすすめポイント、新API活用の工夫点を追記する。
2. **`docs/engine_feedback_phase2.md` の新規作成**:
   - Phase 2（31〜40）の制作を通して判明した、新API（`alpha` / `blend` / `polygonfill` / 太線 / 高解像度 `bg()` 等）の使用感・良かった点・新たに踏んだ制約や改善要望を `docs/engine_feedback.md` と同等の構成でまとめる。
3. **仕上げのコミット**:
   - `docs/games_showcase.md` と `docs/engine_feedback_phase2.md` をコミットする（`git add` と `git commit` は単独コマンドで実行）。

## 完了条件
- `ROADMAP.md` の `Phase2 (31-40)`（No.31〜40）がすべて `[x]` になり、全10本と `images/31_*.png`〜`images/40_*.png` が検証済みかつ1本ごとにコミットされていること
- `docs/games_showcase.md` に `Phase2 (31-40)` が追記され、`docs/engine_feedback_phase2.md` が作成・コミットされていること
- `git status` がクリーンであること
```

---

## 5. Phase 3 (41–50) 実行用 `/goal` プロンプトテンプレート

新規セッションを開き、以下のブロックをそのままコピー＆ペーストして送信してください。

```markdown
/goal このリポジトリの `ROADMAP.md` にある `Phase3 (41-50) 2026-11-26` の未着手ゲーム（`[ ]`）を順番に、全10本（No.41〜50）すべて完成するまで連続で制作・検証・コミットし、最後にショーケース追記と Phase 3 フィードバック作成まで完了させてください。

## 事前確認
作業開始前に `AGENTS.md`、`ROADMAP.md`、`docs/api.md`、`docs/mrubyedge_api.md`、`docs/engine_feedback_phase2.md`、`.agents/skills/usakame-sprite/SKILL.md` を確認してください。
また、続編DXタイトル（46, 48）を制作する際は対応する前作（`games/22_falling_sand_lab.rb`, `games/18_fishing_twilight.rb`）を参照し、新APIによって見た目・遊び心地・やり込み性が劇的に進化したことがユーザーから一目で分かる仕上がりにしてください。

## Phase 3 の重視ポイント（新APIの積極活用）
`docs/engine_feedback_phase2.md` の対応で追加・改善された以下の機能を、`ROADMAP.md` の設計メモに沿って各ゲームの核となる遊び・演出に組み込んでください：
- **永続セーブデータ API**: `config(save_id: "...", save_salt: "...")` を必ず設定（`uk save-init` 相当の固有ID＋ソルト）し、`save_set` / `save_get` / `save_has?` / `save_clear` でハイスコア・クリア状況・図鑑・恒久強化・工場/作品データ（`Array` / `Hash`）を永続保存する
- **オフスクリーン `:gpu` サーフェス ＆ `blend(:erase)`**: `create_surface(w, h, :gpu)`、`render_to`、`cls(nil)` / `cls(col, alpha)`、`blend(:erase)`、`draw_surface` による白飛びしない複数光源2Dライトマップや、配列肥大なしで戦場・コートに残る永続デカール表現
- **`:pixel` サーフェス ＆ 破壊可能地形クエリ API**: `create_surface(w, h, :pixel)` と `pget` / `surface_pget` / `surface_pset` / `surface_swap` / `surface_solid?` / `surface_circle_solid?` / `surface_raycast` / `surface_count` によるクレーター破壊地形、高速落ち砂反応、インク塗り面積のリアルタイム集計
- **テキスト計測・整列・装飾**: `text_width` / `text_height` および位置引数 `print_text(text, x, y, col, size, alpha, align, outline, shadow)`（`:center` / `:right` 整列、4近傍 `outline` フチ取り、`shadow` 影文字、解像度非依存デフォルト `8`px）による視認性の高いUI
- **入力の拡充**: `btn(id, player)` / `btnp(id, player)`（1P＋CPUモードを基本としつつ `player = 1` の2Pキーボード `IJKL+U/O`・ゲームパッド対戦/協力にも対応）、`gamepad_count`、`mouse_wheel`、`show_cursor(false)`

## 各ゲームの制作ルール
1. **品質目標（どちらか必須、理想は両方）**:
   - 目標1: ユーザーが実際に少なくとも5分は夢中で遊べ、セーブ機能も含めて繰り返し遊んで楽しいゲーム性
   - 目標2: SNS などでシェアして喜ばれそうな見た目（ライトマップ・破壊地形・永続デカール・カスタムパレット高品質ドット絵・気持ちいいヒットストップ/シェイク/フラッシュ）
2. **パラメータのハッシュテーブル管理（Phase 3 必須設計ルール）**:
   - ゲームバランス調整値（速度・重力・クールタイム・制限時間・UI寸法等）やエンティティ仕様（武器・敵・設備・元素・魚・ボス等）は、定数（`FOO = 1`）や `initialize` 内のマジックナンバーに散らさず、**スクリプト冒頭の浅いハッシュテーブル（`$cfg = { ... }`、`$weapons = { ... }` 等、1〜2階層）に集約**すること（`uk run` のライブ・ホットリロードで保存即反映できるようにするため）。
   - mrubyedge では `Hash#dig` / `fetch` / `key?` が未実装のため使わないこと（`has_key?` と浅い階層を使う）。
   - 毎フレーム数千回回る最内側 `while` ループ（落ち砂や大量パーティクル等）では、ループ直前で `grav = $cfg[:gravity]` のようにローカル変数へ1回キャッシュして検索コストを避けること。
3. **絶対制約**:
   - **1ファイル完結**（`games/XX_<name>.rb`、外部画像不使用）
   - **基本API（描画・Surface・Save・Text・入力）+ `bg()` + スプライトのみ**を使用
   - **タイルマップ（`map`, `mget`, `mset`, `mdel`, `mclear`, `@MAP`）とサウンド（`sfx`, `music`, `play`, `tone`, `@SFX`, `@MUSIC`）は一切使用しない**
   - **mrubyedge ＆ 描画API鉄則**:
     - 描画API（`line`, `rect`, `print_text` 等）はキーワード引数非対応のため、すべて**位置引数**で渡す（`bg()`・`run()`・`config()`・`draw_surface()` のみキーワード引数可）
     - 未実装メソッド（`sample`, `shuffle`, `reverse`, `delete`, `key?`, `include?`, `fetch`, `dig`, `gsub`, `sub`, `even?`, `odd?`, `upto`, `downto`, `fill`）およびブロック引数の配列展開（`each do |a, b|`）を使わない（`Array#index` は使用可）
     - `.each` ループ中に同じ配列へ `<<` しない、`attr_accessor` / `attr_reader` は1行6シンボル以下、Ruby側メソッドへのハッシュ引数は明示的 `({ ... })`、クラス継承/`super` 不使用
     - `set_target(nil)`（または `render_to` ブロック）・`camera()`・`clip()`・`blend(:normal)` は HUD 描画前に必ずリセットする
4. **1本完成ごとの必須検証＆自動コミット（許可待ちせず自動進行）**:
   - `pwsh -NoProfile -File scripts/verify_game.ps1 games/<file>.rb` を実行し、終了コード 0 を確認する
   - `uk run games/<file>.rb -s tmp/preview.png -f 60`（タイトル確認用）と `uk run games/<file>.rb -s images/<file>.png -f 180 -g`（ギャラリー保存用）でスクリーンショットを撮影し、`read_file` で目視確認する（UI被り・文字切れ・スプライト崩れ・ブレンド/ターゲット戻し忘れがあれば修正して再検証）
   - `ROADMAP.md` の該当行を `[x]` に更新し、簡潔な実装メモを追記する
   - `git add` と `git commit` は連結せず**別々の単独コマンド**で実行し、1本ごとに即コミット（`feat(games): add <file> - <Title>`）して休まず次の未着手ゲームへ進む

## 全10本完了後の仕上げタスク
1. **`docs/games_showcase.md` の更新**:
   - 末尾に `## Phase3 (41-50) 2026-11-26` 見出しを追加し、No.41〜50 の全10本について画像リンク（`../images/<file>.png`）、おすすめポイント、新API＆ハッシュ設計の工夫点を追記する。
2. **`docs/engine_feedback_phase3.md` の新規作成**:
   - Phase 3（41〜50）の制作を通して判明した、新API（`save_set`、`:gpu`/`:pixel` サーフェス、`blend(:erase)`、`text_width`/`outline`、2P/ホイール/`show_cursor`、ハッシュテーブルによるホットリロード調整等）の使用感・良かった点・新たに踏んだ制約や今後の改善要望を `docs/engine_feedback_phase2.md` と同等の構成でまとめる。
3. **仕上げのコミット**:
   - `docs/games_showcase.md` と `docs/engine_feedback_phase3.md` をコミットする（`git add` と `git commit` は単独コマンドで実行）。

## 完了条件
- `ROADMAP.md` の `Phase3 (41-50) 2026-11-26`（No.41〜50）がすべて `[x]` になり、全10本と `images/41_*.png`〜`images/50_*.png` が検証済みかつ1本ごとにコミットされていること
- `docs/games_showcase.md` に `Phase3 (41-50) 2026-11-26` が追記され、`docs/engine_feedback_phase3.md` が作成・コミットされていること
- `git status` がクリーンであること
```

---

## 6. Phase 4 (51–60) 実行用 `/goal` プロンプトテンプレート

新規セッションを開き、軽量モデル（Flash 等）を選択して以下のブロックをそのままコピー＆ペーストして送信してください。

```markdown
/goal このリポジトリの `ROADMAP.md` にある `Phase4 (51-60) 2026-11-29` の未着手ゲーム（`[ ]`）を順番に、全10本（No.51〜60）すべて完成するまで連続で制作・検証・コミットし、最後にショーケース追記と Phase 4 フィードバック作成まで完了させてください。

## 事前確認
作業開始前に `AGENTS.md`、`ROADMAP.md`、`docs/api.md`、`docs/mrubyedge_api.md`、`docs/engine_feedback_phase3.md`、`.agents/skills/usakame-sprite/SKILL.md` を確認してください。
また、続編DXタイトル（56, 59）を制作する際は対応する前作（`games/29_retro_synth_visualizer.rb`, `games/09_pinball_cyber.rb`）を参照し、サウンドや新APIによって見た目・音・遊び心地が劇的に進化したことがユーザーから一目で分かる仕上がりにしてください。

## Phase 4 の重視ポイント（Phase 3 フィードバック対応機能の積極活用）
`docs/engine_feedback_phase3.md` で新規実装・改善された以下の要素を、`ROADMAP.md` の設計メモに沿って各ゲームの核となる遊び・演出に組み込んでください：
- **サウンド ＆ チップチューン合成**:
  - `__END__` での `@MUSIC :name`（マルチトラック MML `ch0..ch3`）＋ `music(:name)` / `stop_music` による場面・ピンチ・ボス戦の動的BGM切替
  - `@SFX :name`（シンセレシピ記法 `wave:square freq:440->880 dur:0.15 env:decay vol:0.8` または MML）および内蔵プリセット（`:jump`, `:coin`, `:laser`, `:shoot`, `:explode`, `:hit`, `:powerup`, `:select`, `:confirm`, `:cancel`, `:slash`, `:splash`, `:clear`, `:gameover`, `:bell` 等）
  - 位置引数 `sfx(id, ch = -1, vol = 1.0, pitch = 1.0)` の `pitch` 引数を使ったコンボ・連鎖時の音階上昇演出
  - 周波数直接指定の `tone(freq, dur = 0.1, wave = :square, vol = 0.5, slide = 0.0)` や音量API `master_vol` / `sfx_vol` / `music_vol`
- **`draw_surface` の拡大・回転描画（`scale:` / `rot:`）**:
  - 低解像度 `:pixel` サーフェス（流体シミュレーションやミニマップ等）を `draw_surface(surf, x, y, scale: 4.0)` でくっきり高速拡大描画する、または `rot:` で回転サーフェス演出を行う
- **非対話アセット検証 CLI（`uk spr` / `uk sfx`）**:
  - ゲーム起動なしでスプライト全フレームとサウンド波形・無音/クリッピング有無を検証する
- **新入力 API 仕様と永続セーブ**:
  - 方向入力は必ずシンボル（`:left`, `:right`, `:up`, `:down`）、アクションボタンは整数 `1`（Z）・`2`（X）のみを使用する（**`btn(0)` や `btn(4)` 等の旧整数IDは `ArgumentError` になるため絶対に使わない**）
  - 2P対応ゲームでは `btn(..., 1)` / `btnp(..., 1)` を使用し、全作品で `config(save_id: "...", save_salt: "...")` ＋ `save_set` / `save_get` による永続セーブを組み込む

## 各ゲームの制作ルール
1. **品質目標（両方満たすこと）**:
   - 目標1: ユーザーが実際に少なくとも5分は夢中で遊べ、セーブ機能とサウンドの快感で繰り返し遊んで楽しいゲーム性
   - 目標2: 画面も音も華やかでシェアしたくなる完成度（カスタムパレット高品質ドット絵・`:gpu` ライトマップ/デカール・BGM＆効果音・ヒットストップ/シェイク）
2. **パラメータのハッシュテーブル管理（必須設計ルール）**:
   - バランス調整値やエンティティ仕様は定数・マジックナンバーに散らさず、**スクリプト冒頭の浅いハッシュテーブル（`$cfg = { ... }` 等、1〜2階層）に集約**すること（`uk run` ホットリロード対応）。最内側ホットループ直前のみローカル変数へキャッシュすること。
3. **絶対制約（mrubyedge ＆ API 鉄則）**:
   - **1ファイル完結**（`games/XX_<name>.rb`、外部画像・外部音源ファイル不使用）
   - 描画・サウンドAPI（`line`, `rect`, `print_text`, `sfx`, `music`, `tone` 等）はキーワード引数非対応のため、すべて**位置引数**で渡す（`bg()`・`run()`・`config()`・`draw_surface()` のみキーワード引数可）
   - mrubyedge 未実装メソッド（`sample`, `shuffle`, `reverse`, `delete`, `key?`, `include?`, `fetch`, `dig`, `gsub`, `sub`, `even?`, `odd?`, `upto`, `downto`, `fill`）およびブロック引数の配列展開（`each do |a, b|`）を使わない（`Hash#has_key?` と `Array#index` を使う）
   - `.each` ループ中に同じ配列へ `<<` しない、`attr_accessor` / `attr_reader` は1行6シンボル以下、Ruby側メソッドへのハッシュ引数は明示的 `({ ... })`、クラス継承/`super` 不使用
   - `set_target(nil)`（または `render_to` ブロック）・`camera()`・`clip()`・`blend(:normal)` は HUD 描画前に必ずリセットする
4. **1本完成ごとの必須検証＆自動コミット（許可待ちせず自動進行）**:
   - `pwsh -NoProfile -File scripts/verify_game.ps1 games/<file>.rb` を実行し、終了コード 0 を確認する
   - `uk spr games/<file>.rb -s tmp/sprites.png` と `uk sfx games/<file>.rb -s tmp/sfx.png` を実行し、スプライト崩れやサウンドの無音・クリッピング警告がないことを確認する
   - `uk run games/<file>.rb -s tmp/preview.png -f 60`（タイトル確認用）と `uk run games/<file>.rb -s images/<file>.png -f 180 -g`（ギャラリー保存用）でスクリーンショットを撮影し、`read_file` で目視確認する（UI被り・文字切れ・スプライト崩れ・ブレンド戻し忘れがあれば修正して再検証）
   - `ROADMAP.md` の該当行を `[x]` に更新し、簡潔な実装メモを追記する
   - `git add` と `git commit` は連結せず**別々の単独コマンド**で実行し、1本ごとに即コミット（`feat(games): add <file> - <Title>`）して休まず次の未着手ゲームへ進む

## 全10本完了後の仕上げタスク
1. **`docs/games_showcase.md` の更新**:
   - 末尾に `## Phase4 (51-60) 2026-11-29` 見出しを追加し、No.51〜60 の全10本について画像リンク（`../images/<file>.png`）、おすすめポイント、新機能（サウンド・`draw_surface(scale:)`・ハッシュ設計等）の工夫点を追記する。
2. **`docs/engine_feedback_phase4.md` の新規作成**:
   - Phase 4（51〜60）の制作を通して判明した、新機能（`@SFX`/`@MUSIC`/`sfx`/`music`/`tone`、`draw_surface(scale:, rot:)`、`uk spr`/`uk sfx`、新 `btn` 仕様等）の使用感・良かった点・新たに踏んだ制約や今後の改善要望を `docs/engine_feedback_phase3.md` と同等の構成でまとめる。
3. **仕上げのコミット**:
   - `docs/games_showcase.md` と `docs/engine_feedback_phase4.md` をコミットする（`git add` と `git commit` は単独コマンドで実行）。

## 完了条件
- `ROADMAP.md` の `Phase4 (51-60) 2026-11-29`（No.51〜60）がすべて `[x]` になり、全10本と `images/51_*.png`〜`images/60_*.png` が検証済みかつ1本ごとにコミットされていること
- `docs/games_showcase.md` に `Phase4 (51-60) 2026-11-29` が追記され、`docs/engine_feedback_phase4.md` が作成・コミットされていること
- `git status` がクリーンであること
```

---

## 7. Phase 5 以降用：サウンド・BGM 個性化ガイドライン

Phase 4 までの制作では、AI が無難な MML テンプレート（`L8` アルペジオ往復＋`L4` ルート/5度ベース＋単調なノイズ刻み）に陥りやすく、ゲーム間で曲が似通ったり `wave=noise` が鳴りっぱなしになる傾向がありました。
Phase 5 以降の `/goal` プロンプトを作成する際は、以下のサウンド設計ルールおよびプロンプト追記ブロックを組み込んでください。

### サウンド差別化の 6 原則
1. **テンプレート奏法の禁止**:
   - `ch0`（メロディ）での「休符なし `L8` 分散和音（アルペジオ）の上下往復」や、`ch1`（ベース）での「`L4` ルート・5度交互」を禁止し、**休符（`r`）・付点（`4.`, `8.`）・ロングトーン（`2`, `1`）**を混ぜて歌えるメロディにする。
2. **`ch0`〜`ch3` の 4 チャンネルをすべて使う**:
   - `ch3` を未使用にせず、小音量（`vol=1〜2`）のハモリ（3度上等）、合いの手（コール＆レスポンス）、対旋律などを担当させる。
3. **8 小節〜16 小節の展開（Aメロ＋Bメロ）**:
   - 短い 4 小節ループにせず、Aメロ・Bメロで音域やリズムを変化させる。テンポ（`T80` 台のスロー〜`T170` 台のハイスピード）や拍子（3拍子・シャッフル・裏打ち）も作品ごとに振る。
4. **9 種類の波形（`wave`）とスケールの使い分け**:
   - `pulse` / `tri` だけでなく、`pulse12`, `organ`, `phaser`, `sine`, `saw` を世界観に合わせて選ぶ。
   - ダイアトニック以外に、ヨナ抜き（和風・中華）、沖縄音階、フリジアン（遺跡・アラビアン）、ブルーノート（ファンキー）等のスケールを作品ごとに指定する。
5. **ノイズドラム（`wave=noise`）の鉄則（連続ノイズ防止）**:
   - `noise` 波形は音符の長さだけホワイトノイズが鳴り続けるため、**`vol=1〜2` に抑え、`16分音符＋16分休符`（`c16 r16`）や休符中心で発音を短く切る**こと。4・8小節目の末尾にはフィルインを入れる。
6. **効果音（`@SFX`）の差別化と `uk sfx` 検証**:
   - `:select` / `:confirm` / `:hit` 等の内蔵プリセット任せにせず、`@SFX :name` で上書き定義し、`wave:phaser` / `organ` / `pulse12` や `env:arp` / `vibrato` / 多段スイープ（`freq:330->660->440`）で世界観を統一する。
   - 各 `@MUSIC` は **`uk sfx <file> :<bgm> --no-play -s tmp/sfx.png` で全チャンネルの総拍数一致とピアノロール・クリッピング有無を確認**する。

### Phase 5 `/goal` プロンプト用・追記ブロック（コピペ用）

```markdown
- **サウンド・BGM の個性化ルール（必須）**:
  - **ワンパターン禁止**: `ch0` の「休符なし `L8` アルペジオ往復」および `ch1` の「`L4` ルート・5度交互」は禁止。休符（`r`）・付点（`4.`, `8.`）・ロングトーン（`2`, `1`）を織り交ぜ、8〜16小節（Aメロ＋Bメロ）で展開をつけること
  - **4チャンネル活用**: `@MUSIC` は原則 `ch0`〜`ch3` をすべて使い、`ch3` で小音量（`vol=1〜2`）のハモリや合いの手を入れること
  - **音色・スケール差別化**: ゲームの世界観ごとにテンポ（`T80`〜`T175`）・拍子・スケール（和風ペンタトニック、フリジアン、ブルーノート等）と波形（`pulse12`, `organ`, `phaser`, `sine`, `saw` 等）を変えること
  - **ノイズドラム鉄則**: `ch2` などで `wave=noise` を使う場合は `vol=1〜2` に抑え、必ず `16分音符＋16分休符`（`c r`）のように発音を短く切って連続ノイズを防ぐこと（4・8小節目にフィルインを入れる）
  - **拍数一致と SFX 上書き**: `@MUSIC` の全チャンネル（`ch0`〜`ch3`）の総拍数を完全に一致させ、`uk sfx` で確認すること。また主要効果音は内蔵プリセットのままにせず `@SFX :name` で上書きし、作品固有の音色にすること
```

---

## 8. Phase 5 (61–70) 実行用 `/goal` プロンプトテンプレート

新規セッションを開き（またはそのままチャットに）、以下のブロックをコピー＆ペーストして送信してください。

```markdown
/goal このリポジトリの `ROADMAP.md` にある `Phase5 (61-70) 2026-12-04` の未着手ゲーム（`[ ]`）を順番に、全10本（No.61〜70）すべて完成するまで連続で制作・検証・コミットし、最後にショーケース追記と Phase 5 フィードバック作成まで完了させてください。

## 事前確認
作業開始前に `AGENTS.md`、`ROADMAP.md`、`docs/api.md`、`docs/mrubyedge_api.md`、`docs/engine_feedback_phase4.md`、`.agents/skills/usakame-sprite/SKILL.md`（および大量タイル・小物生成時は `.agents/skills/usakame-sprite-fast/SKILL.md`）を確認してください。
また、続編DXタイトル（63, 67）を制作する際は対応する前作（`games/13_sliding_knight.rb`, `games/07_tank_ricochet.rb`）および高品質リファレンス（`games/01_grapple_ascent_ver2.rb`, `games/52_echo_cavern_ver2.rb`）を参照し、タイルマップ・個性化4chサウンド・新APIによって見た目・音・レベルデザイン・遊び心地が劇的に進化したことが一目で分かる仕上がりにしてください。

## Phase 5 の重視ポイント（タイルマップ解禁 ＆ サウンド個性化 ＆ Phase 4 フィードバック対応）
`docs/engine_feedback_phase4.md` で整備された機能とタイルマップ解禁を活かし、`ROADMAP.md` の設計メモに沿って各ゲームの核となる遊び・演出に組み込んでください：
- **タイルマップ ＆ オブジェクト配置の解禁（`@MAP` / `@OBJECTS` / `map_*` API）**:
  - `__END__` での名前付き複数マップ `@MAP :stage1` / `@MAP :bg_layer` と 1文字エイリアス宣言（`W = :wall`, `$ = :coin` 等。`#` はコメント扱いになるためエイリアス文字には使わないこと）による明快なステージ・複数レイヤー設計
  - `@OBJECTS [:stage1]`（`<type> <px> <py> [key=val ...]`、座標はピクセル単位）と `map_objects(filter_type, map_name)`（別名 `objects`）による敵・ギミック・宝箱等の宣言的配置
  - ランタイム API の活用：カレント切替なしのレイヤー直接描画 `map(:bg_layer, ...)`、ステージ切替 `map_use(:stage2)`、リトライ時の初期マップ復元 `map_reset`、サイズ取得 `map_size`、特定タイルのセル座標一括検索 `mfind(:spawn)`
  - **タイル判定の鉄則**: `mget(cx, cy)` は空マス・未設定セルに対して **`nil`** を返す（`-1` ではなく、タイル番号 `0` も真）。判定は `if mget(cx, cy)` や `mget(cx, cy) == spr_id(:wall)` と書き、消去には必ず **`mdel(cx, cy)`** または **`mset(cx, cy, nil)`** を使うこと（`-1` を渡すと `ArgumentError`）
- **サウンド・BGM の個性化ルール（必須）**:
  - **ワンパターン禁止**: `ch0` の「休符なし `L8` アルペジオ往復」および `ch1` の「`L4` ルート・5度交互」は禁止。休符（`r`）・付点（`4.`, `8.`）・ロングトーン（`2`, `1`）を織り交ぜて歌えるメロディにし、8〜16小節（Aメロ＋Bメロ）で展開をつけること（各行 `ch0 wave=pulse12 vol=4 T132 L8 O4 ...` のように `T`・`L`・`O` を明記し、場面やピンチに応じた複数 `@MUSIC` 切替も活用する）
  - **4チャンネル活用**: `@MUSIC` は原則 `ch0`〜`ch3` をすべて使い、`ch3` 等を未使用にせず小音量（`vol=1〜2`）のハモリ（3度上等）・対旋律・合いの手（コール＆レスポンス）を入れること
  - **音色・スケール差別化**: ゲームの世界観ごとにテンポ（`T80`〜`T175`）・拍子（3拍子・シャッフル・裏打ち等）・スケール（ヨナ抜き和風/中華、沖縄音階、フリジアン遺跡/アラビアン、ブルーノート等）と波形（`pulse12`, `organ`, `phaser`, `sine`, `saw`, `pulse`, `tri` 等）を使い分けること
  - **ノイズドラム鉄則**: `wave=noise` は音符の長さだけホワイトノイズが鳴り続けるため、`vol=1〜2` に抑え、必ず `16分音符＋16分休符`（`L16 c r` 等）や休符中心で発音を短く切って連続ノイズを防ぐこと（4・8小節目の末尾にはフィルインを入れる）
  - **拍数一致と SFX 上書き**: `@MUSIC` の全チャンネル（`ch0`〜`ch3`）の総拍数を完全に一致させ、`uk sfx` でチャンネル長不一致 `[WARNING]` がゼロであることを確認すること。また主要効果音（`:select`, `:confirm`, `:hit`, `:jump` 等）は内蔵プリセットのままにせず `@SFX :name` で上書き定義し、`wave:phaser`/`organ`/`pulse12` や `env:arp`/`vibrato`/多段スイープ（`freq:330->660->440`）で作品固有の音色に統一すること
- **非対話アセット検証 CLI（`uk spr` / `uk sfx` / `uk map`）と永続セーブ**:
  - **ヘッドレスフラグ必須**: `uk spr` / `uk sfx` / `uk map` 実行時は対話ライブプレビューウィンドウが開いて待機しないよう、**必ず `-s`、`--wav`、`--no-play`、または `--check-only` を付与**すること
  - 全作品で `config(save_id: "...", save_salt: "...")` ＋ `save_set` / `save_get` による永続セーブを組み込む（サンドボックス実行時は必要に応じて環境変数 `USAKAME_SAVE_DIR=tmp/saves` を利用可）

## 各ゲームの制作ルール
1. **品質目標（両方満たすこと）**:
   - 目標1: ユーザーが実際に少なくとも5分は夢中で遊べ、練られたステージ設計（`@MAP` 複数面/探索/ギミック等）・永続セーブ・個性的な音楽と効果音で繰り返し遊んで楽しいゲーム性
   - 目標2: 画面も音も華やかでシェアしたくなる完成度（カスタム `@PALETTE` 高品質ドット絵・タイルマップ地形/装飾レイヤー・`:gpu` ライトマップ/デカール・`:pixel` サーフェス・ヒットストップ/シェイク）
2. **パラメータのハッシュテーブル管理（必須設計ルール）**:
   - バランス調整値やエンティティ仕様は定数・マジックナンバーに散らさず、**スクリプト冒頭の浅いハッシュテーブル（`$cfg = { ... }` 等、1〜2階層）に集約**すること（`uk run` ホットリロード対応）。最内側ホットループ直前のみローカル変数へキャッシュすること。
3. **絶対制約（mrubyedge ＆ API 鉄則）**:
   - **1ファイル完結**（`games/XX_<name>.rb`、外部画像・外部音源・外部 `.spr`/`.map`/`.sfx` ファイル不使用ですべて単一 `.rb` 内の `__END__` に記述）
   - 描画・タイル・サウンドAPI（`line`, `rect`, `print_text`, `map`, `mget`, `mset`, `sfx`, `music`, `tone` 等）はキーワード引数非対応のため、すべて**位置引数**で渡す（`bg()`・`run()`・`config()`・`draw_surface()` のみキーワード引数可）
   - 方向入力は必ずシンボル（`:left`, `:right`, `:up`, `:down`）、アクションボタンは整数 `1`（Z）・`2`（X）のみを使用する（`btn(0)` 等は `ArgumentError`）
   - mrubyedge 未実装メソッド（`sample`, `shuffle`, `reverse`, `delete`, `key?`, `include?`, `fetch`, `dig`, `gsub`, `sub`, `even?`, `odd?`, `upto`, `downto`, `fill`）を使わない（`Hash#has_key?` と `Array#index` を使う）
   - **ブロック引数の配列展開非対応**: `each do |a, b|` は使えないため、`mfind(:spawn)` 等の座標配列も必ず `each do |cell| cx = cell[0]; cy = cell[1]` で添字アクセスする
   - `.each` ループ中に同じ配列へ `<<` しない、`attr_accessor` / `attr_reader` は1行6シンボル以下、Ruby側メソッドへのハッシュ引数は明示的 `({ ... })`、クラス継承/`super` 不使用
   - `set_target(nil)`（または `render_to` ブロック）・`camera()`・`clip()`・`blend(:normal)`・`pal()` は HUD 描画前に必ずリセットする
4. **1本完成ごとの必須検証＆自動コミット（許可待ちせず自動進行）**:
   - `pwsh -NoProfile -File scripts/verify_game.ps1 games/<file>.rb` を実行し、終了コード 0 を確認する
   - 非対話アセット検証を実行する（ウィンドウ起動防止のため必ず `-s` / `--no-play` / `--check-only` を付ける）：
     - `uk spr games/<file>.rb -s tmp/sprites.png`（スプライト崩れ確認）
     - `uk sfx games/<file>.rb --no-play -s tmp/sfx.png`（無音・音割れが無いこと、および全 `@MUSIC` の `ch0`〜`ch3` 拍数不一致 `[WARNING]` がゼロであることを確認）
     - `@MAP` 使用作では `uk map games/<file>.rb -s tmp/map.png`（未定義タイル参照エラー 0 ＆ マップ構造・`@OBJECTS` 配置を `read_file` で目視確認）
   - `uk run games/<file>.rb -s tmp/preview.png -f 60`（タイトル確認用）と `uk run games/<file>.rb -s images/<file>.png -f 180 -g`（ギャラリー保存用）でスクリーンショットを撮影し、`read_file` で目視確認する（UI被り・文字切れ・スプライト/マップ崩れ・カメラ/ブレンド戻し忘れがあれば修正して再検証）
   - `ROADMAP.md` の該当行を `[x]` に更新し、簡潔な実装メモを追記する
   - `git add` と `git commit` は連結せず**別々の単独コマンド**で実行し、1本ごとに即コミット（`feat(games): add <file> - <Title>`）して休まず次の未着手ゲームへ進む

## 全10本完了後の仕上げタスク
1. **`docs/games_showcase.md` の更新**:
   - 末尾に `## Phase5 (61-70) 2026-12-04` 見出しを追加し、No.61〜70 の全10本について画像リンク（`../images/<file>.png`）、おすすめポイント、新機能（`@MAP`/`@OBJECTS`/`map_*`・個性化4chサウンド・ハッシュ設計等）の工夫点を追記する。
2. **`docs/engine_feedback_phase5.md` の新規作成**:
   - Phase 5（61〜70）の制作を通して判明した、タイルマップ（`@MAP`/`@OBJECTS`/`map_use`/`map_reset`/`mfind`/`uk map`）や個性化4chサウンド制作（`uk sfx` 拍数検証含む）の使用感・良かった点・新たに踏んだ制約や今後の改善要望を `docs/engine_feedback_phase4.md` と同等の構成でまとめる。
3. **仕上げのコミット**:
   - `docs/games_showcase.md` と `docs/engine_feedback_phase5.md` をコミットする（`git add` と `git commit` は単独コマンドで実行）。

## 完了条件
- `ROADMAP.md` の `Phase5 (61-70) 2026-12-04`（No.61〜70）がすべて `[x]` になり、全10本と `images/61_*.png`〜`images/70_*.png` が検証済みかつ1本ごとにコミットされていること
- `docs/games_showcase.md` に `Phase5 (61-70) 2026-12-04` が追記され、`docs/engine_feedback_phase5.md` が作成・コミットされていること
- `git status` がクリーンであること
```
