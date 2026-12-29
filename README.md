# Usakame Games Collection

🌐 **公開ゲームポータル（ブラウザですぐ遊べます）**: **[https://usakame-games.ongaeshi.me/](https://usakame-games.ongaeshi.me/)**

ゲームエンジン **[Usakame](https://github.com/ongaeshi/usakame) (`uk`)** で構築された、1ファイル完結のゲーム＆ビジュアルトイコレクションです（Phase 1〜8 の全82タイトル＋Ver.2 リメイク2本、計84本）。

## ドキュメント・ショーケース

* **[ゲームショーケース (docs/games_showcase.md)](docs/games_showcase.md)**: 全80タイトル＋Ver.2 2本の遊びどころ・技術的工夫点・スクリーンショットまとめ
* **[ポータル・メダル規約 (docs/medal_spec.md)](docs/medal_spec.md)**: ブラウザ一覧（`portal/medals.js`）と連携する `:best_medal` セーブ規約
* **[Phase 8 スマホ縦持ち特化ガイド (docs/phase8_mobile_portrait_guide.md)](docs/phase8_mobile_portrait_guide.md)**: 縦長／正方形解像度・片手タップUI・メダル標準実装チェックリスト
* **エンジンフィードバック（全バージョン）**:
  * [Phase 1 (No.01–30)](docs/engine_feedback.md)
  * [Phase 2 (No.31–40)](docs/engine_feedback_phase2.md)
  * [Phase 3 (No.41–50)](docs/engine_feedback_phase3.md)
  * [Phase 4 (No.51–60)](docs/engine_feedback_phase4.md)
  * [Phase 5 (No.61–70)](docs/engine_feedback_phase5.md)
  * [Phase 5.5 (AI自律調整ループ基盤)](docs/engine_feedback_phase5_5.md)
  * [Phase 6 (No.71–74 自律反復チューニング編)](docs/engine_feedback_phase6.md)
  * [Phase 6.1 (No.75–76 スケッチブック昇格・専用背景＠BG編)](docs/engine_feedback_phase6_1.md)
  * [Phase 7 (No.77–80 最新自律フロー実戦編)](docs/engine_feedback_phase7.md)
  * [Phase 8 (No.81–82 モバイル＆v1.0フラッグシップ編)](docs/phase8_feedback.md)

## 実行方法

```powershell
# Usakame エンジンで任意のゲームを起動（PATH に通っている uk を使用）
uk run games/01_grapple_ascent.rb
```

## 自動検証コマンド

```powershell
# 禁則API・@SPRITE寸法・uk check (60F)・ガチャキー検証 (480F) を一括実行
pwsh -NoProfile -File scripts/verify_game.ps1 games/01_grapple_ascent.rb
```

## ディレクトリ構成

* `games/`: 84本のゲーム本体（No.01〜82＋Ver.2 2本）
* `ROADMAP.md`: 全82本の企画リスト・進捗・設計メモ・コミット記録
* `refs/`: 参考実装（`boss_rush.rb`, `diorama.rb`, `orb_breaker.rb`, `chrono_duel.rb` 等）
* `docs/`: Usakame API 仕様書・mrubyedge リファレンス・ショーケース・エンジンフィードバック集
* `scripts/verify_game.py`: 自動検証スクリプト本体（`scripts/verify_game.ps1` は互換ラッパー）
