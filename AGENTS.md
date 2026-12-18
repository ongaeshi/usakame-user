# AGENTS.md (USAKAME GAME)

このプロジェクトはゲームエンジン **Usakame (`uk`)** で作成された Ruby ゲームプロジェクトです。
AI エージェントがコードの生成・編集・デバッグを行う際は、以下のガイドラインを必ず遵守してください。

---

## 1. ドキュメント（編集前に必ず確認すること）

Usakame のスクリプト実行環境は軽量 Ruby VM **mrubyedge** です。標準の CRuby とは利用できる組み込みメソッドが異なります。
コードを記述する前に必ず以下のローカルドキュメントを参照してください。

* **[docs/mrubyedge_api.md](docs/mrubyedge_api.md)**: mrubyedge で利用可能な Ruby 標準クラス・メソッド一覧、および未実装メソッドと代替コード集。
* **[docs/api.md](docs/api.md)**: Usakame エンジン固有の描画・入力・タイルマップ・バンク・サウンド API（`cls`, `spr`, `blt`, `btn`, `map`, `sfx`, `music` 等）。
* **[.agents/skills/usakame-gamedev/SKILL.md](.agents/skills/usakame-gamedev/SKILL.md)**: コンセプト設計・不変条件（`uk_verify` / `check_balance`）・複数シード統計調整・手触り仕上げまでを回す自律ゲーム開発ワークフロースキル。
* **[.agents/skills/usakame-sprite/SKILL.md](.agents/skills/usakame-sprite/SKILL.md)** / **[usakame-sprite-fast](.agents/skills/usakame-sprite-fast/SKILL.md)**: スプライト（`@SPRITE`）やカスタムパレット（`@PALETTE`）生成用のスキルガイド。
* **`refs/examples/*.rb`**（存在する場合、または `uk examples refs/examples` でいつでも展開可能）: 実践的なサンプルゲーム群（アクション、サバイバー、RPG、エディタ等）。

---

## 2. ⚠️ Ruby コード作成・編集時の絶対ルール（最重要）

Usakame は **mrubyedge v2.2.0（`ruby-compat` 有効）** を採用しているため、`Array#sample` / `shuffle` / `reverse` / `delete` / `dig`、`Hash#key?` / `fetch` / `dig`、`String#gsub` / `sub` / `reverse`、`Integer#upto` / `downto` / `even?` / `odd?` 等は利用可能です。
一方、以下のメソッド・構文は **mrubyedge に存在しないため呼び出すと `NoMethodError` 等でクラッシュします**。必ず記載の代替パターンを使用してください。

* ❌ `array.compact!` / `shuffle!`（一部破壊的版は未実装） → ⭕ 非破壊版を再代入（`array = array.compact` / `array = array.shuffle`）
* ❌ `hash.include?(k)` → ⭕ **`hash.key?(k)`** または **`hash.has_key?(k)`**
* ❌ `hash.select` / `reject` → ⭕ 手動ループ（`res = {}; hash.each { |k, v| res[k] = v if ... }`）
* ❌ `sleep(sec)` / `Time.now` → ⭕ ゲームループ（毎フレーム呼ばれる `update`）内のフレームカウンタ変数で制御
* ❌ `require` / `load` / `eval` → ⭕ 単一スクリプト構成で記述する
* ❌ `:"prefix_#{x}"`（動的シンボル補間） → ⭕ `"prefix_#{x}".to_sym` またはシンボルリテラルのハッシュテーブルを使用
* ❌ `[[a, b]].each do |x, y|`（ブロック引数の配列展開非対応）→ ⭕ `each do |pair| x = pair[0]; y = pair[1]` で添字アクセスする

### タイルマップ API（`mget` / `mset` / `mdel`）のルール
* **空マスの取得**: `mget(x, y)` は空マス・未設定セルに対して **`nil`** を返します（`-1` ではありません）。
  * ⭕ `if mget(x, y)` でタイルが存在するか判定できます（0番タイルも真になります）。
  * ❌ `if mget(x, y) > 0` や `if mget(x, y) != -1` と書かないこと。
* **タイルの消去**: 消去には **`mdel(x, y)`** または **`mset(x, y, nil)`** を使用してください（`-1` を渡すと `ArgumentError` になります）。

---

## 3. 実行・テスト・AI による自動視覚検証コマンド

* **🤖 高速ヘッドレス検証（構文 & 60フレーム実行チェック、推奨）**:
  GUI ウィンドウを開かずに一瞬（0.1秒未満）で構文エラーや実行時例外（`NoMethodError` 等）を検証できます：
  ```bash
  uk check game.rb
  # ガチャキーモード（方向キー・パッドボタンの擬似連打テスト）
  uk check game.rb -g --frames 120
  # 実行時引数（--arg / key=val）で後半ステージやボス戦へ直行して検証
  uk check game.rb stage=4 --arg god -g
  # レイアウトはみ出し・未使用リソース等の [WARNING] を失敗扱いにする厳格モード
  uk check game.rb --strict
  # 決定論的な入力スクリプト再生・乱数シード固定・状態トレース・プレイ統計
  uk check game.rb --inputs play.json --seed 42 --trace trace.json --trace-vars px,py,hp --stats
  # 複数シード一括シミュレーション（--no-draw で draw をスキップし高速に mean/min/max/median を集計）
  uk check game.rb scene=play bot=human --seeds 1..20 --frames 1800 --no-draw --stats
  ```
  コードを生成・編集した直後は、まずこのコマンドを実行してクラッシュしないことを確認してください。
* **ゲームの起動（ホットリロード対応）＆ 人間プレイの入力録画**:
  ```bash
  uk run game.rb
  # 人間プレイの入力を --inputs 互換 JSON（シード付き・RLE圧縮）へ録画（終了時または F10 で保存）
  uk run game.rb --record play.json
  ```
* **ゲームとエディタ（スプライト／タイルマップ）の同時起動**:
  ```bash
  uk run-with-edit game.rb
  ```
* **スプライトエディタ／タイルマップエディタ単体起動**:
  ```bash
  uk edit spr game.rb
  uk edit map game.rb
  ```
* **🤖 AI エージェントによる自動動作確認 & スクリーンショット / アセット検証**:
  画面の描画結果を画像として自律確認したい場合は、以下を実行すると指定フレーム後に PNG を保存して自動終了します（`-s` のパスを省略すると `screenshots/screenshot_001.png` へ自動連番保存されます）：
  ```bash
  uk run game.rb -s --frames 60
  # 明示パス指定も可能
  uk run game.rb --screenshot screenshots/check.png --frames 60
  # 連続フレームのフィルムストリップ PNG を 1 枚に合成して動き・手触りを目視確認
  uk run game.rb --inputs play.json --strip --frames 1..120 --step 10
  ```
  また、スプライト・サウンド・タイルマップ単体をヘッドレス検証・画像出力する場合は、**必ず `-s`（自動連番またはパス指定）、`--wav`、`--no-play`、または `--check-only` を付与してください**（これらのフラグを省略すると人間向けの対話ライブプレビューウィンドウが起動して待機します）：
  ```bash
  uk spr game.rb -s                # screenshots/game_sprites_001.png に連番出力して即終了
  uk spr game.rb :hero -s          # 単体スプライトを連番 PNG 出力
  uk map game.rb -s                # screenshots/game_map_001.png に連番出力して即終了
  uk sfx game.rb --check-only -q   # 全 @SFX / @MUSIC の無音・音割れ・曲長ズレ検証のみ実行
  uk sfx game.rb :bgm --wav        # screenshots/game_bgm_001.wav に WAV 連番出力
  ```
  コードを変更した後はこれらのコマンドでクラッシュがないか・描画やアセットが意図通りかを自律的に確認してください。
* **リソース分離・結合・配布ビルド**:
  ```bash
  uk unpack game.rb        # __END__ リソースを .spr / .map / .sfx に分離
  uk pack game.rb          # .spr / .map / .sfx を game.rb の __END__ に統合
  uk build game.rb         # 単一実行ファイル (.exe) を生成
  uk browser game.rb       # ブラウザ (WASM) でホットリロード実行
  ```
