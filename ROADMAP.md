# Usakame 30 Games Roadmap

全30本（6カテゴリ × 5本）・ネタ被りなし・1ファイル完結・基本API + `bg()` + スプライトのみの制作台帳です。
1本完成するごとに `[x]` へ更新し、直ちにコミットします。

---

## カテゴリ A: ハイテンポ・アーケードアクション (01–05)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 01 | [x] | `games/01_grapple_ascent.rb` | **GRAPPLE ASCENT** — 振り子フックショットで溶岩から逃げ切る縦登りアクション | 256x256 | `:cave` 溶岩tint, 振り子物理・ブーストアンカー・`EffectSystem` 実装 |
| 02 | [x] | `games/02_parry_dojo.rb` | **PARRY DOJO** — 月夜の竹林で四方の刃・矢を見切り居合斬りする1ボタン道場 | 256x256 | `:forest` 紺tint+満月, ジャスト見切り・弾き返し・奥義月光居合実装 |
| 03 | [x] | `games/03_gravity_flip_run.rb` | **GRAVITY FLIP RUN** — 床⇔天井の重力反転でネオン回廊を疾走するスピードラン | 256x256 | `:cyber`, 残像 `@PALETTE 11`・フェーズダッシュ・ドローン破壊実装 |
| 04 | [x] | `games/04_sky_juggler.rb` | **SKY JUGGLER** — 敵を落とさず空中お手玉コンボ＆フィーバーBG変貌アリーナ | 256x256 | `:sky`→`:cyber`, アッパー打ち上げ・ポゴ踏み・フィーバー変貌実装 |
| 05 | [x] | `games/05_drift_circuit.rb` | **DRIFT CIRCUIT** — タイヤ痕・火花・ゴースト再生付き見下ろしドリフトレース | 256x256 | `:training` 芝生tint, 回転 `spr_ext`・ドリフトブースト・ゴースト再生実装 |

## カテゴリ B: シューティング & 物理アクション (06–10)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 06 | [x] | `games/06_star_diver.rb` | **STAR DIVER** — 都市→山→空→宇宙→電脳へBG連続変化する3択ビルド縦STG | 256x256 | 5ゾーンBG変化・ボス撃破後3択アップグレード・ノヴァボム実装 |
| 07 | [x] | `games/07_tank_ricochet.rb` | **TANK RICOCHET** — 壁跳弾×予測線で敵戦車を撃ち抜くタクティカル戦車アリーナ | 256x256 | `:training`, 跳弾予測線・2回壁反射・4種アリーナ循環実装 |
| 08 | [x] | `games/08_comet_lasso.rb` | **COMET LASSO** — 回転投げ縄で小惑星や敵を振り回し連鎖爆破する物理アクション | 256x256 | `:space`, 投げ縄公転・投擲連鎖・UFO迎撃実装 |
| 09 | [x] | `games/09_pinball_cyber.rb` | **PINBALL CYBER** — マルチボール＆ネオンバンパー乱舞の1画面サイバーピンボール | 256x256 | `:cyber`, 4サブステップ物理・ドロップターゲット・マルチボール実装 |
| 10 | [x] | `games/10_submarine_sonar.rb` | **SUBMARINE SONAR** — 暗黒の深海でソナー波紋を放ち海獣を暴く魚雷バトル | 256x256 | `:cave` 深海青tint, ソナー照射発見・2倍クリティカル魚雷実装 |

## カテゴリ C: パズル・思考 & ローグライト戦略 (11–15)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 11 | [x] | `games/11_auto_chess_mini.rb` | **AUTO CHESS MINI** — 4×4盤面で3体合体進化＆シナジーを組むミニ・オートバトラー | 256x256 | マウス＋キー両対応, 3体自動★進化・ショップリロール・オートバトル実装 |
| 12 | [x] | `games/12_tower_defense_orbit.rb` | **ORBIT TD** — 中央惑星を守る全方位リング軌道タワーディフェンス | 256x256 | `:space`, 2重軌道12スロット・レーザー/冷凍/砲台3種＆強化実装 |
| 13 | [x] | `games/13_sliding_knight.rb` | **SLIDING KNIGHT** — 止まらない氷床で敵を一掃するローグライト詰めタクティクス | 256x256 | `:mountain` 氷tint, 8x8氷盤面・連続スライディングコンボ・旋風斬り実装 |
| 14 | [x] | `games/14_alchemy_merge.rb` | **ALCHEMY MERGE** — フラスコ内で魔法玉が転がり合体進化するスイカ風マージパズル | 256x256 | `:cave`, 4サブステップ円衝突・9段階合体進化実装 |
| 15 | [x] | `games/15_dice_dungeon.rb` | **DICE DUNGEON** — 出目を装備スロットにはめて戦うダイス構築ローグライト | 256x256 | `:cave`, ダイス3個×剣盾杖スロット・行動予兆・マウス/キー対応 |

## カテゴリ D: スポーツ・ミニゲーム & タイムアタック (16–20)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 16 | [x] | `games/16_neon_air_hockey.rb` | **NEON AIR HOCKEY** — マウス操作×超高速パック＆チャージ弾のネオン・エアホッケー | 256x256 | `:cyber`, CPU4段階・4サブステップ物理・パワースマッシュ実装 |
| 17 | [x] | `games/17_golf_galaxy.rb` | **GOLF GALAXY** — 惑星の万有引力で弾道が曲がる宇宙物理パターゴルフ | 256x256 | `:space`, 万有引力軌道予測線＋全9ホール実装 |
| 18 | [x] | `games/18_fishing_twilight.rb` | **FISHING TWILIGHT** — 夕焼け湖畔で伝説魚を釣り上げる図鑑コンプ釣りゲーム | 256x256 | `:mountain` 夕焼けtint+水面反射, 8種魚図鑑＆リールゲージ実装 |
| 19 | [x] | `games/19_sushi_conveyor.rb` | **SUSHI CONVEYOR** — 注文通りにネタを握って皿を飛ばす爆速回転寿司アクション | 256x256 | `:training` 暖色tint, 4種寿司ドット絵・飛行皿・コンボ実装 |
| 20 | [x] | `games/20_rhythm_smith.rb` | **RHYTHM SMITH** — 視覚リング目押しで赤熱の剣を叩き名剣を鍛える鍛冶クラフト | 256x256 | `:cave` 鍛冶炉tint, 5種名剣鍛造・収束リング目押し・ランク判定実装 |

## カテゴリ E: シミュレーション・クリッカー & 育成 (21–25)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 21 | [x] | `games/21_pixel_aquarium.rb` | **PIXEL AQUARIUM** — 熱帯魚・クラゲが泳ぎ繁殖する癒やしのインタラクティブ水槽 | 256x256 | `:cave` 水中tint, 水草揺らぎ・エサやり繁殖・レア種購入実装 |
| 22 | [x] | `games/22_falling_sand_lab.rb` | **FALLING SAND LAB** — 砂・水・火・木・爆薬・酸が連鎖反応する落ち砂物理ラボ | 256x256 | 64x54セルオートマトン・8素材(砂/水/木/火/TNT/酸/石/消去)実装 |
| 23 | [x] | `games/23_dungeon_shopkeeper.rb` | **DUNGEON SHOPKEEPER** — 勇者相手の値付け＆仕入れで商会を育てるアイテム屋経営 | 640x480 | 640x480日本語UI・3段階値付け交渉・卸売市場仕入れ実装 |
| 24 | [x] | `games/24_colony_orbit.rb` | **COLONY ORBIT** — 小惑星採掘＆ドローン自動化の宇宙コロニー・クリッカー | 256x256 | `:space`, ドローン周回・自動レーザー衛星・精製倍率強化実装 |
| 25 | [x] | `games/25_monster_breeder.rb` | **MONSTER BREEDER** — 特訓・進化分岐(8種)でドット絵相棒を育て大会制覇を目指す育成ゲー | 256x256 | `:forest`/`:city`, 8種進化分岐・4大会制覇オートバトル実装 |

## カテゴリ F: SNS映え特化・アート & 実験的トイ (26–30)

| No. | Status | File | タイトル & コンセプト | 解像度 | 流用・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 26 | [x] | `games/26_fireworks_director.rb` | **FIREWORKS DIRECTOR** — 柳・菊・冠菊・ハート型花火を連発できる夜空の花火師トイ | 256x256 | `:city` 夜景+水面反射, 5種花火(菊/柳/ハート/冠菊/連発)・オート大会実装 |
| 27 | [x] | `games/27_kaleidoscope_bloom.rb` | **KALEIDOSCOPE BLOOM** — 8〜16軸対称で光の花が咲くジェネラティブ万華鏡アート | 256x256 | `:space`, 8/12/16軸対称・4パレット・マウス/自動ブルーム実装 |
| 28 | [x] | `games/28_world_glider.rb` | **WORLD GLIDER** — 内蔵全BG世界を風に乗って輪くぐり滑空するチル＆スコアデモ | 256x256 | 全8種BG連続変化・輪くぐりコンボ・放置オートパイロット実装 |
| 29 | [x] | `games/29_retro_synth_visualizer.rb` | **RETRO SYNTH VISUALIZER** — 3Dワープトンネル＆プラズマ波を操るデモシーンVJトイ | 256x256 | 3Dトンネル/3Dワイヤー立方体/シンセ波/星渦の4モードVJ実装 |
| 30 | [x] | `games/30_usakame_museum.rb` | **USAKAME MUSEUM** — 30本完結記念・過去作スプライトが並ぶ歩けるインタラクティブ展示室 | 256x256 | 6カテゴリ代表スプライト展示・祝砲クラッカー・全訪問演出実装 |

---

## Phase2 (31-40) 2026-11-24

`docs/engine_feedback.md` のエンジン改善（`alpha` 半透明、`blend(:add / :mul)`、太線 `line(..., width:)` / `polyline`、塗りつぶし多角形 `trifill` / `quadfill` / `polygonfill`、高解像度 `bg()` 自動スケーリング、`Float - Integer` 修正）を最大限に活かす10本（完全新作7本＋新機能による劇的進化DX続編3本）。
全10本完了後、`docs/games_showcase.md` への追記および `docs/engine_feedback_phase2.md` への振り返り整理を行う。

| No. | Status | File | タイトル & コンセプト | 解像度 | 活用する新機能・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 31 | [x] | `games/31_prism_laser.rb` | **PRISM LASER** — 鏡とプリズムでRGBレーザーを混色・誘導する光学パズル（全12面） | 256x256 | `@PALETTE 1` + `blend(:add)` + 太線 `line` でRGB加算混色、`trifill`/`polygonfill` 半透明プリズム、全12面実装 |
| 32 | [x] | `games/32_star_trench.rb` | **STAR TRENCH 3D** — 面塗り3Dポリゴンの渓谷と戦艦を撃ち抜くレールシューター | 320x240 | `quadfill`/`trifill` Zソート3Dポリゴン渓谷・敵・ドレッドノート戦艦、`blend(:add)` レーザー＆ホーミングミサイル実装 |
| 33 | [x] | `games/33_shadow_thief.rb` | **SHADOW THIEF** — 警備員の視界コーンとサーチライトを影に潜んで抜けるステルス潜入 | 320x240 | `blend(:mul)` 夜の暗闇、`polygonfill` レイキャスト壁遮蔽視界コーン、`@SPRITE` 怪盗・警備員・宝石、全5面実装 |
| 34 | [x] | `games/34_drift_circuit_dx.rb` | **DRIFT CIRCUIT DX** — 【05進化版】太線路面・半透明ゴースト・ナイトレース対応の本格ドリフト | 320x240 | `polyline` 滑らか太線路面、`spr_ext(..., alpha: 0.45)` 半透明ゴースト、`blend(:mul)`+`trifill` ナイトヘッドライト、3コース＆ライバル車実装 |
| 35 | [x] | `games/35_neon_slash.rb` | **NEON SLASH** — 光の斬撃軌跡で敵と弾を真っ二つに両断するハイスピード剣戟アクション | 256x256 | `polyline` + `blend(:add)` 残光スラッシュ、`trifill` 両断ポリゴン破片、`spr(..., alpha:)` 居合残像、奥義閃光乱舞実装 |
| 36 | [x] | `games/36_submarine_sonar_2.rb` | **ABYSS SONAR II** — 【10進化版】乗算の漆黒深海をライトとソナー波紋で照らす深海探索＆ボス戦 | 320x240 | `blend(:mul)` 漆黒深海、`trifill`+`blend(:add)` サーチライト、`alpha` フェードソナー＆32x32クラーケン戦実装 |
| 37 | [x] | `games/37_slingshot_fortress.rb` | **SLINGSHOT FORTRESS** — 3種砲弾で物理城砦を崩落させるワイド画面カタパルト破壊パズル（全8面） | 480x270 | 480x270 `bg(:mountain)` 自動フィット、`quadfill` 回転ブロック物理＆半透明ガラス、`polyline` 弾道、`blend(:add)` 爆風、全8面実装 |
| 38 | [x] | `games/38_arcana_deck.rb` | **ARCANA DECK** — 日本語UI×カード発光演出で戦うデッキ構築ローグライトRPG | 640x480 | `640x480` `bg(:cave)` 自動フィット、東雲16px日本語UI、`blend(:add)` カード発光＆魔法演出、全8階層実装 |
| 39 | [x] | `games/39_vitrail_craft.rb` | **VITRAIL CRAFT** — 多角形の色ガラスを重ねて光の模様を創るステンドグラス幾何学パズル（全10図柄＋フリー） | 256x256 | `polygonfill`+`alpha` 色ガラス混色＆鉛枠、`quadfill`+`blend(:add)` 大聖堂光条シャワー、全10図柄＋フリーアート実装 |
| 40 | [x] | `games/40_fireworks_symphony.rb` | **FIREWORKS SYMPHONY DX** — 【26進化版】加算発光・滑らか減衰・大会演出を備えたワイド夜空の花火師 | 480x270 | `480x270` `bg(:city)` 自動フィット、`blend(:add)` 光の重なり発光＆水面反射、`polyline` 柳トレイル、6種花火＆大会モード実装 |

---

## Phase3 (41-50) 2026-11-26

`docs/engine_feedback_phase2.md` のエンジン対応（永続セーブ `save_set`/`save_get`、オフスクリーン `:gpu` サーフェス＆`blend(:erase)` ライトマップ/永続デカール、`:pixel` サーフェス＆破壊可能地形クエリ `surface_*`、テキスト計測・整列・フチ取り `text_width`/`print_text`、2P/ゲームパッド入力・`mouse_wheel`・`show_cursor`、`Array#index`）を最大限に活かす10本（完全新作8本＋劇的進化DX続編2本）。
Phase 3 共通設計方針として、**ゲームバランスやエンティティ仕様のパラメータは定数・マジックナンバーにせず、スクリプト冒頭の浅いハッシュテーブル（`$cfg = { ... }` 等）に集約**し、ライブ・ホットリロードでの即時調整に対応する（最内側ホットループ直前のみローカル変数へキャッシュ）。
全10本完了後、`docs/games_showcase.md` への追記および `docs/engine_feedback_phase3.md` への振り返り整理を行う。

| No. | Status | File | タイトル & コンセプト | 解像度 | 活用する新機能・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 41 | [x] | `games/41_crater_artillery.rb` | **CRATER ARTILLERY** — ピクセル地形を爆破・掘削して戦うWorms風砲撃バトル（1P全8面＋2P対戦） | 480x270 | `:pixel` サーフェス＋`blend(:erase)` 地形破壊、`surface_solid?`/`surface_raycast`、4種兵器（`mouse_wheel`切替）、1P全8面＋2P対戦、`save_set` 進捗保存、`$cfg`/`$weapons`/`$stages` ハッシュ管理 |
| 42 | [x] | `games/42_lantern_survivors.rb` | **LANTERN SURVIVORS** — くり抜き2Dライトマップと消えない戦場痕で戦う暗黒サバイバーズ | 320x240 | `:gpu` サーフェス＋`blend(:erase)` 複数光源ライトマップ、別 `:gpu` サーフェスへの永続スライム痕・足跡蓄積、`save_set` 恒久強化、`$cfg`/`$enemies`/`$meta_upgrades` ハッシュ管理 |
| 43 | [x] | `games/43_ink_turf_arena.rb` | **INK TURF ARENA** — 床を塗って潜伏加速しリアルタイム面積％を競うスプラッシュ陣取り（1P/2P） | 320x240 | `:pixel` 床サーフェス塗り、`surface_pget` 足元インク判定＆潜伏加速、`surface_count` リアルタイム塗り率集計、1P(2v2)＆2P(`btn(..., 1)`)対戦、`save_set` 3種ブキ解放、`$cfg`/`$weapons` ハッシュ管理 |
| 44 | [x] | `games/44_micro_factory.rb` | **MICRO FACTORY** — コンベア配線と精錬・組立で自動生産ラインを築く工場建設シム | 480x270 | `save_set` による工場グリッド・GOLD・出荷数・速度Lv自動保存、`mouse_wheel` 設備回転、`show_cursor(false)` 設計図カーソル、日本語 `outline` UI、`$cfg`/`$machines`/`$items` ハッシュ管理 |
| 45 | [x] | `games/45_cyber_disc_duel.rb` | **CYBER DISC DUEL** — カーブ＆壁反射と必殺シュートで競う高速フライングディスク（1P杯/2P対戦） | 320x240 | `btn(..., 0/1)`＋`gamepad_count` 1P(4ライバル杯)＆2P対戦、`:gpu` サーフェスのコート焦げ跡デカール、`print_text(..., :center, 0)` 演出、`save_set` 記録、`$cfg`/`$rivals` ハッシュ管理 |
| 46 | [x] | `games/46_falling_sand_dx.rb` | **FALLING SAND LAB DX** — 【22進化版】10元素ピクセル反応パズル（全10面）＆作品セーブ対応ラボ | 320x240 | `:pixel` サーフェス＋`surface_swap`/`surface_pget`/`surface_count`（ビーカー充填判定）、10元素反応、全10面パズル＋3枠RLE作品セーブ、`mouse_wheel` ブラシ調整、`$cfg`/`$elements`/`$puzzles` ハッシュ管理 |
| 47 | [x] | `games/47_picross_atelier.rb` | **PICROSS ATELIER** — ロジックを解くと動くドット絵が完成するお絵かきパズル＆永続画廊（全16作） | 480x270 | `text_width`＋`:right`/`:center` ヒント数字整列、`save_set` 途中経過オートセーブ＆全16作品の永続ギャラリー展示、`mouse_wheel` ツール切替、`$cfg`/`$puzzles` ハッシュ管理 |
| 48 | [x] | `games/48_fishing_odyssey_dx.rb` | **FISHING ODYSSEY DX** — 【18進化版】4海域×水中ライト演出で全20種の永続魚図鑑を埋める釣りRPG | 480x270 | `save_set` による全20種魚図鑑（最大寸・王冠）・竿Lv・海域解放の永続保存、夜港・深海の `:gpu` `blend(:erase)` 集魚灯ライトマップ、`mouse_wheel` リール巻き対応、`$cfg`/`$seas`/`$fish_db` ハッシュ管理 |
| 49 | [x] | `games/49_abyssal_driller.rb` | **ABYSSAL DRILLER** — 縦1160pxのピクセル地層を掘り進め1000mの最深部コアを目指す地底採掘アクション | 320x240 | 大型 `:pixel` サーフェス掘削＆落石判定（`surface_circle_solid?`）、深度に応じた `:gpu` ヘッドライト＆発煙筒ライトマップ、`save_set` ドリル・燃料・ライト・ジェット恒久強化、`$cfg`/`$ores`/`$upgrades` ハッシュ管理 |
| 50 | [x] | `games/50_titan_colosseum.rb` | **TITAN COLOSSEUM** — 50本記念・戦場に傷跡が刻まれる全5体の巨大タイタン討伐レイド（1P/2P協力） | 480x270 | `:gpu` アリーナ永続傷跡サーフェス＋暗転フェーズ `:gpu` ライトマップ、`show_cursor(false)` 照準、`btn(..., 1)` 2P協力レイド、`save_set` Sランク＆討伐タイム保存、`$cfg`/`$titans` ハッシュ管理 |

---

## Phase4 (51-60) 2026-11-29

`docs/engine_feedback_phase3.md` のエンジン対応（サウンド合成＆再生 `sfx`/`music`/`tone`/`master_vol`/`@SFX`/`@MUSIC`、`draw_surface` の `scale:`/`rot:` 拡大・回転描画修正、非対話アセット検証CLI `uk spr`/`uk sfx`、および新入力API仕様 `btn(:left..)`/`btn(1..2, player)`）を最大限に活かす10本（完全新作8本＋劇的進化DX続編2本）。
Phase 3 に引き続き、**ゲームバランスやエンティティ仕様のパラメータはスクリプト冒頭の浅いハッシュテーブル（`$cfg = { ... }` 等）に集約**してライブ・ホットリロード調整に対応する。
全10本完了後、`docs/games_showcase.md` への `Phase4 (51-60) 2026-11-29` 追記および `docs/engine_feedback_phase4.md` への振り返り・改善提案の記述を行う。

| No. | Status | File | タイトル & コンセプト | 解像度 | 活用する新機能・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 51 | [x] | `games/51_crypt_of_the_beat.rb` | **CRYPT OF THE BEAT** — BGMのビートに合わせて動き戦うリズム・ローグライトダンジョン | 320x240 | `@MUSIC` 3曲（通常120BPM/ボス150BPM）同期移動＆攻撃、連続ビート `sfx(..., pitch)` 音階上昇、`:gpu` `blend(:erase)` 松明ライトマップ＆床デカール、全5階層＋4種武器永続解放（`save_set`）、`$cfg`/`$weapons`/`$enemies` ハッシュ管理 |
| 52 | [x] | `games/52_echo_cavern.rb` | **ECHO CAVERN** — 3種の遺物能力を獲得して深淵遺跡を拓く探索型ミニ・メトロイドヴァニア | 320x240 | 4x3連結12部屋メトロイドヴァニア（2段ジャンプ・音波砲・フェーズダッシュ）、エリア別4曲 `@MUSIC` 切替、`draw_surface(..., scale: 3.0)` ライブミニマップ、`:gpu` 遺跡ライトマップ、`save_set` 進行保存、`$cfg`/`$areas`/`$relics`/`$enemies` ハッシュ管理 |
| 53 | [x] | `games/53_chrono_clone_lab.rb` | **CHRONO CLONE LAB** — 過去の自分の行動と音を録音・同時再生して解く時間クローン協力パズル（全10面） | 480x270 | 6秒行動録画＆多重半透明ゴースト再生、`tone` テープ巻き戻しスイープ音、クローン別ピッチ `sfx(:jump, ..., pitch)`、レーザー遮断＆A/Bスイッチ連動ドア機構、`save_set` 最少クローン★記録（全10面）、`$cfg`/`$stages` ハッシュ管理 |
| 54 | [x] | `games/54_aether_tide_command.rb` | **AETHER TIDE COMMAND** — 押し寄せる侵食流体を砲台と浄化塔で押し返す流体セルオートマトンRTS（全8面） | 480x270 | `96x54` `:pixel` 流体シミュレーションを `draw_surface(..., scale: 4.0)` で高速拡大描画、中継塔エネルギー網、`@SFX` 浄化パルス＆`@MUSIC` 戦術BGM、`mouse_wheel` 4種設備切替、`save_set` 戦績保存、`$cfg`/`$towers`/`$stages` ハッシュ管理 |
| 55 | [x] | `games/55_cyber_punch_champs.rb` | **CYBER PUNCH CHAMPS** — 敵の予備動作と固有シンセ音を見切りカウンターKOを狙う3D視点風ボクシング（全5戦） | 320x240 | `48x48` 6フレーム多段 `@SPRITE` ボクサー（`uk spr` 検証）、敵技別予兆 `@SFX`（`:telegraph_jab`/`hook`/`upper`）・ゴング `:bell`・歓声 `@SFX`、`@MUSIC` 入場＆試合曲、スターカウンター＆全5戦、`save_set` ベルト＆最速KO記録、`$cfg`/`$champs` ハッシュ管理 |
| 56 | [x] | `games/56_synth_groovebox_dx.rb` | **SYNTH GROOVEBOX DX** — 【29進化版】4ch×16ステップ作曲＆XYパッド生演奏ができるチップチューンDAWトイ | 480x270 | `tone` 8波形シーケンサー＆3種スケール固定XYシンセパッド、`@SFX` ドラムキット（kick/snare/hat）、`master_vol`/`sfx_vol` ミキサー、音反応 `:gpu` オシロスコープ＆3DワープトンネルVJ、内蔵デモ曲＋`save_set` 4スロット作曲保存 |
| 57 | [x] | `games/57_chroma_chain_duel.rb` | **CHROMA CHAIN DUEL** — 連鎖ごとに音階が駆け上がりお邪魔ジェムが降る落ち物連鎖パズルバトル（1P杯/2P対戦） | 480x270 | 4連結消去＆重力多段連鎖、`sfx(:bell, -1, 0.88, pitch)` 連鎖音階上昇、ピンチ時 `:pinch_bgm` 動的切替、`btn(..., 1)` 2P対戦＋CPU戦、`blend(:add)` 連鎖雷、`save_set` 段位・最大連鎖記録、`$cfg`/`$rivals` ハッシュ管理 |
| 58 | [x] | `games/58_hyper_rail_express.rb` | **HYPER RAIL EXPRESS** — 分岐器を切り替え複数列車を衝突させず駅へ導くリアルタイム鉄道運行パズル（全10ダイヤ＋無限） | 480x270 | ポイント切替＆貨車連結、`tone`/`@SFX` 汽笛・発車メロディ・走行リズム音、夜間ダイヤの `:gpu` 扇形前照灯ライトマップ、`mouse_wheel` 速度制御(1x-3x)、`save_set` ダイヤ★評価＆無限ベスト、`$cfg`/`$timetables` ハッシュ管理 |
| 59 | [x] | `games/59_cyber_pinball_dx.rb` | **CYBER PINBALL SYMPHONY DX** — 【09進化版】DMD電光掲示板・回転ルーレット・マルチボールBGM搭載のワイド筐体ピンボール | 480x270 | バンパー連鎖 `sfx(:bumper, ..., pitch)` 音階上昇、マルチボール突入 `@MUSIC` 動的切替、`draw_surface(..., rot:, scale:)` 中央回転ルーレット＆DMD演出、ボール軌跡 `polyline` + `blend(:add)`、`save_set` ハイスコア＆最大コンボ保存、`$cfg`/`$bumpers` ハッシュ管理 |
| 60 | [x] | `games/60_celestial_odyssey.rb` | **CELESTIAL ODYSSEY** — 60本記念・地上界と3つの神殿を巡り魔王を討つ見下ろしアクションRPG | 480x270 | 剣・弓・爆弾（`:pixel` ヒビ壁破壊）、暗闇神殿/魔王城 `:gpu` ライトマップ、`draw_surface(..., scale: 3.0)` ライブミニマップ、エリア/ボス別4曲 `@MUSIC`、日本語 `outline` UI、`save_set` 冒険セーブ＆剣強化、`$cfg`/`$zones`/`$enemies` ハッシュ管理 |

---

## Phase5 (61-70) 2026-12-04

`docs/engine_feedback_phase4.md` のエンジン対応（名前付き複数タイルマップ `@MAP :name`・オブジェクト配置 `@OBJECTS :name`・ランタイムAPI `map(:layer)`/`map_use`/`map_reset`/`map_size`/`mfind`/`map_objects`、非対話検証CLI `uk map`/`uk sfx` 4ch拍数不一致警告/`--check-only`、`USAKAME_SAVE_DIR` 対応）および**タイルマップ全面解禁・サウンド個性化6原則**を最大限に活かす10本（完全新作8本＋劇的進化DX続編2本）。
全作品でゲームバランスの浅いハッシュテーブル管理（`$cfg = { ... }` 等）を継続し、音楽ジャンル（スケール・拍子・波形・テンポ）が10本すべて異なるサウンド設計を行う。
全10本完了後、`docs/games_showcase.md` への `Phase5 (61-70) 2026-12-04` 追記および `docs/engine_feedback_phase5.md` への振り返り・改善提案の記述を行う。

| No. | Status | File | タイトル & コンセプト | 解像度 | 活用する新機能・サウンド個性・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 61 | [x] | `games/61_shinobi_scroll.rb` | **SHINOBI SCROLL** — 壁蹴り・鉤縄・手裏剣で月夜の城郭を駆ける横スクロール忍者アクション（全4幕） | 320x240 | `map(:bg_castle)` 背景装飾層＋`@MAP :act1..:act4`（壊れる障子 `mdel`・竹槍・鉤縄リング）＋`@OBJECTS` 侍/弓兵/巻物、月光 `:gpu` ライトマップ、都節・ヨナ抜き4ch BGM（`T156` `pulse12`＋小太鼓 `noise`）、`save_set` 最速＆巻物記録実装 |
| 62 | [x] | `games/62_magma_cart_rush.rb` | **MAGMA CART RUSH** — レール分岐切替とジャンプで崩落坑道を突破する炭鉱トロッコ高速アクション（全5坑道） | 320x240 | `@MAP :mine1..:mine5` 上中下レール・崩落橋 `mdel`・鉱石回収・分岐スイッチタイル＋`@OBJECTS` コウモリ、前照灯＆溶岩 `:gpu` ライトマップ、カントリーシャッフル4ch BGM（`T164` `saw`+`pulse`）、`save_set` 鉱石＆Sランク保存実装 |
| 63 | [x] | `games/63_sliding_knight_dx.rb` | **SLIDING KNIGHT DX** — 【13進化版】薄氷・矢印床・ワープ陣を滑る氷城詰めタクティクスパズル（全12面＋Undo） | 320x240 | `@MAP :stage01..:stage12`（割れる薄氷 `mset`・方向転換矢印床・ワープ陣 `mfind`・鍵扉 `mdel`）＋`@OBJECTS` 敵/宝箱＋1手戻しUndo＆即リトライ、3/4拍子クリスタルワルツ4ch BGM（`T132` `organ`+`sine`）、`save_set` ★記録実装 |
| 64 | [x] | `games/64_bomber_catacombs.rb` | **BOMBER CATACOMBS** — 誘爆チェインと遺物強化で潜る迷宮ボンバー・ローグライト（1P探索＋2P対戦） | 320x240 | `@MAP :floor1..:floor4`＋`:arena_2p`（ソフトブロック爆破 `mdel`＆火力/爆弾/速度強化出現 `mset`）、十字爆風 `blend(:add)`＆`:gpu` 焦げ跡デカール、`btn(..., 1)` 2P対戦、ファンキーブルーノート4ch BGM（`T136` `phaser`+`saw`）、`save_set` 到達階＆戦績実装 |
| 65 | [x] | `games/65_pharaoh_torch_quest.rb` | **PHARAOH TORCH QUEST** — 聖火と鏡ギミックで砂漠神殿の封印を解く見下ろし探索パズルRPG（全8室） | 320x240 | `@MAP :room01..:room08`＋`mfind(:brazier)` 全燭台点火開門・押しブロック・ひび壁爆破 `mdel`、聖火 `:gpu` `blend(:erase)` ライトマップ、フリジアン音階4ch BGM（`T112` `pulse12`＋ダラブッカ `noise`）、`save_set` 秘宝コンプ保存実装 |
| 66 | [x] | `games/66_pocket_tactics_crown.rb` | **POCKET TACTICS CROWN** — 地形効果とノックバック水没連携で勝つターン制ミニSRPG（全8章） | 480x270 | `@MAP :chap1..:chap8` 地形効果 `mget`（森/砦/山/水/溶岩＝ノックバック水没即死）＋`@OBJECTS` 部隊配置、日本語 `outline` 戦術UI、バロックマーチ4ch BGM（`T120` `organ`+`saw`）、`save_set` 制覇＆無犠牲勲章実装 |
| 67 | [x] | `games/67_tank_ricochet_dx.rb` | **TANK RICOCHET DX** — 【07進化版】レンガ破壊＆跳弾予測線で攻略する戦車バトル（全12面＋2P協力/対戦） | 480x270 | `@MAP :mission01..:mission12`＋`:versus_arena`（レンガ壁破壊 `mdel`・鋼鉄壁・水濠・地雷）＋`@OBJECTS`（砲台/重戦車/ステルス/スナイパー）、`:gpu` 履帯轍＆爆痕デカール、2P協力＆対戦、ミリタリーマーチ4ch BGM（`T140` `pulse`+`saw`）＆跳弾音階SFX、`save_set` 進捗保存実装 |
| 68 | [x] | `games/68_coral_island_farm.rb` | **CORAL ISLAND FARM** — 南の島を耕作・水やり・自動化し灯台を再建するスローライフ開拓シム | 480x270 | `@MAP :island` の開墾・水やり・成長・スプリンクラー自動化(`mfind`/`mset`)、昼夕夜サイクル＆夜間ランタン `:gpu` ライトマップ、琉球音階昼夜2曲4ch BGM（`T92`/`T80` `sine`+`tri`）、`save_set` 島マップ＆資産永続保存実装 |
| 69 | [x] | `games/69_neon_heist_grid.rb` | **NEON HEIST GRID** — 端末ハックでレーザー網を止め最上階金庫を破るサイバーステルス（全8フロア） | 320x240 | `@MAP :floor1..:floor8`（ダクト・端末 `mset` 解錠・レーザー `mdel`）＋`@OBJECTS` 警備員/カメラ/機密、`polygonfill` 視界コーン＋`:gpu` 暗闇ライトマップ、クールジャズ4ch BGM(`T124`)⇔警報BGM(`T172`)切替、`save_set` ゴースト評価保存実装 |
| 70 | [x] | `games/70_chrono_tower_70.rb` | **CHRONO TOWER 70** — 70本記念・「過去」と「未来」の双子タイルマップを切り替えて登る時空時計塔ARPG | 480x270 | 対になる `@MAP :past_1..4` ⇔ `:future_1..4` を `map_use` で瞬時切替（過去の苗木/水門操作が未来のツタ橋・水路排水へ波及）＋`map(:bg_gears)` 歯車背景層、守護者ボス戦、ゴシック4ch BGM(`organ` ⇔ `phaser` アレンジ切替)、`save_set` 冒険＆時空石コンプ保存実装 |

---

## Phase6 (71-74) 2026-12-09

`docs/engine_feedback_phase5.md`（`map_objects` `:type` シンボル化、`nil.to_i` 対応、`:"...#{}"` 禁止、自動撮影インメモリセーブ）および `docs/engine_feedback_phase5_5.md`・`.agents/skills/usakame-gamedev/SKILL.md` の**自律3フェーズ反復チューニングフロー**（3案発散＆不変条件 `uk_verify`/`check_balance` → `idle`/`mash`/`human` ボット＆`--seeds 1..20 --no-draw --stats` アブレーション調整 → `--strip`/`--strict`＆個性化4chサウンド仕上げ）で「量より面白さの完成度」を徹底追求する厳選4本。
リモート（iPhone・パッドなし）検収に対応するため、**1本完成ごとに「プレイGIF＋フィルムストリップ＋20シード統計レポート」を提示してユーザー確認を挟み**、タイトル画面にはタップ（`:mouse_l`）で起動できる **`DEMO`（`bot=human` 音付きライブ観戦）** を標準搭載する。
全4本完了後、`docs/games_showcase.md` への `Phase6 (71-74) 2026-12-09` 追記および `docs/engine_feedback_phase6.md` への振り返り・改善提案（`uk browser` スマホ用バーチャルパッド要望等を含む）の記述を行う。

| No. | Status | File | タイトル & コンセプト | 解像度 | 自律チューニング検証軸・サウンド個性・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 71 | [x] | `games/71_recall_chakram.rb` | **RECALL CHAKRAM** — 投げて引き戻す巨大チャクラム刃の往復軌道で敵群を一網打尽にする1画面剣戟アリーナ | 256x256 | 【1画面アーケード検証】1ボタンホールド展開＆離し引き戻し＋7Fずらし押しブリンク回収、`bot=human` vs `idle`/`mash` 20シードアブレーション調整、`:gpu` 斬撃痕デカール＆加算発光、スパニッシュ・フリジアン4ch BGM(`T154` `saw`+`pulse12`)、タップDEMO観戦対応実装 |
| 72 | [x] | `games/72_recoil_gunboots.rb` | **RECOIL GUNBOOTS** — 下撃ちショットガンの反動ジャンプと敵踏みリロードで遺跡縦穴を突破するガンブーツ・アクション（全6面） | 320x240 | 【ステージ制アクション手触り検証】`@MAP :stage1..:stage6`＋`@OBJECTS`（`uk_verify` 接地・埋没・バネ整合検証＆起承転結6面＋Stage 3全幅4層破壊地層）、`bot=human` vs `idle`/`mash` 20シード調整、コヨーテタイム(6F)・先行入力(7F)・ヒットストップ・加算マズル発光、ブレイクビーツ風ロック4ch BGM(`T148` `pulse`+`phaser`)、タップDEMO観戦対応実装 |
| 73 | [x] | `games/73_magnet_clockwork.rb` | **MAGNET CLOCKWORK** — N/S磁力パルスで鉄箱と自動人形を連鎖誘導する磁力からくりタクティクスパズル（全10面＋RANDOM 5＋Undo） | 320x240 | 【`uk_verify` ソルバー保証＆タップ完全操作検証】`@MAP :stage01..:stage10`＋BFS検証付き自動生成 `RANDOM 5` モード、`def uk_verify` 内で全10面の最短手数BFSソルバーを実行し可解性＆抜け道なしを機械保証、マウス/iPhoneタップ(`:mouse_l`)完全操作＋Undo＋DEMO観戦、6/8拍子トイボックス・ハープシコード4ch BGM(`T126` `pulse12`+`organ`)実装 |
| 74 | [x] | `games/74_star_diver_dx.rb` | **STAR DIVER DX** — 【06進化版】グレイズ近接倍率・3択ビルド勝率均衡・5ゾーン弾幕ボスを20シード統計で磨き上げた縦STG | 256x256 | 【過去作自律チューニング進化検証】前作 `06_star_diver.rb` を新基盤で全面刷新、グレイズ倍率＆オーバードライブ・`build=` 引数×`bot=human` 20シード統計によるビルド間勝率均等化＆空白時間排除、16-bit `@PALETTE` ドット絵＋加算レーザー発光、通常(`T160`)⇔ボス(`T174`) 4chシンセBGM動的切替、タップDEMO観戦対応実装 |

---

## Phase6.1 (75-76) 2026-12-17

`usakame-sketchbook` 上で `/usakame-gamedev` 自律開発ワークフローにより高い完成度で仕上がった2本（`parry_knight.rb` / `catch_santa.rb`）を選抜昇格し、最新のクラスベースシーン構成（`TitleScene` / `GameScene` / `EffectSystem` + `$cfg` + タップ `[ AUTO DEMO ]` + `save_set` ハイスコア保存）へ全面リファクタリングして収録。開発セッションの振り返りと改善要望を `docs/engine_feedback_phase6_1.md` に記録する。

| No. | Status | File | タイトル & コンセプト | 解像度 | 自律チューニング検証軸・サウンド個性・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 75 | [x] | `games/75_parry_knight.rb` | **PARRY KNIGHT** — ダッシュ斬りとジャストパリィ貫通反射で戦う1画面アリーナ剣戟アクション（全3ステージ） | 256x256 | `@MAP :arena`＋`@OBJECTS`、空振り硬直28F＋スタミナ制で連打最適解を排除、中央寄りソウルジェム回収でコンボ(最大x8)＆スタミナ循環、クラスベースシーン＋`EffectSystem`刷新、3ch BGM、タップ `[ AUTO DEMO ]`・`save_set` ハイスコア保存実装 |
| 76 | [x] | `games/76_catch_santa.rb` | **CATCH SANTA!** — 雪降るクリスマスの屋根の上で煙突ワープするサンタをリボン投げ縄で捕まえる屋上チェイスアクション（全3ステージ） | 256x256 | 専用背景アート `@BG :christmas_night`（`games/assets/catch_santa_bg.jpg`）＋カスタム `@PALETTE 1/2` 16×16ドット絵＋降雪パーティクル、可変ジャンプ＆すり抜け床・斜め上リボン投げ縄・ゴールデンベルブースト、クラスベースシーン＋`EffectSystem`刷新、クリスマス調3ch BGM、タップ `[ AUTO DEMO ]`・`save_set` 実装 |

---

## Phase7 (77-80) 2026-12-18

Phase 6（`docs/engine_feedback_phase6.md`）および Phase 6.1（`docs/engine_feedback_phase6_1.md`）で整備された最新自律開発フロー（クラスベースシーン構成、`uk_verify_once(scene)` / `uk_verify(scene)` / `check_balance(scene)`、`--jobs auto`、`--stop-on-event`、`time_to_first_death`、`--trace-vars @ivar`、`--capture-on`＋`--capture-pad`、`uk map --grid`、`uk browser --pad` 対応）をフル活用し、1本ずつ企画・制作・定量調整・検収して積み上げていくフェーズ。

| No. | Status | File | タイトル & コンセプト | 解像度 | 自律チューニング検証軸・サウンド個性・設計メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 77 | [x] | `games/77_tenpai_dungeon.rb` | **TENPAI DUNGEON** — スピード麻雀の手牌構築と役コンボで魔物を撃破する1人麻雀ローグライト | 480x270 | クラスベースシーン構成、`uk_verify_once(scene)` でアガリ判定（面子分解）・役計算11項目自動検証、`build=` 引数×`--seeds 1..20 --jobs auto --stop-on-event clear,dead` による3種お守りビルド間バランス調整、戦闘後3択（赤牌化・お守り強化・ドラ増設）、`--capture-on ron,yakuman,clear` 自動撮影、マウス/スマホタップ完全操作＋キーボード両対応、和風ジャズ/東洋ファンク4ch BGM＆10種 `@SFX`、タップ `[ AUTO DEMO ]`・`save_set` 実装 |
| 78 | [x] | `games/78_shisen_blitz.rb` | **SHISEN BLITZ** — 光る二角取り経路とコンボタイマー・ドラ牌延長で駆け抜ける爽快・麻雀牌二角取り（四川省） | 320x320 | 320×320正方形（スマホ縦最適）＆大型34×34牌、クラスベースシーン構成、`uk_verify_once(scene)` で二角取り経路探索（0〜2折れ判定）・盤面可解性＆手詰まり検知・金銀銅メダル判定の単体自動検証、ステージ継続コンティニュー＆金銀銅メダル（カスタムスプライト＋永続セーブ）、`bot=human` vs `idle`/`mash` の `--seeds 1..20 --jobs auto --stop-on-event clear,dead` で全5ステージ別ギミック（通常/重力落下/左寄せ/石壁/重力＋石柱）を定量調整、`polyline`+`blend(:add)` 発光経路＆`--capture-on combo5,dora_match,stage_clear` 自動撮影、マウス/スマホタップ完全操作＋キーボード両対応、中華アーケード風ペンタトニック4ch BGM（通常⇔ピンチ切替）＆コンボ音階上昇 `@SFX`、タップ `[ AUTO DEMO ]`・`save_set` 実装 |
| 79 | [x] | `games/79_search_for_santa.rb` | **SEARCH FOR SANTA** — 吹雪の夜空を食べ物で耐え抜き、一瞬だけ高速飛来するサンタクロースをジャンプで捕まえる我慢＆一撃捕獲アクション | 320x320 | 320×320正方形（上空の見晴らし＆スマホ縦最適）、方向左右＋1ボタンジャンプ（着地時44Fの雪埋まり硬直で連打待ちを禁止）、大量の吹雪で徐々に体温/HPが減少＆パラシュート食べ物3種（ココア/クッキー/チキン）で延命、複数軌道パターン5種（HIGH DASH/DIVING ARC/WAVE SLEIGH/FEINT CLIMB/SWOOP DROP）で上空を高速通過するサンタを高難度ジャンプで捕獲（ニアミス`SO CLOSE!`演出付き）、クラスベースシーン構成、`uk_verify_once(scene)` で全5種サンタ軌道×左右両方向の物理的可解性を自動検証、`bot=human` vs `idle`/`mash` の `--seeds 1..20 --jobs auto --stop-on-event clear,dead` 3回アブレーションで`idle`/`mash` 20/20全滅・捕獲0%に対し`human` 1飛来あたり捕獲率30%（平均約3.3回チャレンジ）へ定量調整、`--capture-on food_get,santa_spawn,catch_santa` 自動撮影、北欧3/4ワルツ4ch BGM＆サンタ飛来の鈴の音等10種 `@SFX`、タップ `[ PLAY ]`/`[ AUTO DEMO ]`・`uk browser --pad`・`save_set`（最速捕獲タイム＆遭遇回数）実装 |
| 80 | [x] | `games/80_hiruka_and_witch.rb` | **魔女とヒルカの旅（HIRUKA & THE WITCH）** — 剣を鍛え、魔女シルクを呼んで巨大フタビーの二葉弱点を斬る横スクロール・バディヘルプアクション（全3ステージ） | 320x240 | 剣拾い開始→ダイヤ収集＆お店で剣強化（Lv1〜Lv4）→魔女シルクチュートリアル戦後に「シルクシステム（地上Z+X同時長押し詠唱：ピンチ時回復／戦闘時スターライトレーザー／非ピンチ時は回数消費なしで攻略ヒント）」解禁→小フタビー＆48×48巨大フタビー変身ボス戦（独立二葉弱点のジャンプ斬り1.5x＋上向きポゴ跳ね vs 硬い本体1軽減）の全3ステージ構成、クラスベースシーン構成、`uk_verify_once(scene)` で全3面レイアウト＆二葉弱点ジャンプ到達性・地上非到達性を自動検証、`bot=human` vs `idle`/`mash` の `--seeds 1..20 --jobs auto --stop-on-event clear,dead` 3回アブレーションで `idle`/`mash` 20/20全滅・`weak_hits=0` に対し `human` 全3面クリア率75%（平均`weak_hits=9.55`, `silk_uses=2.80`）へ定量調整、`--capture-on` 自動撮影検証、4ch道中(Gメジャー)＆ボス(Dマイナー)BGM＋17種 `@SFX`、タップ `[ PLAY ]`/`[ AUTO DEMO ]`・`uk browser --pad`・`save_set` 実装 |

---

## Phase8 (81–) 2026-12-23 — スマホ縦持ち特化 × ポータルメダル標準対応編

Phase 7 のエンジン改善（`Array#[start, len]`、`uk check --seeds` 進捗表示、`uk export web` の `games.json` / `data-save-key` / `--portal-script` / `--portal-css`、`play.html` 上部バー固定＆`[◀ HOME]`）および `usakame-user` 側のポータルメダルシステム（`portal/medals.js`・`docs/medal_spec.md`）を前提に、**「スマホ縦持ち（iPhone 12 mini 等）で画面いっぱいに気持ちよく遊べる体験」**へ特化したゲームを制作するフェーズ。
設計指針は [docs/phase8_mobile_portrait_guide.md](docs/phase8_mobile_portrait_guide.md) に集約し、全作品で縦長／正方形解像度（`270×420`・`240×360`・`320×320` 等）、片手タップ／ドラッグ完結または縦持ち仮想パッド最適化、および `:best_medal`（銅・銀・金）＋`uk_verify_once` 単体検証を標準搭載する。

| No. | Status | File | タイトル & コンセプト | 解像度 | スマホ縦持ち操作・メダル条件・自律検証メモ |
| :---: | :---: | :--- | :--- | :---: | :--- |
| 81 | [x] | `games/81_tinsel_glide.rb` | **TINSEL GLIDE** — 聖夜の巨大クリスマスツリーを飛び回り、光の電飾を張り巡らせて頂上の星を目指す縦持ちエアリアルアクション（全3ステージ） | 270x420 | スマホ縦持ち片手タップ完結（PAD不要・タップ方向へ星屑ダッシュ・最大2チャージ・未点灯オーナメント体当たりで即回復＆バウンス＆光の電飾リンク接続・ゴールデンベル一斉点灯・ダッシュ体当たりウィスプ撃破・迫る吹雪ライン）、タイトルは大型 `[ PLAY ]` のみのシンプルUI（`bot=human` はCLI引数専用）、ポータルメダル `:best_medal`（銅=全3面クリア / 銀=42,000+ / 金=52,000+）＆ `uk_verify_once` 単体検証（全3面到達性・安全マージン・メダル境界値）、20シード検証（`idle`/`mash` 0%クリアに対し `human` 95%クリア・中央値🥈SILVER・最大🥇GOLD）、6/8拍子スレイベル付き4chクリスマスBGM＆音階上昇チャイム `@SFX` 実装 |
| 82 | [x] | `games/82_find_the_usakame.rb` | **FIND THE USAKAME!（うさかめを探せ！）** — 1,400種の内蔵ドット絵文字と専用ドット絵の大群衆から、お題のうさぎ・かめを見つけ出す v1.0 フラッグシップ群衆観察＆発見アクション（全5ステージ×2ラウンド） | 320x240 | 外部アセットゼロの1ファイル完結フラッグシップ作品。カスタム `@PALETTE 1..3`＋2フレーム `@SPRITE`（`:usagi` / `:usagi_cool` / `:usagi_sleep` / `:kame`＋赤甲羅パレットスワップ）と内蔵絵文字群衆の Squash & Stretch・Yソート描画、日英バイリンガル切替（`L`キー/`[JA/en]`/`lang=en`）、マウス・タップ＆キーボード・パッド自動切替ルーペ照準、お手つき `-3.0s`＋硬直で連打封殺、Stage 4 暗闇ライトマップ（`create_surface`+`render_to`+`blend(:erase)`＋光る目）、Stage 5 150体超サイバー宇宙フェス（`blend(:add)`）、4ch `@MUSIC` 4曲＆コンボ音階上昇 `@SFX`、`save_set` ハイスコア＆ポータルメダル `:best_medal`（銅=クリア/銀=A/金=S）、`uk_verify_once` 全10ミッション解の一意性＆矩形内保証、20シード統計調整（`bot=mash` 0% vs `bot=human` 75%クリア）実装 |

