# Usakame Games ポータル・メダル規約 (`usakame-user`)

本ドキュメントは、`usakame-user` のブラウザ版ポータル一覧（[portal/medals.js](../portal/medals.js) / [portal/medals.css](../portal/medals.css)）に獲得メダルを表示するための**コレクション共通セーブ規約**です。

> [!NOTE]
> `usakame` エンジン本体は `:best_medal` という特定キーを知らず、`uk export web` で各ゲームの `data-save-key` と `games.json` および `--portal-script` / `--portal-css` の汎用注入のみを提供します。メダルの解釈と表示はすべて `usakame-user` 側のポータル拡張で完結します。

---

## 1. セーブ規約（ゲーム側の実装ルール）

### 必須：`config(...)` に `save_id` と `save_salt` を設定する

```ruby
config(
  width: 320,
  height: 320,
  title: "MY GAME",
  save_id: "my_game_81",
  save_salt: "uk_81_xxxx"
)
```

`uk export web` がこの 2 つから `data-save-key="usakame_save:<id>:<salt>"` を自動出力します。

### メダル保存キー：`save_set(:best_medal, rank)`

過去最高ランクを上回ったときのみ更新します：

| `best_medal` の値 | 文字列エイリアス | ポータル表示 | 目安となる達成条件 |
| :---: | :--- | :--- | :--- |
| `0`（または未設定） | — | 表示なし（セーブがあれば `PLAYED`） | 未達成 |
| `1` | `"bronze"` | 🥉 `BRONZE` | 通常クリア / 初級目標達成 |
| `2` | `"silver"` | 🥈 `SILVER` | 好成績クリア / 中級目標達成 |
| `3` | `"gold"` | 🥇 `GOLD` | ノーコンティニュー・高スコア等の高難度達成 |
| `4`（オプション） | `"crown"` | 👑 `CROWN` | 隠しやり込み条件達成（別キー `save_set(:crown, true)` でも可） |

### 標準スニペット

```ruby
# 0: none, 1: bronze, 2: silver, 3: gold
def save_best_medal(rank)
  return if rank <= 0
  prev = save_get(:best_medal, 0).to_i
  save_set(:best_medal, rank) if rank > prev
end
```

---

## 2. `uk_verify_once(scene)` での単体テスト推奨

メダル判定関数（例：`evaluate_medal(...)`）を純粋関数として定義し、`uk_verify_once(scene)` 内で境界値（未クリア=0、銅=1、銀=2、金=3）を自動検証しておくことを推奨します。

```ruby
def uk_verify_once(scene)
  raise "medal none" unless evaluate_medal(false, 0, 0) == 0
  raise "medal bronze" unless evaluate_medal(true, 1, 1000) == 1
  raise "medal silver" unless evaluate_medal(true, 0, 5000) == 2
  raise "medal gold" unless evaluate_medal(true, 0, 10000) == 3
end
```

---

## 3. ローカルでのポータル結合確認コマンド

```powershell
uk export web tmp/portal_test `
  games/77_tenpai_dungeon.rb games/78_shisen_blitz.rb `
  games/79_search_for_santa.rb games/80_hiruka_and_witch.rb `
  --thumb manual `
  --portal-script portal/medals.js `
  --portal-css portal/medals.css

uk browser tmp/portal_test
```
