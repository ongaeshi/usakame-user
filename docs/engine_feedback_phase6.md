# Usakame Engine & mrubyedge 開発フィードバック・改善要望メモ（Phase 6: 71〜74）

Phase 6 では `usakame-gamedev` の自律3フェーズ反復チューニングフロー（3案発散＆不変条件 `uk_verify`/`check_balance` → `idle`/`mash`/`human` ボット＆`--seeds 1..20 --no-draw --stats` アブレーション調整 → `--strip`/`--strict`＆リモート検収GIF/フィルムストリップ）を用いた制作を進めています。

---

## No.71 `RECALL CHAKRAM` 制作時点での改善要望

### ① `uk browser` スマホ用バーチャルパッド（＋ボタン1→2 ずらし押し対応）
- **背景**: タイトル画面の `[ AUTO DEMO ]` 観戦はタップ（`:mouse_l`）で完結できる一方、アクション本体（方向4キー＋ボタン1ホールド＋ボタン2ずらし押しブリンク）を iPhone 等のモバイルブラウザで直接遊ぶには画面上の仮想パッドが不可欠。
- **要望**: `uk browser` に任意で有効化できるスマホ用バーチャルパッド（D-pad ＋ ボタン1/2、親指を離さずにボタン1からボタン2へスライドする「ずらし押し」やマルチタッチに対応）があると、Phase 6 のアクション作品群をモバイルでもそのまま試遊できる。

### ② `:gpu` サーフェス上の `cls(0, alpha)` ＋ `blend(:erase)` の合成挙動改善（またはライトマップ用プリセット）
- **背景**: `71_recall_chakram.rb` で暗い洞窟背景（`bg(:cave, dim: 0.40)`）の上に `@light_surf`（`cls(0, 0.52)` ＋ `blend(:erase)` で円形くり抜き）を `draw_surface` したところ、`--strip` 撮影時に「抜いた円の内側より外側が明るいグレー（`#383A40`）に浮く」現象が発生した（今回は `blend(:add)` の発光表現へ切り替えて解決）。
- **要望**: 暗闇ライトマップ用途で `cls` ＋ `blend(:erase)` を使う際、元の背景より外側が明るくなってしまわない合成パス、またはライトマップ専用の簡潔な API / プリセットがあると安全。

### ③ `uk check --seeds` での初回死亡フレーム（`time_to_first_death`）自動集計
- **背景**: `[ AUTO DEMO ]` 等のためにゲームオーバー後の自動リスタートを実装すると、1800F シミュレーション末尾で `check_balance` を読んだ際にリスタート直後の `$survived_frames` が集計されてしまう（今回は `$peak_survived` を別管理して回避）。
- **要望**: `uk check --seeds` 実行時、`trace_event(:dead, ...)` の初回発生フレーム（`time_to_first_death`）の mean / min / max / median をエンジン側で自動集計してくれると、スクリプト側のボイラープレートなしに生存分布を正確に把握できる。
