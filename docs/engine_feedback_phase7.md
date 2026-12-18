# Usakame Engine & mrubyedge 開発フィードバック・改善要望メモ（Phase 7: 77〜 最新自律フロー実戦編）

Phase 6（[`engine_feedback_phase6.md`](engine_feedback_phase6.md)）および Phase 6.1（[`engine_feedback_phase6_1.md`](engine_feedback_phase6_1.md)）で整備された最新自律開発基盤（クラスベースシーン + 1引数 `uk_verify_once(scene)` / `uk_verify(scene)` / `check_balance(scene)`、`--jobs auto`、`--stop-on-event`、`time_to_first_death`、`--capture-on`＋`--capture-pad`）を、Phase 7 第1作 **No. 77 `TENPAI DUNGEON`**（`games/77_tenpai_dungeon.rb`）で初めて全面実戦投入した感想・知見・改善要望の記録です。

---

## 1. Phase 6 / 6.1 改善機能の実戦投入で劇的に効果があった点

### ① クラスベースシーン ＆ 1引数 `uk_verify_once(scene)` による単体テスト内蔵
- 従来の「計測用グローバル変数の二重管理（`$hp`, `$score` 等の同期）」を完全に廃止し、`TitleScene` / `GameScene` / `EffectSystem` + `$cfg` の純粋なクラス構成だけで `uk_verify(scene)` / `check_balance(scene)` を完結できた。
- `uk_verify_once(scene)` に麻雀エンジン（8枚手牌の面子分解・役判定・役満3種・四対子・不正手・テンパイ待ち列挙）の **11項目の単体自動テスト** を組み込んだことで、`--seeds 1..20` でも先頭1回だけ高速実行され、ルールバグを即座に機械検知できた（実際に後述の暗黙ハッシュ引数の挙動差を初回実行で即キャッチできた）。

### ② `--capture-on ron,yakuman,clear --strip --capture-pad 2` の圧倒的な検収効率
- フレーム番号を当て推量せず、**大三元役満（#399〜#403）** と **立直ロン反撃（#600〜#604）** の発動前後2フレームを1枚のストリップ PNG へ自動収録できた。
- 演出フラッシュ・立直棒・報酬3択画面への遷移が一目で確認でき、検収レポートの説得力と視覚バグ検出力（`DRAW` ラベルとカーソル矢印の微小重なりや、48px牌上の `万` の下端接触を即発見・修正）が一段上がった。

### ③ `--stop-on-event clear,dead` ＆ `time_to_first_death` による反復調整の明快さ
- `bot=idle`（平均 1716F・20/20 死亡）や `bot=mash`（平均 941F・20/20 死亡）が敗北フレームで即座に打ち切られるため、アブレーション調整の数値解釈が極めてクリアになった。
- 20シード統計の `rons: 0.00` という異常値から即座に `@hand[0, 7]` のサイレントバグを特定し、修正後に `rons: 2.65`・クリア率 `5% -> 70%` へ劇的改善できた。

### ④ `uk sfx --check-only` の 4ch 拍数チェック ＆ 日本語美咲フォントの表現力
- 初版の `@MUSIC` 記述ミスを「4ch拍数不一致 `[WARNING]`」で即検知でき、修正後に `:bgm_main`（T132）・`:bgm_boss`（T154）ともに **全4ch 16.00拍完全一致・音割れゼロ** を機械保証できた。
- `print_text` の美咲フォントで `一〜九`・`万`・`白`・`發`・`中` を直接描画できたため、スプライトスロットを圧迫せずに視認性の高い42×56pxの麻雀牌 UI を構築できた。

---

## 2. 次期エンジン・mrubyedge・CLI 改善要望サマリ（優先度別）

| 優先度 | カテゴリ | 改善要望タイトル | 主な効果・解決する課題 |
| :---: | :--- | :--- | :--- |
| **高** | mrubyedge / ドキュメント | **`Array#[start, len]`（2引数スライス）の実装またはドキュメント修正** | `docs/mrubyedge_api.md` の推奨代替に従った `@hand[0, 7]` が期待通りに動作せずロン判定がサイレントに不発となった問題を防ぐ |
| **高** | 検証スクリプト | **`scripts/verify_game.py` の禁止メソッド一覧を mrubyedge v2.2.0 (`ruby-compat`) へ同期** | 公式対応済みの `Array#include?` / `shuffle` / `Hash#key?` が `[FORBIDDEN]` で弾かれる二重基準を解消する |
| **中** | mrubyedge | **複数行 `attr_reader` ＆ 暗黙キーワードハッシュ引数（`f(a, k: v)` → `opts = {}`）の互換性向上** | 標準 Ruby 感覚で書いた構文が実行時エラーや引数欠落になる罠を減らす |
| **中** | CLI UX / 並列検証 | **`uk check --seeds` の進捗表示（`4/20 seeds done...`）と並列プロセス競合ガイド** | 重い探索ロジックを含むゲームで `--jobs auto` 実行中に「進んでいるのかハングしたのか」が判別でき、無駄な待機やキャンセルを防げる |
| **低** | ドキュメント | **`docs/api.md` への `@MUSIC` 4ch MML 構文リファレンス追記** | `ch0 wave=... T132 L8 O5 ...` の正確な書式を既存ゲーム参照なしで即座に記述できるようにする |

---

## 3. タイトル別・詳細フィードバックログ

### 3.1 No. 77 `TENPAI DUNGEON` 制作時の詳細知見

1. **`Array#[start, len]` のサイレント挙動差（ロン判定 `0.00` の原因）**:
   - **発生状況**: `docs/mrubyedge_api.md` に `array.slice(idx, len)` の代替として `array[idx, len]` が記載されていたため、`recompute_hand_state` 内で `MahjongEngine.tenpai_waits(@hand[0, 7])` と記述した。例外は出ないものの7要素配列が正しく渡らず、Baseline / Iteration 1 の20シード検証で `rons = 0.00` になり続けた。
   - **回避策**: `@hand.take(7)` へ書き換えたところ即座に正常動作し、`rons` が `0.00 -> 2.65` に復旧した。
   - **要望**: mrubyedge 側で `Array#[start, len]` を正式対応するか、未対応であれば `docs/mrubyedge_api.md` の代替パターンを `array.take(n)` や添字ループへ修正してほしい。

2. **`scripts/verify_game.py` と `docs/mrubyedge_api.md` (v2.2.0) のルール乖離**:
   - **発生状況**: `AGENTS.md` と `docs/mrubyedge_api.md` では `ruby-compat` により `Array#include?` / `shuffle` / `Hash#key?` が利用可能と明記されているが、`pwsh -NoProfile -File scripts/verify_game.ps1` 実行時にこれらが `[FORBIDDEN]` として21件エラーになった（最終的に `arr_has?` / `shuffle_arr` / `!hash[k].nil?` へ書き換えて `strictForbidden=0` を達成）。
   - **要望**: `scripts/verify_game.py` の禁止ルールを現行 mrubyedge v2.2.0 で本当に未実装なメソッド（`compact!`, `shuffle!`, `hash.include?`, `:"...#{}"` 等）のみに更新すると、`AGENTS.md` との整合が取れてコードも簡潔になる。

3. **複数行 `attr_reader` と暗黙ハッシュ引数（`evaluate_hand(h1, tsumo: true)`）**:
   - **発生状況①**: 複数行にまたがる `attr_reader :a, :b,\n :c` を記述したところ、起動時に `RuntimeError: Class#attr_reader must be called with symbols` でクラッシュした（1行ごとの `attr_reader` に分割して解消）。
   - **発生状況②**: `def evaluate_hand(tiles, opts = {})` に対し `evaluate_hand(h1, tsumo: true)` と呼んだところ `opts[:tsumo]` が `nil` となり、`uk_verify_once` で即検出された（`evaluate_hand(h1, { tsumo: true })` と明示 `{}` にして解消）。
   - **要望**: mrubyedge のパーサ／VM 側で対応可能であれば嬉しい。難しければ `docs/mrubyedge_api.md` の注意点テーブルへ追記してほしい。

4. **`--seeds 1..20 --jobs auto` 実行時の進捗可視化と同時実行の注意点**:
   - **発生状況**: 8枚手牌の待ち計算を複数回行う構成で、`--jobs auto`（8スレッド）の20シード検証コマンドを2〜3本同時に並列起動したところ、CPUスレッド競合により数分間出力が一切出ず、ユーザー側から「タスクが終わらない」状態に見えてキャンセルが発生した。
   - **要望**:
     - `uk check --seeds` にシード完了ごとの簡易進捗表示（例: TTY / 非quiet時に `stderr` へ進捗ライン出力、あるいは `--progress` オプション）があると、長時間シミュレーションの進行状況が把握しやすくなる。
     - 開発ワークフロー（`usakame-gamedev` スキル）側でも、「`--jobs auto` の20シード実行は1コマンドずつ直列に回す（並列に複数コマンドを走らせる場合は `--jobs 2`〜`4` に抑える）」というベストプラクティスを明記しておくと安全。

5. **`docs/api.md` への `@MUSIC` MML 構文リファレンス追加**:
   - **発生状況**: `@MUSIC` ブロックで `ch0: T132 ... d5 8` と書いてしまい、コロンや音価スペースが想定と異なり拍数がズレた（既存作品 `71_recall_chakram.rb` を参照して `ch0 wave=pulse12 vol=4 T132 L8 O5 d8 ...` へ修正し解消）。
   - **要望**: `docs/api.md` のセクション 4.2 に `@MUSIC` の4ch記法サンプルと使用可能コマンド（`T`, `L`, `O`, `wave=`, `vol=`, 付点 `.`, 休符 `r`）の簡潔な一覧があると、新規制作時の試行錯誤がなくなる。
