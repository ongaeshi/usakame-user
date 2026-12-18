# ==============================================================================
# 77. TENPAI DUNGEON
# ------------------------------------------------------------------------------
# 8枚手牌（2面子1雀頭／四対子）の手牌構築と役コンボで、残り手数内に魔物を
# 撃破するターン制1人麻雀ローグライト（全5ステージ・3種お守りビルド・3択強化）
# 480x270 / 1ファイル完結 / クラスベースシーン / 4ch和風ジャズBGM / タップ完全対応
#
# 【操作方法】
#   マウス / スマホタップ : 牌タップで打牌、ボタンタップで TSUMO / RON / RIICHI
#   ← / →              : 手牌カーソル・報酬カード選択
#   ↑ / ↓              : タイトルメニュー・ビルド切替
#   Z (ボタン1)        : 打牌 / ツモ・ロン発動 / 決定
#   X (ボタン2)        : 立直 (テンパイ時) / キャンセル・デモ終了
# ==============================================================================

config(
  width: 480,
  height: 270,
  scale: 2.0,
  title: "77. TENPAI DUNGEON",
  save_id: "tenpai_dungeon",
  save_salt: "p7g77tpd"
)

# --- Shallow Config & Balance Table ---
$cfg = {
  w: 480,
  h: 270,
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  bot: arg(:bot, :none),       # :none | :idle | :mash | :human
  build: arg(:build, :any),    # :any | :speed | :flush | :riichi
  god: arg(:god, false),

  # Damage & Scoring
  riichi_dmg_mult: 1.30,
  ron_dmg_mult: 1.25,
  base_dmg: 16,
  han_dmg: 10,
  mangan_bonus: 7,             # Extra damage per han >= 5
  yakuman_dmg: 220,

  # Turn-based pacing
  enemy_drop_every: 1,         # Enemy drops a Ron-able tile every player discard
  ron_turn_bonus: 2,           # Extra turns gained on Ron Counter
  turn_clear_score: 50,        # Score bonus per remaining turn on stage clear

  # Human bot parameters
  bot_delay_min: 6,
  bot_delay_max: 10,
  bot_miss_rate: 12            # % chance of suboptimal discard
}

# 3 Starter Charm Builds (balanced via 20-seed build= ablation)
$builds = {
  speed: {
    name: "SWIFT FAN",
    jp: "速攻の扇",
    desc: "TANYAO/PINFU +2 HAN & WIN +5 TURNS",
    col: 11,
    extra_turns: 4,
    han_bonus_yaku: [:tanyao, :pinfu, :tsumo],
    bonus_han: 2,
    dmg_mult: 1.02,
    win_turn_bonus: 5,
    riichi_turn_bonus: 0
  },
  flush: {
    name: "DRAGON SEAL",
    jp: "龍脈の印",
    desc: "HONITSU/YAKUHAI +2 HAN & DMG x1.26",
    col: 8,
    extra_turns: 4,
    han_bonus_yaku: [:honitsu, :chinitsu, :yakuhai, :chanta, :honrouto],
    bonus_han: 2,
    dmg_mult: 1.26,
    win_turn_bonus: 4,
    riichi_turn_bonus: 0
  },
  riichi: {
    name: "GAMBLER DICE",
    jp: "勝負師の賽",
    desc: "RIICHI/RON/PAIRS +2 HAN & RIICHI +4T",
    col: 12,
    extra_turns: 2,
    han_bonus_yaku: [:riichi, :ron, :toitoi, :shitoitsu, :iipeiko],
    bonus_han: 2,
    dmg_mult: 1.05,
    win_turn_bonus: 3,
    riichi_turn_bonus: 4
  }
}

$build_order = [:speed, :flush, :riichi]

# 5 Dungeon Stages (Defeat each foe within the turn limit!)
$stages = {
  1 => { name: "TILE SLIME",   jp: "牌スライム", sprite: :mob_slime,  hp: 75,  turns: 42, bg_tint: "#1F5844", is_boss: false },
  2 => { name: "BAMBOO KAPPA", jp: "竹河童",     sprite: :mob_kappa,  hp: 105, turns: 44, bg_tint: "#1C4F52", is_boss: false },
  3 => { name: "TENGU DEALER", jp: "天狗雀士",   sprite: :mob_tengu,  hp: 140, turns: 46, bg_tint: "#4E2A3C", is_boss: false },
  4 => { name: "ONI BANKER",   jp: "鬼の胴元",   sprite: :mob_oni,    hp: 180, turns: 48, bg_tint: "#4A2226", is_boss: false },
  5 => { name: "JADE DRAGON",  jp: "翡翠の龍神", sprite: :mob_dragon, hp: 230, turns: 52, bg_tint: "#1D2F5E", is_boss: true  }
}

# --- Portable Array Helpers (verify_game.py strict-clean) ---
def arr_has?(arr, val)
  arr.each { |x| return true if x == val }
  false
end

def shuffle_arr(arr)
  res = arr.dup
  i = res.size - 1
  while i > 0
    j = rand(i + 1)
    tmp = res[i]
    res[i] = res[j]
    res[j] = tmp
    i -= 1
  end
  res
end

# ==============================================================================
# MAHJONG ENGINE (8-Tile Speed Mahjong: 21 Tile Types = 1m..9m, 1s..9s, W/G/R)
# Tile IDs:
#   0..8  : Manzu 1m..9m
#   9..17 : Souzu 1s..9s
#   18    : Haku (White Dragon)
#   19    : Hatsu (Green Dragon)
#   20    : Chun (Red Dragon)
# Tile Object: { id: 0..20, red: true/false }
# ==============================================================================
module MahjongEngine
  KANJI_NUMS = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
  GREEN_TILES = [10, 11, 12, 14, 16, 19] # 2s, 3s, 4s, 6s, 8s, Hatsu

  def self.tile_suit(id)
    return :man if id >= 0 && id <= 8
    return :sou if id >= 9 && id <= 17
    :dragon
  end

  def self.tile_num(id)
    return id + 1 if id >= 0 && id <= 8
    return id - 8 if id >= 9 && id <= 17
    0
  end

  def self.terminal?(id)
    id == 0 || id == 8 || id == 9 || id == 17
  end

  def self.honor?(id)
    id >= 18 && id <= 20
  end

  def self.yaochu?(id)
    terminal?(id) || honor?(id)
  end

  def self.simple?(id)
    !yaochu?(id)
  end

  def self.next_dora(indicator_id)
    return (indicator_id == 8 ? 0 : indicator_id + 1) if indicator_id <= 8
    return (indicator_id == 17 ? 9 : indicator_id + 1) if indicator_id <= 17
    return 19 if indicator_id == 18
    return 20 if indicator_id == 19
    18
  end

  def self.tile_label(id)
    return "#{id + 1}m" if id <= 8
    return "#{id - 8}s" if id <= 17
    return "Wh" if id == 18
    return "Gr" if id == 19
    "Rd"
  end

  # Count array of length 21 from array of tile hashes or integers
  def self.to_counts(tiles)
    c = Array.new(21, 0)
    tiles.each do |t|
      id = t.is_a?(Hash) ? t[:id] : t
      c[id] += 1 if id >= 0 && id < 21
    end
    c
  end

  # Decompose 8 tiles into all valid standard decompositions (2 melds + 1 pair)
  # Each result: { pair: id, melds: [[:koutsu, id], [:shuntsu, start_id]] }
  def self.standard_decompositions(counts)
    results = []
    i = 0
    while i < 21
      if counts[i] >= 2
        counts[i] -= 2
        find_two_melds(counts, 0, [], results, i)
        counts[i] += 2
      end
      i += 1
    end
    results
  end

  def self.find_two_melds(counts, start_idx, acc, results, pair_id)
    if acc.size == 2
      # Verify all remaining counts are 0
      j = 0
      while j < 21
        return if counts[j] != 0
        j += 1
      end
      results << { pair: pair_id, melds: [acc[0], acc[1]] }
      return
    end

    # Find first non-zero tile >= start_idx
    idx = start_idx
    while idx < 21 && counts[idx] == 0
      idx += 1
    end
    return if idx >= 21

    # Try Koutsu (triplet)
    if counts[idx] >= 3
      counts[idx] -= 3
      acc.push([:koutsu, idx])
      find_two_melds(counts, idx, acc, results, pair_id)
      acc.pop
      counts[idx] += 3
    end

    # Try Shuntsu (sequence) within same suit (0..6 for Manzu, 9..15 for Souzu)
    can_seq = (idx <= 6) || (idx >= 9 && idx <= 15)
    if can_seq && counts[idx] >= 1 && counts[idx + 1] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      counts[idx + 2] -= 1
      acc.push([:shuntsu, idx])
      find_two_melds(counts, idx, acc, results, pair_id)
      acc.pop
      counts[idx] += 1
      counts[idx + 1] += 1
      counts[idx + 2] += 1
    end
  end

  # Check Shitoitsu (4 distinct pairs)
  def self.shitoitsu?(counts)
    pairs = 0
    i = 0
    while i < 21
      return false if counts[i] != 0 && counts[i] != 2
      pairs += 1 if counts[i] == 2
      i += 1
    end
    pairs == 4
  end

  # Fast zero-allocation check for 2 melds remaining in counts
  def self.has_two_melds?(counts, start_idx, found)
    idx = start_idx
    while idx < 21 && counts[idx] == 0
      idx += 1
    end
    return found == 2 if idx >= 21
    return false if found >= 2

    if counts[idx] >= 3
      counts[idx] -= 3
      ok = has_two_melds?(counts, idx, found + 1)
      counts[idx] += 3
      return true if ok
    end

    can_seq = (idx <= 6) || (idx >= 9 && idx <= 15)
    if can_seq && counts[idx] >= 1 && counts[idx + 1] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      counts[idx + 2] -= 1
      ok = has_two_melds?(counts, idx, found + 1)
      counts[idx] += 1
      counts[idx + 1] += 1
      counts[idx + 2] += 1
      return true if ok
    end
    false
  end

  def self.can_win_counts?(counts)
    return true if shitoitsu?(counts)
    i = 0
    while i < 21
      if counts[i] >= 2
        counts[i] -= 2
        ok = has_two_melds?(counts, 0, 0)
        counts[i] += 2
        return true if ok
      end
      i += 1
    end
    false
  end

  # Fast check whether 8 tiles form a winning hand
  def self.can_win?(tiles)
    return false if tiles.size != 8
    can_win_counts?(to_counts(tiles))
  end

  # Find all winning wait tile IDs (0..20) for a 7-tile hand (pruned to candidate neighbors)
  def self.tenpai_waits(tiles7)
    return [] if tiles7.size != 7
    counts = to_counts(tiles7)
    waits = []
    id = 0
    while id < 21
      if counts[id] < 4
        # Only test tiles that touch an existing tile in hand
        near = counts[id] > 0
        if !near && id <= 8
          near = (id > 0 && counts[id - 1] > 0) || (id < 8 && counts[id + 1] > 0)
        elsif !near && id >= 9 && id <= 17
          near = (id > 9 && counts[id - 1] > 0) || (id < 17 && counts[id + 1] > 0)
        end
        if near
          counts[id] += 1
          waits << id if can_win_counts?(counts)
          counts[id] -= 1
        end
      end
      id += 1
    end
    waits
  end

  # Evaluate best Yaku & Han for a winning 8-tile hand
  # opts: { tsumo:, ron:, riichi:, ippatsu:, dora_ids: [], build_key:, charm_lv: }
  def self.evaluate_hand(tiles, opts = {})
    return nil if tiles.size != 8
    counts = to_counts(tiles)
    decomps = standard_decompositions(counts)
    is_4pairs = shitoitsu?(counts)
    return nil if decomps.empty? && !is_4pairs

    dora_ids = opts[:dora_ids] || []
    dora_count = 0
    red_count = 0
    tiles.each do |t|
      tid = t.is_a?(Hash) ? t[:id] : t
      dora_ids.each { |did| dora_count += 1 if tid == did }
      red_count += 1 if t.is_a?(Hash) && t[:red]
    end

    # Global hand properties (independent of decomposition)
    all_simples = true
    all_yaochu = true
    all_terminals = true
    all_dragons = true
    all_green = true
    has_man = false
    has_sou = false
    has_dragon = false

    tiles.each do |t|
      tid = t.is_a?(Hash) ? t[:id] : t
      all_simples = false unless simple?(tid)
      all_yaochu = false unless yaochu?(tid)
      all_terminals = false unless terminal?(tid)
      all_dragons = false unless honor?(tid)
      all_green = false unless arr_has?(GREEN_TILES, tid)
      s = tile_suit(tid)
      has_man = true if s == :man
      has_sou = true if s == :sou
      has_dragon = true if s == :dragon
    end

    is_chinitsu = (has_man && !has_sou && !has_dragon) || (has_sou && !has_man && !has_dragon)
    is_honitsu = !is_chinitsu && ((has_man && !has_sou && has_dragon) || (has_sou && !has_man && has_dragon))

    # Build candidates from each decomposition + shitoitsu
    candidates = []

    decomps.each do |dec|
      yaku = []
      han = 0
      yakuman = false

      # Check Yakuman first
      if all_dragons
        yaku << [:daisangen, "DAISANGEN", 8]
        han += 8
        yakuman = true
      elsif all_terminals
        yaku << [:chinrouto, "CHINROUTO", 8]
        han += 8
        yakuman = true
      elsif all_green
        yaku << [:ryuuiisou, "RYUUIISOU", 8]
        han += 8
        yakuman = true
      end

      unless yakuman
        m0 = dec[:melds][0]
        m1 = dec[:melds][1]
        pair_id = dec[:pair]

        if opts[:riichi]
          yaku << [:riichi, "RIICHI", 2]
          han += 2
          if opts[:ippatsu]
            yaku << [:ippatsu, "IPPATSU", 1]
            han += 1
          end
        end

        if opts[:ron]
          yaku << [:ron, "RON COUNTER", 1]
          han += 1
        elsif opts[:tsumo]
          yaku << [:tsumo, "TSUMO", 1]
          han += 1
        end

        if all_simples
          yaku << [:tanyao, "TANYAO", 1]
          han += 1
        end

        if m0[0] == :shuntsu && m1[0] == :shuntsu
          if !honor?(pair_id)
            yaku << [:pinfu, "PINFU", 1]
            han += 1
          end
          if m0[1] == m1[1]
            yaku << [:iipeiko, "IIPEIKO", 2]
            han += 2
          end
        end

        if m0[0] == :koutsu && m1[0] == :koutsu
          yaku << [:toitoi, "TOITOI", 2]
          han += 2
        end

        # Yakuhai (Dragon triplets)
        dragon_trips = 0
        dragon_trips += 1 if m0[0] == :koutsu && honor?(m0[1])
        dragon_trips += 1 if m1[0] == :koutsu && honor?(m1[1])
        if dragon_trips > 0
          yaku << [:yakuhai, dragon_trips > 1 ? "YAKUHAI x2" : "YAKUHAI", dragon_trips]
          han += dragon_trips
        end

        # Honrouto vs Chanta
        if all_yaochu
          yaku << [:honrouto, "HONROUTO", 3]
          han += 3
        elsif (m0[0] == :shuntsu || m1[0] == :shuntsu) && yaochu?(pair_id)
          m0_ok = meld_has_yaochu?(m0)
          m1_ok = meld_has_yaochu?(m1)
          if m0_ok && m1_ok
            yaku << [:chanta, "CHANTA", 2]
            han += 2
          end
        end

        if is_chinitsu
          yaku << [:chinitsu, "CHINITSU", 4]
          han += 4
        elsif is_honitsu
          yaku << [:honitsu, "HONITSU", 2]
          han += 2
        end
      end

      candidates << finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
    end

    if is_4pairs
      yaku = []
      han = 0
      yakuman = false

      if all_terminals
        yaku << [:chinrouto, "CHINROUTO", 8]
        han += 8
        yakuman = true
      elsif all_green
        yaku << [:ryuuiisou, "RYUUIISOU", 8]
        han += 8
        yakuman = true
      end

      unless yakuman
        yaku << [:shitoitsu, "4 PAIRS", 2]
        han += 2
        if opts[:riichi]
          yaku << [:riichi, "RIICHI", 2]
          han += 2
          if opts[:ippatsu]
            yaku << [:ippatsu, "IPPATSU", 1]
            han += 1
          end
        end
        if opts[:ron]
          yaku << [:ron, "RON COUNTER", 1]
          han += 1
        elsif opts[:tsumo]
          yaku << [:tsumo, "TSUMO", 1]
          han += 1
        end
        if all_simples
          yaku << [:tanyao, "TANYAO", 1]
          han += 1
        end
        if all_yaochu
          yaku << [:honrouto, "HONROUTO", 3]
          han += 3
        end
        if is_chinitsu
          yaku << [:chinitsu, "CHINITSU", 4]
          han += 4
        elsif is_honitsu
          yaku << [:honitsu, "HONITSU", 2]
          han += 2
        end
      end

      candidates << finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
    end

    best = candidates[0]
    candidates.each do |cand|
      best = cand if cand[:han] > best[:han]
    end
    best
  end

  def self.meld_has_yaochu?(meld)
    if meld[0] == :koutsu
      yaochu?(meld[1])
    else
      # Sequence start 0 (1-2-3), 6 (7-8-9), 9 (1s-2s-3s), 15 (7s-8s-9s)
      s = meld[1]
      s == 0 || s == 6 || s == 9 || s == 15
    end
  end

  def self.finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
    # Charm / Build bonus han
    build_key = opts[:build_key]
    charm_lv = opts[:charm_lv] || 1
    if build_key && !$builds[build_key].nil? && !yakuman
      b = $builds[build_key]
      matched = false
      yaku.each do |yk|
        if arr_has?(b[:han_bonus_yaku], yk[0])
          matched = true
          break
        end
      end
      if matched
        bonus = b[:bonus_han] + (charm_lv - 1)
        yaku << [:charm, "#{b[:name]}", bonus]
        han += bonus
      elsif charm_lv > 1
        bonus = charm_lv - 1
        yaku << [:charm, "CHARM LV#{charm_lv}", bonus]
        han += bonus
      end
    end

    if dora_count > 0 && !yakuman
      yaku << [:dora, "DORA x#{dora_count}", dora_count]
      han += dora_count
    end
    if red_count > 0 && !yakuman
      yaku << [:red, "RED5 x#{red_count}", red_count]
      han += red_count
    end

    # Ensure at least 1 han for any valid completed hand
    if han <= 0
      yaku << [:complete, "HAND", 1]
      han = 1
    end

    { yaku: yaku, han: han, yakuman: yakuman }
  end

  # Heuristic hand value for a 7-tile hand (uses precomputed waits when provided)
  def self.score_seven_tiles(tiles7, build_key, dora_ids, pre_waits = nil)
    waits = pre_waits.nil? ? tenpai_waits(tiles7) : pre_waits
    if !waits.empty?
      # Tenpai! Strongly reward more waits + dora/red + build affinity
      sc = 1000 + waits.size * 90
      tiles7.each do |t|
        sc += 28 if t[:red]
        dora_ids.each { |d| sc += 25 if t[:id] == d }
      end
      sc += build_synergy_score(tiles7, build_key)
      return sc
    end

    counts = to_counts(tiles7)
    # Count melds, pairs, and proto-melds (adjacent tiles)
    melds = 0
    pairs = 0
    taatsu = 0
    # Copy counts to greedily extract melds
    c = counts.dup

    # Extract triplets
    i = 0
    while i < 21
      if c[i] >= 3
        c[i] -= 3
        melds += 1
      end
      i += 1
    end
    # Extract sequences
    i = 0
    while i < 16
      if (i <= 6 || (i >= 9 && i <= 15))
        while c[i] >= 1 && c[i + 1] >= 1 && c[i + 2] >= 1
          c[i] -= 1
          c[i + 1] -= 1
          c[i + 2] -= 1
          melds += 1
        end
      end
      i += 1
    end
    # Extract pairs
    i = 0
    while i < 21
      if c[i] >= 2
        c[i] -= 2
        pairs += 1
      end
      i += 1
    end
    # Extract adjacent / gap-1 proto-melds
    i = 0
    while i < 17
      if (i <= 7 || (i >= 9 && i <= 16)) && c[i] >= 1 && c[i + 1] >= 1
        c[i] -= 1
        c[i + 1] -= 1
        taatsu += 2
      elsif (i <= 6 || (i >= 9 && i <= 15)) && c[i] >= 1 && c[i + 2] >= 1
        c[i] -= 1
        c[i + 2] -= 1
        taatsu += 1
      end
      i += 1
    end

    # Also evaluate 4-pairs potential
    raw_pairs = 0
    counts.each { |v| raw_pairs += 1 if v >= 2 }

    sc = melds * 220 + pairs * 95 + taatsu * 42
    sc += raw_pairs * 65 if raw_pairs >= 2
    tiles7.each do |t|
      sc += 18 if t[:red]
      dora_ids.each { |d| sc += 16 if t[:id] == d }
    end
    sc += build_synergy_score(tiles7, build_key)
    sc
  end

  def self.build_synergy_score(tiles7, build_key)
    sc = 0
    if build_key == :speed
      tiles7.each { |t| sc += 12 if simple?(t[:id]) }
    elsif build_key == :flush
      man_c = 0
      sou_c = 0
      drg_c = 0
      tiles7.each do |t|
        s = tile_suit(t[:id])
        man_c += 1 if s == :man
        sou_c += 1 if s == :sou
        drg_c += 1 if s == :dragon
      end
      dom = man_c > sou_c ? man_c : sou_c
      sc += (dom + drg_c) * 8
    elsif build_key == :riichi
      c = to_counts(tiles7)
      c.each { |v| sc += 20 if v >= 2 }
    end
    sc
  end
end

# ==============================================================================
# VERIFICATION & BALANCE HOOKS (Phase 7 1-arg scene signature)
# ==============================================================================
def uk_verify_once(_scene = nil)
  # 1. Pinfu + Tsumo (1m 2m 3m 4s 5s 6s 7m 7m)
  h1 = [0, 1, 2, 12, 13, 14, 6, 6].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h1 should win" unless MahjongEngine.can_win?(h1)
  r1 = MahjongEngine.evaluate_hand(h1, { tsumo: true })
  y1 = r1[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h1 missing :pinfu (#{y1})" unless arr_has?(y1, :pinfu)
  raise "uk_verify_once: h1 missing :tsumo (#{y1})" unless arr_has?(y1, :tsumo)

  # 2. Tanyao + Iipeiko (2m 3m 4m 2m 3m 4m 5s 5s)
  h2 = [1, 2, 3, 1, 2, 3, 13, 13].map { |id| { id: id, red: false } }
  r2 = MahjongEngine.evaluate_hand(h2, { tsumo: true })
  y2 = r2[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h2 missing :tanyao" unless arr_has?(y2, :tanyao)
  raise "uk_verify_once: h2 missing :iipeiko" unless arr_has?(y2, :iipeiko)

  # 3. Toitoi + Yakuhai + Honrouto (1m x3, Haku x3, 9s x2)
  h3 = [0, 0, 0, 18, 18, 18, 17, 17].map { |id| { id: id, red: false } }
  r3 = MahjongEngine.evaluate_hand(h3, { ron: true })
  y3 = r3[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h3 missing :toitoi" unless arr_has?(y3, :toitoi)
  raise "uk_verify_once: h3 missing :yakuhai" unless arr_has?(y3, :yakuhai)
  raise "uk_verify_once: h3 missing :honrouto" unless arr_has?(y3, :honrouto)

  # 4. Shitoitsu (4 distinct pairs: 2m 2m 4m 4m 6s 6s 8s 8s)
  h4 = [1, 1, 3, 3, 14, 14, 16, 16].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h4 (4 pairs) should win" unless MahjongEngine.can_win?(h4)
  r4 = MahjongEngine.evaluate_hand(h4, { tsumo: true })
  y4 = r4[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h4 missing :shitoitsu" unless arr_has?(y4, :shitoitsu)

  # 5. Invalid 4-of-a-kind as 2 pairs (2m x4, 6s x2, 8s x2) must NOT win
  h5 = [1, 1, 1, 1, 14, 14, 16, 16].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h5 should NOT win" if MahjongEngine.can_win?(h5)

  # 6. Yakuman: DAISANGEN (Haku x3, Hatsu x3, Chun x2)
  h6 = [18, 18, 18, 19, 19, 19, 20, 20].map { |id| { id: id, red: false } }
  r6 = MahjongEngine.evaluate_hand(h6, { tsumo: true })
  raise "uk_verify_once: h6 should be yakuman" unless r6[:yakuman]

  # 7. Yakuman: CHINROUTO (1m x3, 9m x3, 1s x2)
  h7 = [0, 0, 0, 8, 8, 8, 9, 9].map { |id| { id: id, red: false } }
  r7 = MahjongEngine.evaluate_hand(h7, { tsumo: true })
  raise "uk_verify_once: h7 should be yakuman" unless r7[:yakuman]

  # 8. Yakuman: RYUUIISOU (2s 3s 4s Hatsu x3 6s x2)
  h8 = [10, 11, 12, 19, 19, 19, 14, 14].map { |id| { id: id, red: false } }
  r8 = MahjongEngine.evaluate_hand(h8, { tsumo: true })
  raise "uk_verify_once: h8 should be yakuman" unless r8[:yakuman]

  # 9. Non-winning junk hand
  h9 = [0, 2, 4, 6, 8, 10, 12, 14].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h9 should NOT win" if MahjongEngine.can_win?(h9)

  # 10. Tenpai waits check (1m 2m 3m 4s 5s 7m 7m -> waits 3s(11), 6s(14))
  t10 = [0, 1, 2, 12, 13, 6, 6].map { |id| { id: id, red: false } }
  waits10 = MahjongEngine.tenpai_waits(t10)
  raise "uk_verify_once: waits10 expected [11, 14], got #{waits10}" unless waits10 == [11, 14]

  # 11. Config & stages sanity
  raise "uk_verify_once: expected 5 stages" unless $stages.size == 5
  raise "uk_verify_once: expected 3 builds" unless $builds.size == 3
  true
end

def uk_verify(scene = nil)
  return true unless scene.is_a?(GameScene)
  raise "Invalid turns_left: #{scene.turns_left}" if scene.turns_left < 0
  raise "Invalid max_turns: #{scene.max_turns}" if scene.max_turns < 1
  raise "Invalid enemy HP: #{scene.enemy_hp}" if scene.enemy_hp < 0 || scene.enemy_hp > scene.enemy_max_hp
  raise "Invalid stage: #{scene.stage}" if scene.stage < 1 || scene.stage > 5
  raise "Invalid score: #{scene.score}" if scene.score < 0
  if scene.phase == :battle
    raise "Invalid hand size: #{scene.hand.size}" unless scene.hand.size == 7 || scene.hand.size == 8
  end
  true
end

def check_balance(scene = nil)
  return {} unless scene.is_a?(GameScene)
  avg_han = scene.total_wins > 0 ? (scene.total_han.to_f / scene.total_wins).round : 0
  {
    score: scene.score,
    stage_reached: scene.stage,
    kills: scene.total_kills,
    wins: scene.total_wins,
    rons: scene.total_rons,
    yakumans: scene.total_yakumans,
    riichis: scene.total_riichis,
    turns_used: scene.total_turns_used,
    turns_saved: scene.total_turns_saved,
    avg_han: avg_han,
    cleared: scene.cleared_all ? 1 : 0
  }
end

# ==============================================================================
# HELPERS & EFFECT SYSTEM
# ==============================================================================
def point_in_rect?(px, py, rx, ry, rw, rh)
  px >= rx && px <= (rx + rw) && py >= ry && py <= (ry + rh)
end

class EffectSystem
  attr_reader :hitstop

  def initialize
    @hitstop = 0
    @shake_timer = 0
    @shake_amt = 0
    @flash_timer = 0
    @flash_col = 7
    @particles = []
    @floats = []
  end

  def trigger_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def trigger_shake(frames, amt)
    @shake_timer = frames if frames > @shake_timer
    @shake_amt = amt if amt > @shake_amt
  end

  def trigger_flash(frames, col = 7)
    @flash_timer = frames
    @flash_col = col
  end

  def burst(x, y, col, count = 12, spd = 2.6)
    count.times do
      ang = rand * Math::PI * 2.0
      v = 0.6 + rand * spd
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * v, vy: sin(ang) * v - 0.5,
        col: col, life: 16 + rand(16), max_life: 32,
        sz: 1 + rand(3)
      }
    end
  end

  def float_text(x, y, text, col = 10, size = 8)
    @floats << { x: x.to_f, y: y.to_f, vy: -0.75, text: text, col: col, size: size, life: 48, max_life: 48 }
  end

  def update
    @hitstop -= 1 if @hitstop > 0
    if @shake_timer > 0
      @shake_timer -= 1
      @shake_amt = 0 if @shake_timer == 0
    end
    @flash_timer -= 1 if @flash_timer > 0

    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vy] += 0.08
      p[:life] -= 1
    end
    @particles.reject! { |p| p[:life] <= 0 }

    @floats.each do |f|
      f[:y] += f[:vy]
      f[:vy] *= 0.96
      f[:life] -= 1
    end
    @floats.reject! { |f| f[:life] <= 0 }
  end

  def apply_camera
    if @shake_timer > 0 && @shake_amt > 0
      a = @shake_amt
      camera(rand(-a..a), rand(-a..a))
    else
      camera(0, 0)
    end
  end

  def draw_particles
    @particles.each do |p|
      al = p[:life].to_f / p[:max_life]
      rectfill(p[:x].to_i, p[:y].to_i, p[:sz], p[:sz], p[:col], al)
    end
  end

  def draw_floats
    @floats.each do |f|
      al = f[:life] > 14 ? 1.0 : (f[:life].to_f / 14.0)
      print_text(f[:text], f[:x].to_i, f[:y].to_i, f[:col], f[:size], al, :center, 0)
    end
  end

  def draw_flash
    if @flash_timer > 0
      al = (@flash_timer.to_f / 10.0) * 0.45
      al = 0.45 if al > 0.45
      rectfill(0, 0, $cfg[:w], $cfg[:h], @flash_col, al)
    end
  end
end

# ==============================================================================
# TILE RENDERER (Crisp 42x56 hand tiles + mini tiles for river/dora/waits)
# ==============================================================================
module TileDrawer
  def self.draw_tile(tile, x, y, w = 42, h = 56, selected = false, is_dora = false, highlight_col = nil)
    id = tile.is_a?(Hash) ? tile[:id] : tile
    is_red = tile.is_a?(Hash) && tile[:red]

    # Drop shadow
    rectfill(x + 2, y + 3, w, h, 0, 0.45)

    # 3D Jade Back Bevel
    back_col = is_red ? 2 : 3
    rectfill(x, y, w, h, back_col)
    rect(x, y, w, h, 0)

    # Ivory Face
    face_col = is_red ? 15 : 7
    rectfill(x + 2, y + 3, w - 4, h - 6, face_col)

    # Dora golden shimmer border
    if is_dora
      rect(x + 1, y + 2, w - 2, h - 4, 10)
    end
    if selected
      rect(x - 1, y - 1, w + 2, h + 2, 10, 2)
    elsif highlight_col
      rect(x - 1, y - 1, w + 2, h + 2, highlight_col, 2)
    end

    suit = MahjongEngine.tile_suit(id)
    num = MahjongEngine.tile_num(id)

    if suit == :man
      # Corner index (readable at a glance)
      print_text("#{num}", x + 4, y + 4, 8, 8)
      # Big Kanji number + 万 (scales cleanly to both 48px and 56px tiles)
      k = MahjongEngine::KANJI_NUMS[num - 1]
      print_text(k, x + w / 2, y + 11, 8, 16, 1.0, :center)
      print_text("万", x + w / 2, y + h - 20, 2, 16, 1.0, :center)
    elsif suit == :sou
      col_s = (is_red || num == 1) ? 8 : 3
      print_text("#{num}s", x + 4, y + 5, col_s, 8)
      draw_bamboo_art(x + 6, y + 16, w - 12, h - 24, num, is_red)
    else
      # Dragon tiles
      if id == 18 # Haku (White Dragon)
        rect(x + 7, y + 10, w - 14, h - 20, 12, 2)
        rect(x + 10, y + 13, w - 20, h - 26, 1)
        print_text("白", x + w / 2, y + 20, 1, 16, 1.0, :center)
      elsif id == 19 # Hatsu (Green Dragon)
        print_text("發", x + w / 2, y + 19, 3, 16, 1.0, :center)
        rect(x + 6, y + 8, w - 12, h - 16, 3, 1, 0.5)
      else # Chun (Red Dragon)
        print_text("中", x + w / 2, y + 19, 8, 16, 1.0, :center)
        rect(x + 6, y + 8, w - 12, h - 16, 8, 1, 0.5)
      end
    end

    # Red Dora star badge
    if is_red
      print_text("★", x + w - 12, y + 5, 8, 8)
    elsif is_dora
      rectfill(x + w - 11, y + 4, 8, 9, 10)
      print_text("D", x + w - 10, y + 5, 0, 8)
    end
  end

  def self.draw_bamboo_art(x, y, w, h, num, is_red)
    col = is_red ? 8 : 3
    hi = is_red ? 9 : 11
    if num == 1
      # Iconic Souzu Bird / Medallion
      cx = x + w / 2
      cy = y + h / 2
      circfill(cx, cy, 10, 3)
      circfill(cx, cy, 7, 11)
      circfill(cx, cy - 2, 4, 8)
      pset(cx - 1, cy - 3, 10)
      pset(cx + 1, cy - 3, 10)
      return
    end
    # Draw crisp bamboo sticks arranged by number
    cols = num <= 3 ? num : (num <= 6 ? 3 : 3)
    rows = num <= 3 ? 1 : (num <= 6 ? 2 : 3)
    drawn = 0
    r = 0
    while r < rows
      row_count = (r == rows - 1) ? (num - drawn) : cols
      row_count = cols if row_count > cols
      stick_h = (h / rows) - 3
      stick_h = 8 if stick_h < 8
      spacing = w / (row_count + 1)
      c = 0
      while c < row_count
        sx = x + spacing * (c + 1) - 2
        sy = y + r * (stick_h + 3) + 1
        scol = (num == 5 && r == 1 && c == 0) ? 8 : col
        rectfill(sx, sy, 4, stick_h, scol)
        line(sx + 1, sy + 1, sx + 1, sy + stick_h - 2, hi)
        drawn += 1
        c += 1
      end
      r += 1
    end
  end

  def self.draw_mini_tile(tile, x, y, is_dora = false)
    id = tile.is_a?(Hash) ? tile[:id] : tile
    is_red = tile.is_a?(Hash) && tile[:red]
    w = 22
    h = 26
    rectfill(x, y, w, h, is_red ? 15 : 7)
    rect(x, y, w, h, is_dora ? 10 : 1)
    suit = MahjongEngine.tile_suit(id)
    num = MahjongEngine.tile_num(id)
    if suit == :man
      print_text("#{num}", x + w / 2, y + 3, 8, 8, 1.0, :center)
      print_text("万", x + w / 2, y + 14, 2, 8, 1.0, :center)
    elsif suit == :sou
      col = is_red ? 8 : 3
      print_text("#{num}", x + w / 2, y + 3, col, 8, 1.0, :center)
      print_text("索", x + w / 2, y + 14, col, 8, 1.0, :center)
    else
      ch = id == 18 ? "白" : (id == 19 ? "發" : "中")
      col = id == 18 ? 1 : (id == 19 ? 3 : 8)
      print_text(ch, x + w / 2, y + 9, col, 8, 1.0, :center)
    end
  end
end

# ==============================================================================
# BOT CONTROLLER (Supports :none, :idle, :mash, :human with realistic delay)
# ==============================================================================
class BotController
  def initialize(mode)
    @mode = mode
    @timer = 0
  end

  def active?
    @mode != :none
  end

  def mode
    @mode
  end

  def reset_delay
    @timer = $cfg[:bot_delay_min] + rand($cfg[:bot_delay_max] - $cfg[:bot_delay_min] + 1)
  end

  def update(scene)
    return if @mode == :none
    return if @mode == :idle

    @timer -= 1 if @timer > 0
    return if @timer > 0

    if scene.phase == :reward
      if @mode == :mash
        scene.choose_reward(0)
        @timer = 8
      else
        scene.choose_reward(scene.best_reward_for_build)
        reset_delay
      end
      return
    end

    if scene.phase == :stage_intro || scene.phase == :win_anim
      return
    end

    return unless scene.phase == :battle

    if @mode == :mash
      # Blindly mashes Z (tsumogiri on slot 7); only rarely notices win (20%)
      if (scene.can_ron_now? || scene.can_tsumo_now?) && rand(100) < 20
        scene.trigger_win!
      else
        scene.discard_at(scene.hand.size - 1)
      end
      @timer = 6
      return
    end

    # :human bot with realistic cadence & miss rate
    if scene.can_ron_now?
      scene.trigger_win!
      reset_delay
      return
    end

    if scene.can_tsumo_now?
      scene.trigger_win!
      reset_delay
      return
    end

    # If in Riichi, auto-tsumogiri slot 7 (drawn tile)
    if scene.riichi
      scene.discard_at(scene.hand.size - 1)
      reset_delay
      return
    end

    # Evaluate all 8 possible discards (single pass, no duplicate tenpai_waits)
    best_idx = 0
    best_score = -99999
    second_idx = 0
    second_score = -99999

    i = 0
    while i < scene.hand.size
      rem = []
      j = 0
      while j < scene.hand.size
        rem << scene.hand[j] if j != i
        j += 1
      end
      sc = MahjongEngine.score_seven_tiles(rem, scene.build_key, scene.dora_ids, scene.slot_waits[i])

      if sc > best_score
        second_score = best_score
        second_idx = best_idx
        best_score = sc
        best_idx = i
      elsif sc > second_score
        second_score = sc
        second_idx = i
      end
      i += 1
    end

    # Consider declaring Riichi when discarding into Tenpai
    if best_score >= 1000
      should_riichi = (scene.build_key == :riichi) || (scene.enemy_hp > 40 && rand(100) < 60)
      if should_riichi
        scene.discard_at(best_idx, true) # Discard + declare Riichi
        reset_delay
        return
      end
    end

    # Human miss rate: occasionally pick 2nd best discard
    pick = (rand(100) < $cfg[:bot_miss_rate]) ? second_idx : best_idx
    scene.discard_at(pick)
    reset_delay
  end
end

# ==============================================================================
# TITLE SCENE (Tap [PLAY] / Build Selector / Tap [AUTO DEMO])
# ==============================================================================
class TitleScene
  def initialize
    @tick = 0
    @menu_idx = 0
    @build_idx = 0
    if $cfg[:build] != :any && arr_has?($build_order, $cfg[:build])
      @build_idx = $build_order.index($cfg[:build])
    end
    @best_score = save_get("best_score", 0).to_i
    @best_stage = save_get("best_stage", 0).to_i
    @demo_tiles = [
      { id: 0, red: false }, { id: 4, red: true }, { id: 8, red: false },
      { id: 10, red: false }, { id: 13, red: true }, { id: 18, red: false },
      { id: 19, red: false }, { id: 20, red: false }
    ]
    music(:bgm_main, true, 0.55)
  end

  def update
    @tick += 1

    # Keyboard navigation
    if btnp(:up)
      @menu_idx = (@menu_idx - 1) % 3
      sfx(:select, -1, 0.7)
    elsif btnp(:down)
      @menu_idx = (@menu_idx + 1) % 3
      sfx(:select, -1, 0.7)
    elsif btnp(:left)
      @build_idx = (@build_idx - 1) % 3
      sfx(:tile_click, -1, 0.75)
    elsif btnp(:right)
      @build_idx = (@build_idx + 1) % 3
      sfx(:tile_click, -1, 0.75)
    end

    if btnp(1)
      if @menu_idx == 0
        start_game(:none)
      elsif @menu_idx == 1
        @build_idx = (@build_idx + 1) % 3
        sfx(:tile_click, -1, 0.75)
      else
        start_game(:human)
      end
      return
    end

    if btnp(2)
      start_game(:human)
      return
    end

    # Mouse / Touch tap controls
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      # Build cards (3 cards at y=116..158)
      i = 0
      while i < 3
        bx = 36 + i * 140
        if point_in_rect?(mx, my, bx, 114, 128, 44)
          @build_idx = i
          sfx(:tile_click, -1, 0.8)
          return
        end
        i += 1
      end
      # [ PLAY ] button
      if point_in_rect?(mx, my, 92, 174, 138, 30)
        start_game(:none)
        return
      end
      # [ AUTO DEMO ] button
      if point_in_rect?(mx, my, 250, 174, 138, 30)
        start_game(:human)
        return
      end
    end
  end

  def start_game(bot_mode)
    sfx(:riichi, -1, 0.85)
    bkey = $build_order[@build_idx]
    run GameScene.new($cfg[:stage], bot_mode, bkey)
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.48, tint: "#1C5642")

    # Ornate parlor frame
    rect(8, 8, 464, 254, 9, 2, 0.75)
    rect(12, 12, 456, 246, 10, 1, 0.45)

    # Floating decorative tiles along bottom
    i = 0
    while i < @demo_tiles.size
      tx = 64 + i * 46
      ty = 216 + (sin(@tick * 0.06 + i * 0.7) * 4.0).to_i
      TileDrawer.draw_tile(@demo_tiles[i], tx, ty, 38, 48, false, i == 4)
      i += 1
    end

    # Hero & Dragon flanking title
    spr(:hero, 44, 34, false, nil, 0.0, 1.5)
    spr(:mob_dragon, 388, 34, true, nil, 0.0, 1.5)

    # Title Logo
    print_text("TENPAI DUNGEON", 240, 28, 10, 16, 1.0, :center, 0)
    print_text("TURN-BASED MAHJONG ROGUELITE", 240, 52, 7, 8, 1.0, :center, 0)
    print_text("DEFEAT EACH FOE WITHIN THE TURN LIMIT!", 240, 68, 11, 8, 1.0, :center, 0)

    # Best record badge
    if @best_score > 0
      print_text("BEST: #{@best_score}  MAX STAGE: #{@best_stage}/5", 240, 84, 15, 8, 1.0, :center, 0)
    else
      print_text("SELECT YOUR CHARM BUILD (←/→ OR TAP)", 240, 84, 6, 8, 1.0, :center, 0)
    end

    # 3 Charm Build Cards
    i = 0
    while i < 3
      bkey = $build_order[i]
      b = $builds[bkey]
      bx = 36 + i * 140
      by = 114
      sel = (i == @build_idx)
      rectfill(bx, by, 128, 44, sel ? 1 : 0, 0.88)
      rect(bx, by, 128, 44, sel ? 10 : 5, sel ? 2 : 1)
      print_text(b[:name], bx + 64, by + 6, sel ? 10 : b[:col], 8, 1.0, :center, 0)
      print_text(b[:jp], bx + 64, by + 18, 7, 8, 1.0, :center)
      short_d = bkey == :speed ? "TANYAO+2 / WIN+5T" : (bkey == :flush ? "FLUSH+2 / DMG x1.2" : "RIICHI+2 / +4T")
      print_text(short_d, bx + 64, by + 31, 6, 8, 1.0, :center)
      i += 1
    end

    # [ PLAY ] Button (High duty-cycle blink, never invisible!)
    play_sel = (@menu_idx == 0)
    play_col = ((@tick % 40) < 30) ? 10 : 9
    rectfill(92, 174, 138, 30, play_sel ? 3 : 1, 0.92)
    rect(92, 174, 138, 30, play_sel ? play_col : 6, 2)
    print_text("[ PLAY ]", 161, 185, play_sel ? 7 : 6, 8, 1.0, :center, 0)

    # [ AUTO DEMO ] Button
    demo_sel = (@menu_idx == 2)
    rectfill(250, 174, 138, 30, demo_sel ? 2 : 1, 0.92)
    rect(250, 174, 138, 30, demo_sel ? 14 : 12, 2)
    print_text("[ AUTO DEMO ]", 319, 185, demo_sel ? 10 : 12, 8, 1.0, :center, 0)

    # Subtle bottom control hint (kept inside safe margin)
    print_text("Z:PLAY  X:DEMO  TAP SUPPORTED", 240, 100, 6, 8, 0.9, :center, 0)
  end
end

# ==============================================================================
# GAME SCENE (5-Stage Turn-Based Mahjong Roguelite)
# ==============================================================================
class GameScene
  attr_reader :stage, :turns_left, :max_turns, :enemy_hp, :enemy_max_hp, :score, :frame
  attr_reader :phase, :hand, :riichi, :build_key, :dora_ids, :slot_waits
  attr_reader :total_kills, :total_wins, :total_rons, :total_yakumans
  attr_reader :total_riichis, :total_turns_used, :total_turns_saved, :total_han, :cleared_all

  def initialize(start_stage = 1, bot_mode = :none, build_key = :any)
    @stage = start_stage < 1 ? 1 : (start_stage > 5 ? 5 : start_stage)
    @bot = BotController.new(bot_mode)
    @demo_mode = (bot_mode == :human && $cfg[:scene] != :play)

    if build_key == :any || $builds[build_key].nil?
      @build_key = $build_order[rand(3)]
    else
      @build_key = build_key
    end
    @charm_lv = 1
    @extra_reds = 0
    @extra_doras = 0
    @bonus_max_turns = 0

    @max_turns = 16
    @turns_left = 16
    @score = 0
    @frame = 0

    # Stats for check_balance
    @total_kills = 0
    @total_wins = 0
    @total_rons = 0
    @total_yakumans = 0
    @total_riichis = 0
    @total_turns_used = 0
    @total_turns_saved = 0
    @total_han = 0
    @cleared_all = false

    @fx = EffectSystem.new
    @cursor = 7
    @reward_cursor = 0
    @rewards = []
    @phase = :battle
    @phase_timer = 0
    @hero_lunge = 0
    @hero_flash = 0
    @enemy_lunge = 0
    @enemy_flash = 0

    @last_win_info = nil
    @win_banner_timer = 0

    setup_stage(@stage)
    play_stage_music
  end

  def play_stage_music
    st = $stages[@stage]
    if st[:is_boss]
      music(:bgm_boss, true, 0.58)
    else
      music(:bgm_main, true, 0.55)
    end
  end

  def setup_stage(st_num)
    @stage = st_num
    st = $stages[@stage]
    @enemy_name = st[:name]
    @enemy_jp = st[:jp]
    @enemy_sprite = st[:sprite]
    @enemy_max_hp = st[:hp]
    @enemy_hp = st[:hp]
    @max_turns = st[:turns] + ($builds[@build_key][:extra_turns] || 0) + @bonus_max_turns
    @turns_left = @max_turns
    @bg_tint = st[:bg_tint]

    @discards_since_drop = 0
    @enemy_tile = nil

    start_new_hand
    @phase = :battle
    @phase_timer = 0
  end

  def build_deck
    deck = []
    id = 0
    while id < 21
      copy = 0
      while copy < 4
        # Standard Red 5s (one 5m id=4, one 5s id=13) + extra reds from rewards
        is_red = ((id == 4 || id == 13) && copy == 0)
        deck << { id: id, red: is_red }
        copy += 1
      end
      id += 1
    end
    # Apply extra Red Tile Infusions from rewards (to 5m/5s/3m/7m/3s/7s)
    red_targets = [4, 13, 2, 6, 11, 15]
    added = 0
    deck.each do |t|
      break if added >= @extra_reds
      if !t[:red] && arr_has?(red_targets, t[:id])
        t[:red] = true
        added += 1
      end
    end
    shuffle_arr(deck)
  end

  def start_new_hand
    @deck = build_deck
    @river = []
    @riichi = false
    @riichi_turns = 0
    @enemy_tile = nil

    # Dora indicators (1 + extra_doras)
    @dora_indicators = []
    @dora_ids = []
    d_count = 1 + @extra_doras
    d_count = 3 if d_count > 3
    d_count.times do
      ind = @deck.pop
      @dora_indicators << ind
      @dora_ids << MahjongEngine.next_dora(ind[:id])
    end

    # Deal 7 sorted tiles + 1 drawn tile
    @hand = []
    7.times { @hand << @deck.pop }
    sort_hand_seven!
    @hand << @deck.pop
    @cursor = 7
    recompute_hand_state
  end

  def sort_hand_seven!
    # Sort first 7 tiles by tile id, keeping slot 7 (drawn tile) separate if size == 8
    if @hand.size == 8
      drawn = @hand.pop
      @hand.sort_by! { |t| t[:id] * 2 + (t[:red] ? 1 : 0) }
      @hand << drawn
    else
      @hand.sort_by! { |t| t[:id] * 2 + (t[:red] ? 1 : 0) }
    end
  end

  def recompute_hand_state
    @can_tsumo = MahjongEngine.can_win?(@hand)
    @current_waits = @hand.size >= 7 ? MahjongEngine.tenpai_waits(@hand.take(7)) : []
    @tenpai_discards = []
    @slot_waits = Array.new(8) { [] }
    @best_waits = @current_waits
    if !@riichi && @hand.size == 8
      i = 0
      while i < 8
        rem = []
        j = 0
        while j < 8
          rem << @hand[j] if j != i
          j += 1
        end
        w = MahjongEngine.tenpai_waits(rem)
        @slot_waits[i] = w
        if !w.empty?
          @tenpai_discards << i
          @best_waits = w if w.size > @best_waits.size
        end
        i += 1
      end
    end
  end

  def can_tsumo_now?
    @phase == :battle && @can_tsumo
  end

  def can_ron_now?
    @phase == :battle && !@enemy_tile.nil? && arr_has?(@current_waits, @enemy_tile[:id])
  end

  def can_declare_riichi?
    @phase == :battle && !@riichi && !@tenpai_discards.empty? && @turns_left > 0
  end

  def discard_at(idx, declare_riichi = false)
    return unless @phase == :battle
    return if idx < 0 || idx >= @hand.size

    # At 0 turns left (Haitei/Houtei last chance): prevent accidental discard if win is available
    if @turns_left <= 0
      if !@bot.active? && (can_ron_now? || can_tsumo_now?)
        sfx(:select, -1, 0.7)
        return
      end
      trigger_out_of_turns!
      return
    end

    # If already in Riichi, force discarding drawn tile (slot 7)
    idx = @hand.size - 1 if @riichi

    tile = @hand.delete_at(idx)
    @river << tile
    @river.shift if @river.size > 12

    # Consume 1 turn (unless god mode)
    unless $cfg[:god]
      @turns_left -= 1
      @turns_left = 0 if @turns_left < 0
    end
    @total_turns_used += 1

    # Sort remaining 7 tiles
    @hand.sort_by! { |t| t[:id] * 2 + (t[:red] ? 1 : 0) }

    # Check if player declared Riichi on this discard
    if declare_riichi && !@riichi
      waits = MahjongEngine.tenpai_waits(@hand)
      if !waits.empty?
        @riichi = true
        @riichi_turns = 0
        @total_riichis += 1
        rt_bonus = $builds[@build_key][:riichi_turn_bonus] || 0
        if rt_bonus > 0
          @turns_left += rt_bonus
          @fx.float_text(68, 36, "+#{rt_bonus} TURNS", 12, 8)
        end
        sfx(:riichi, -1, 0.9)
        @fx.trigger_flash(6, 12)
        @fx.burst(68, 80, 12, 16, 2.5)
        @fx.float_text(68, 52, "RIICHI!", 12, 16)
        trace_event(:riichi, { stage: @stage, waits: waits.size, turns_left: @turns_left })
      end
    elsif @riichi
      @riichi_turns += 1
    end

    sfx(:tile_click, -1, 0.75)

    # Reshuffle wall if low
    if @deck.size < 4
      @deck = build_deck
    end

    # Enemy drops a tile -> Ron opportunity stays open until next discard!
    @discards_since_drop += 1
    if @discards_since_drop >= $cfg[:enemy_drop_every]
      @discards_since_drop = 0
      @enemy_tile = @deck.pop
    end

    # Draw new tile into slot 7
    @hand << @deck.pop
    @cursor = 7 if @cursor >= @hand.size
    recompute_hand_state

    if can_ron_now? || can_tsumo_now?
      sfx(:tsumo, -1, 0.85)
    elsif @turns_left <= 0
      # No turns left and cannot win on the final draw -> Out of Turns!
      trigger_out_of_turns!
    end
  end

  def trigger_win!
    return unless @phase == :battle
    is_ron = can_ron_now?
    is_tsumo = !is_ron && can_tsumo_now?
    return unless is_ron || is_tsumo

    win_tiles = is_ron ? (@hand.take(7) + [@enemy_tile]) : @hand.dup
    res = MahjongEngine.evaluate_hand(win_tiles, {
      tsumo: is_tsumo,
      ron: is_ron,
      riichi: @riichi,
      ippatsu: @riichi && @riichi_turns <= 2,
      dora_ids: @dora_ids,
      build_key: @build_key,
      charm_lv: @charm_lv
    })
    return if res.nil?

    han = res[:han]
    yakuman = res[:yakuman]

    if yakuman
      dmg = $cfg[:yakuman_dmg]
    else
      dmg = $cfg[:base_dmg] + han * $cfg[:han_dmg]
      dmg += (han - 4) * $cfg[:mangan_bonus] if han >= 5
    end

    dmg = (dmg * $builds[@build_key][:dmg_mult]).to_i
    dmg = (dmg * $cfg[:riichi_dmg_mult]).to_i if @riichi && !yakuman
    dmg = (dmg * $cfg[:ron_dmg_mult]).to_i if is_ron && !yakuman

    # Apply damage
    @enemy_hp -= dmg
    @enemy_hp = 0 if @enemy_hp < 0

    if is_ron
      @total_rons += 1
      trace_event(:ron, { stage: @stage, han: han, dmg: dmg, turns_left: @turns_left })
    else
      trace_event(:tsumo, { stage: @stage, han: han, dmg: dmg, turns_left: @turns_left })
    end

    @total_wins += 1
    @total_han += han
    @score += dmg * 10 + han * 50

    if yakuman
      @total_yakumans += 1
      sfx(:yakuman, -1, 1.0)
      @fx.trigger_hitstop(10)
      @fx.trigger_shake(16, 6)
      @fx.trigger_flash(10, 10)
      @fx.burst(392, 82, 10, 32, 4.0)
      @fx.burst(392, 82, 8, 20, 3.2)
      trace_event(:yakuman, { stage: @stage, han: han, dmg: dmg })
    else
      sfx(:ron, -1, 0.92)
      @fx.trigger_hitstop(5)
      @fx.trigger_shake(9, 4)
      @fx.trigger_flash(5, is_ron ? 8 : 10)
      @fx.burst(392, 82, is_ron ? 8 : 10, 18, 3.2)
    end

    @hero_lunge = 14
    @enemy_flash = 14
    @fx.float_text(392, 56, "-#{dmg}", yakuman ? 10 : 8, 16)

    @last_win_info = {
      type: yakuman ? "YAKUMAN!" : (is_ron ? "RON COUNTER!" : "TSUMO!"),
      yaku: res[:yaku],
      han: han,
      dmg: dmg,
      yakuman: yakuman
    }
    @win_banner_timer = 46

    if @enemy_hp <= 0
      @total_kills += 1
      @total_turns_saved += @turns_left
      turn_bonus = @turns_left * $cfg[:turn_clear_score]
      @score += @stage * 300 + turn_bonus
      @fx.burst(392, 82, 11, 24, 3.6)
      @fx.float_text(68, 42, "+#{turn_bonus} BONUS!", 10, 8) if turn_bonus > 0
      sfx(:enemy_hit, -1, 0.9)
      trace_event(:kill, { stage: @stage, score: @score, turns_left: @turns_left })

      if @stage >= 5
        @cleared_all = true
        @phase = :victory
        save_records!
        sfx(:clear, -1, 1.0)
        trace_event(:clear, { score: @score, turns_saved: @total_turns_saved, wins: @total_wins })
      else
        setup_rewards
        @phase = :reward
        @reward_cursor = 0
        sfx(:clear, -1, 0.85)
      end
    else
      # Turn bonus on win (build bonus + Ron counter bonus)
      t_gain = ($builds[@build_key][:win_turn_bonus] || 0) + (is_ron ? $cfg[:ron_turn_bonus] : 0)
      if t_gain > 0
        @turns_left += t_gain
        @fx.float_text(68, 42, "+#{t_gain} TURNS", 11, 8)
      end

      if @turns_left <= 0
        trigger_out_of_turns!
      else
        # Continue battle with a fresh hand!
        start_new_hand
      end
    end
  end

  def setup_rewards
    b = $builds[@build_key]
    @rewards = [
      { id: :red_tiles,   title: "RED INFUSION",     jp: "赤牌化 (+2枚)",  desc: "+2 RED DORA & +2 TURNS", col: 8 },
      { id: :charm_up,    title: "CHARM LV+#{@charm_lv + 1}", jp: "#{b[:jp]} 強化", desc: "+1 CHARM HAN & +2 TURNS", col: 10 },
      { id: :extra_turns, title: "TIME SANDS",       jp: "手数増設＆ドラ", desc: "+6 MAX TURNS & +1 DORA", col: 12 }
    ]
  end

  def best_reward_for_build
    return 1 if @charm_lv < 3 && @stage <= 2
    return 2 if @turns_left <= 6
    @build_key == :speed ? 0 : (@build_key == :flush ? 1 : 2)
  end

  def choose_reward(idx)
    return unless @phase == :reward
    r = @rewards[idx]
    return if r.nil?

    if r[:id] == :red_tiles
      @extra_reds += 2
      @bonus_max_turns += 2
    elsif r[:id] == :charm_up
      @charm_lv += 1
      @bonus_max_turns += 2
    else
      @bonus_max_turns += 6
      @extra_doras += 1
    end

    sfx(:riichi, -1, 0.85)
    trace_event(:upgrade, { stage: @stage, choice: r[:id].to_s })
    setup_stage(@stage + 1)
    play_stage_music
  end

  def trigger_out_of_turns!
    return if @phase == :gameover
    @enemy_lunge = 14
    @hero_flash = 14
    @phase = :gameover
    save_records!
    sfx(:gameover, -1, 0.95)
    @fx.trigger_hitstop(6)
    @fx.trigger_shake(10, 5)
    @fx.trigger_flash(6, 8)
    @fx.burst(68, 86, 8, 18, 3.0)
    @fx.float_text(68, 52, "OUT OF TURNS!", 8, 8)
    trace_event(:dead, { stage: @stage, frame: @frame, score: @score, enemy_hp: @enemy_hp })
  end

  def save_records!
    best_sc = save_get("best_score", 0).to_i
    save_set("best_score", @score) if @score > best_sc
    best_st = save_get("best_stage", 0).to_i
    save_set("best_stage", @stage) if @stage > best_st
  end

  def update
    @frame += 1
    @fx.update
    @hero_lunge -= 1 if @hero_lunge > 0
    @hero_flash -= 1 if @hero_flash > 0
    @enemy_lunge -= 1 if @enemy_lunge > 0
    @enemy_flash -= 1 if @enemy_flash > 0
    @win_banner_timer -= 1 if @win_banner_timer > 0

    # Demo exit via corner tap or X/Esc
    if @demo_mode
      if btnp(:escape) || btnp(2)
        run TitleScene.new
        return
      end
      if btnp(:mouse_l) && point_in_rect?(mouse_x, mouse_y, 386, 2, 92, 20)
        run TitleScene.new
        return
      end
    end

    # Hitstop freezes combat input while keeping effects snappy
    return if @fx.hitstop > 0

    if @phase == :battle
      if @bot.active?
        @bot.update(self)
      else
        update_battle_input
      end
    elsif @phase == :reward
      if @bot.active?
        @bot.update(self)
      else
        update_reward_input
      end
    elsif @phase == :gameover || @phase == :victory
      # In live AUTO DEMO, restart after a short pause
      if @demo_mode
        @phase_timer += 1
        if @phase_timer >= 150
          run GameScene.new(1, :human, $build_order[rand(3)])
        end
        return
      end
      if btnp(1) || btnp(:mouse_l)
        if btnp(:mouse_l) && point_in_rect?(mouse_x, mouse_y, 250, 198, 130, 28)
          run TitleScene.new
        else
          run GameScene.new(1, :none, @build_key)
        end
      elsif btnp(2)
        run TitleScene.new
      end
    end

    trace({ stage: @stage, turns_left: @turns_left, enemy_hp: @enemy_hp, score: @score, wins: @total_wins })
  end

  def update_battle_input
    # Keyboard cursor
    if btnp(:left)
      @cursor = (@cursor - 1) % @hand.size
      sfx(:select, -1, 0.5)
    elsif btnp(:right)
      @cursor = (@cursor + 1) % @hand.size
      sfx(:select, -1, 0.5)
    end

    # Button 1 (Z): Win if ready, else discard selected tile
    if btnp(1)
      if can_ron_now? || can_tsumo_now?
        trigger_win!
      else
        discard_at(@cursor)
      end
      return
    end

    # Button 2 (X): Declare Riichi if Tenpai!
    if btnp(2) && can_declare_riichi?
      d_idx = arr_has?(@tenpai_discards, @cursor) ? @cursor : @tenpai_discards[0]
      discard_at(d_idx, true)
      return
    end

    # Mouse / Mobile Tap
    mx = mouse_x
    my = mouse_y
    # Hover updates cursor when over hand tiles
    i = 0
    while i < @hand.size
      tx = tile_slot_x(i)
      if point_in_rect?(mx, my, tx, 186, 42, 68)
        @cursor = i
        if btnp(:mouse_l)
          discard_at(i)
          return
        end
      end
      i += 1
    end

    if btnp(:mouse_l)
      # [ TSUMO! / RON! ] button
      if (can_ron_now? || can_tsumo_now?) && point_in_rect?(mx, my, 16, 152, 132, 26)
        trigger_win!
        return
      end
      # [ RIICHI ] button
      if can_declare_riichi? && point_in_rect?(mx, my, 332, 152, 132, 26)
        d_idx = arr_has?(@tenpai_discards, @cursor) ? @cursor : @tenpai_discards[0]
        discard_at(d_idx, true)
        return
      end
    end
  end

  def update_reward_input
    if btnp(:left)
      @reward_cursor = (@reward_cursor - 1) % 3
      sfx(:select, -1, 0.65)
    elsif btnp(:right)
      @reward_cursor = (@reward_cursor + 1) % 3
      sfx(:select, -1, 0.65)
    elsif btnp(1)
      choose_reward(@reward_cursor)
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      i = 0
      while i < 3
        rx = 26 + i * 148
        if point_in_rect?(mx, my, rx, 92, 136, 98)
          choose_reward(i)
          return
        end
        i += 1
      end
    end
  end

  def tile_slot_x(i)
    return 392 if i == 7
    44 + i * 48
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.48, tint: @bg_tint)

    @fx.apply_camera
    draw_arena
    @fx.draw_particles
    @fx.draw_floats
    camera(0, 0)

    draw_hud
    draw_action_bar
    draw_hand

    draw_win_banner if @win_banner_timer > 0 && !@last_win_info.nil?
    draw_reward_overlay if @phase == :reward
    draw_end_overlay if @phase == :gameover || @phase == :victory
    @fx.draw_flash
  end

  def draw_hud
    rectfill(0, 0, 480, 24, 0, 0.88)
    line(0, 24, 480, 24, 9)

    # Stage & Build
    print_text("STG #{@stage}/5", 8, 8, 10, 8)
    b = $builds[@build_key]
    print_text("#{b[:name]} LV#{@charm_lv}", 70, 8, b[:col], 8)

    # Dora preview
    print_text("DORA:", 204, 8, 6, 8)
    @dora_ids.each_with_index do |did, idx|
      lbl = MahjongEngine.tile_label(did)
      dx = 240 + idx * 24
      rectfill(dx, 4, 21, 15, 7)
      rect(dx, 4, 21, 15, 10)
      print_text(lbl, dx + 10, 8, did <= 8 ? 8 : (did <= 17 ? 3 : 1), 8, 1.0, :center)
    end

    # Score
    print_text("SCORE #{@score}", 316, 8, 7, 8)

    if @demo_mode
      rectfill(390, 3, 86, 17, 2)
      rect(390, 3, 86, 17, 14)
      print_text("EXIT DEMO", 433, 8, 10, 8, 1.0, :center)
    end
  end

  def draw_arena
    # Center Mahjong Felt Table with subtle inner trim & Riichi stick
    rectfill(124, 30, 210, 114, 3, 0.56)
    rect(124, 30, 210, 114, 9, 1, 0.85)
    rect(127, 33, 204, 108, 10, 1, 0.25)

    # 1000-point Riichi Stick placed on felt table when Riichi is active!
    if @riichi
      rectfill(186, 128, 76, 8, 7)
      rect(186, 128, 76, 8, 0)
      circfill(224, 132, 2, 8)
      print_text("RIICHI x1.3", 224, 118, 12, 8, 1.0, :center, 0)
    end

    # Player Character (left)
    hx = 44 + @hero_lunge
    hy = 62 + (sin(@frame * 0.08) * 2.0).to_i
    if @riichi
      # Cyan Riichi aura
      blend(:add)
      circfill(hx + 24, hy + 24, 26 + (sin(@frame * 0.25) * 3.0).to_i, 12, 0.32)
      blend(:normal)
    end
    if @hero_flash == 0 || (@hero_flash % 4) < 2
      spr(:hero, hx, hy, false, nil, 0.0, 1.5)
    end
    # Player Remaining Turns Gauge
    low_t = (@turns_left <= 3)
    if @turns_left == 0 && (can_ron_now? || can_tsumo_now?)
      t_lbl = "LAST CHANCE!"
      t_lbl_col = ((@frame % 12) < 6) ? 10 : 8
    else
      t_lbl = "TURNS #{@turns_left}/#{@max_turns}"
      t_lbl_col = low_t ? (((@frame % 14) < 7) ? 8 : 10) : 7
    end
    print_text(t_lbl, 64, 114, t_lbl_col, 8, 1.0, :center, 0)
    rectfill(20, 126, 88, 10, 0)
    t_ratio = @turns_left.to_f / @max_turns
    t_ratio = 1.0 if t_ratio > 1.0
    t_ratio = 0.0 if t_ratio < 0.0
    t_w = (t_ratio * 86).to_i
    t_col = @turns_left > 6 ? 11 : (@turns_left > 3 ? 9 : 8)
    rectfill(21, 127, t_w, 8, t_col)
    rect(20, 126, 88, 10, low_t ? 10 : 7)

    # River (discarded tiles in center table)
    print_text("RIVER", 132, 35, 6, 8)
    @river.each_with_index do |t, idx|
      rx = 132 + (idx % 6) * 24
      ry = 46 + (idx / 6) * 28
      TileDrawer.draw_mini_tile(t, rx, ry, arr_has?(@dora_ids, t[:id]))
    end

    # Enemy River Drop (Ron Chance!)
    if @enemy_tile
      ex = 294
      ey = 66
      ron_ok = can_ron_now?
      if ron_ok
        blend(:add)
        rectfill(ex - 4, ey - 4, 30, 34, 8, 0.55)
        blend(:normal)
      end
      print_text(ron_ok ? "RON!" : "FOE", ex + 11, ey - 11, ron_ok ? 10 : 6, 8, 1.0, :center, 0)
      TileDrawer.draw_mini_tile(@enemy_tile, ex, ey, ron_ok)
    end

    # Enemy Character (right)
    ex_s = 374 - @enemy_lunge
    ey_s = 56 + (sin(@frame * 0.09 + 1.5) * 3.0).to_i
    if @enemy_flash == 0 || (@enemy_flash % 4) < 2
      spr(@enemy_sprite, ex_s, ey_s, false, nil, 0.0, 1.5)
    end

    # Enemy Name & HP Bar
    print_text(@enemy_name, 404, 30, 10, 8, 1.0, :center, 0)
    rectfill(350, 41, 108, 10, 0)
    ehp_w = ((@enemy_hp.to_f / @enemy_max_hp) * 106).to_i
    rectfill(351, 42, ehp_w, 8, 8)
    rect(350, 41, 108, 10, 7)
    print_text("#{@enemy_hp}/#{@enemy_max_hp}", 404, 42, 7, 8, 1.0, :center)

    # Enemy Info / Turn-Limit Plate (replaces real-time ATB gauge)
    print_text(@enemy_jp, 404, 114, 15, 8, 1.0, :center, 0)
    rectfill(350, 126, 108, 10, 0, 0.8)
    rect(350, 126, 108, 10, @turns_left <= 3 ? 8 : 9)
    sub_txt = @turns_left <= 3 ? "FINISH IN #{@turns_left}T!" : "WIN:+T / NO TIMER"
    sub_col = @turns_left <= 3 ? (((@frame % 12) < 6) ? 8 : 10) : 6
    print_text(sub_txt, 404, 127, sub_col, 8, 1.0, :center)
  end

  def draw_action_bar
    # Left button: TSUMO! / RON! or Tenpai Waits
    if can_ron_now? || can_tsumo_now?
      is_r = can_ron_now?
      pulse = (@frame % 20) < 15
      rectfill(16, 152, 132, 26, is_r ? 8 : 9)
      rect(16, 152, 132, 26, pulse ? 10 : 7, 2)
      lbl = is_r ? "RON! (Z/TAP)" : "TSUMO! (Z/TAP)"
      print_text(lbl, 82, 161, 7, 8, 1.0, :center, 0)
    elsif !@best_waits.empty?
      print_text("TENPAI WAIT:", 16, 161, 10, 8, 1.0, :left, 0)
      @best_waits.each_with_index do |wid, idx|
        break if idx >= 5
        wx = 104 + idx * 26
        rectfill(wx, 154, 22, 18, 7)
        rect(wx, 154, 22, 18, 10)
        print_text(MahjongEngine.tile_label(wid), wx + 11, 159, wid <= 8 ? 8 : (wid <= 17 ? 3 : 1), 8, 1.0, :center)
      end
    else
      print_text("TAP TILE OR Z TO DISCARD", 16, 161, 6, 8, 1.0, :left, 0)
    end

    # Remaining turns highlight center
    t_col = @turns_left <= 3 ? 8 : 10
    print_text("LEFT:#{@turns_left}T", 268, 161, t_col, 8, 1.0, :center, 0)

    # Right button: RIICHI
    if @riichi
      rectfill(332, 152, 132, 26, 1)
      rect(332, 152, 132, 26, 12, 2)
      print_text("RIICHI ACTIVE!", 398, 161, 12, 8, 1.0, :center, 0)
    elsif can_declare_riichi?
      rectfill(332, 152, 132, 26, 12, 0.9)
      rect(332, 152, 132, 26, 10, 2)
      print_text("RIICHI! (X/TAP)", 398, 161, 7, 8, 1.0, :center, 0)
    else
      rectfill(332, 152, 132, 26, 0, 0.55)
      rect(332, 152, 132, 26, 5)
      print_text("RIICHI (TENPAI)", 398, 161, 5, 8, 1.0, :center)
    end
  end

  def draw_hand
    # Subtle rail behind hand
    rectfill(0, 184, 480, 86, 0, 0.65)
    line(0, 184, 480, 184, 5)

    # "DRAW" label over slot 7 (non-overlapping with cursor arrow)
    print_text("DRAW", 413, 186, 10, 8, 1.0, :center)

    i = 0
    while i < @hand.size
      t = @hand[i]
      tx = tile_slot_x(i)
      sel = (i == @cursor && @phase == :battle)
      ty = sel ? 199 : 205
      is_d = arr_has?(@dora_ids, t[:id])
      hi = (!@riichi && arr_has?(@tenpai_discards, i)) ? 12 : nil
      TileDrawer.draw_tile(t, tx, ty, 42, 56, sel, is_d, hi)
      if sel
        trifill(tx + 17, ty - 5, tx + 25, ty - 5, tx + 21, ty - 1, 10)
      end
      i += 1
    end
  end

  def draw_win_banner
    info = @last_win_info
    rectfill(60, 48, 360, 74, 0, 0.92)
    rect(60, 48, 360, 74, info[:yakuman] ? 10 : 8, 2)
    print_text(info[:type], 240, 56, 10, 16, 1.0, :center, 0)
    y_names = info[:yaku].map { |yk| yk[1] }.take(4).join(" + ")
    print_text(y_names, 240, 78, 7, 8, 1.0, :center)
    print_text("#{info[:han]} HAN  =>  #{info[:dmg]} DMG!", 240, 96, 11, 8, 1.0, :center, 0)
  end

  def draw_reward_overlay
    rectfill(0, 0, 480, 270, 0, 0.78)
    print_text("STAGE #{@stage} CLEARED!", 240, 28, 10, 16, 1.0, :center, 0)
    print_text("CHOOSE 1 REWARD (←/→ + Z OR TAP)", 240, 56, 7, 8, 1.0, :center, 0)

    i = 0
    while i < @rewards.size
      r = @rewards[i]
      rx = 26 + i * 148
      ry = 92
      sel = (i == @reward_cursor)
      rectfill(rx, ry, 136, 98, sel ? 1 : 0, 0.94)
      rect(rx, ry, 136, 98, sel ? 10 : r[:col], sel ? 2 : 1)
      print_text(r[:title], rx + 68, ry + 14, r[:col], 8, 1.0, :center, 0)
      print_text(r[:jp], rx + 68, ry + 34, 7, 8, 1.0, :center)
      print_text(r[:desc], rx + 68, ry + 56, 6, 8, 1.0, :center)
      print_text("[ SELECT ]", rx + 68, ry + 78, sel ? 10 : 6, 8, 1.0, :center)
      i += 1
    end
  end

  def draw_end_overlay
    rectfill(0, 0, 480, 270, 0, 0.82)
    is_win = (@phase == :victory)
    print_text(is_win ? "DUNGEON CONQUERED!" : "OUT OF TURNS...", 240, 44, is_win ? 10 : 8, 16, 1.0, :center, 0)
    print_text("SCORE: #{@score}   STAGE: #{@stage}/5", 240, 84, 7, 8, 1.0, :center, 0)
    print_text("WINS: #{@total_wins}   RONS: #{@total_rons}   YAKUMAN: #{@total_yakumans}", 240, 106, 11, 8, 1.0, :center, 0)
    print_text("RIICHIS: #{@total_riichis}   TURNS SAVED: #{@total_turns_saved}", 240, 126, 15, 8, 1.0, :center, 0)

    rectfill(100, 198, 130, 28, 3)
    rect(100, 198, 130, 28, 10, 2)
    print_text("[ RETRY (Z) ]", 165, 208, 7, 8, 1.0, :center, 0)

    rectfill(250, 198, 130, 28, 1)
    rect(250, 198, 130, 28, 6, 2)
    print_text("[ TITLE (X) ]", 315, 208, 7, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# BOOTSTRAP
# ==============================================================================
if $cfg[:scene] == :play
  run GameScene.new($cfg[:stage], $cfg[:bot], $cfg[:build])
else
  run TitleScene.new
end

__END__

@PALETTE 1
0: #0E0B16
1: #1C2B4A
3: #146E52
B: #34D484
9: #F59E28
A: #FFE854
8: #E62E4D
2: #7A1A36
7: #FFF4E8

@PALETTE 2
0: #100A14
1: #241938
2: #6B1E4E
8: #F23054
9: #FF8C24
A: #FFE548
3: #1A7A4C
B: #5CF288
C: #38B6FF
7: #FFF2E6

# --- Hero: Mystic Mahjong Mage (32x32) ---
@SPRITE :hero 32x32 pal:1
................................
............00000000............
.........00033333333000.........
.......00333BBBBBBBB33300.......
......033BBBA777777ABBB330......
.....033BBBA78888887ABBB330.....
....000000000000000000000000....
...0999AAAAAAAAAAAAAAAAAA9990...
....00000FFFFFFFFFFFF0000000....
.......0FF00FFFFFF00FF0.........
.......0FF07FFFFFF07FF0.........
.......0FFFFFFFFFFFFFF0.........
........0FFFFE00EFFFF0..........
.........00FFFFFFFF00...........
........03300000000330..........
.......033BBB9AA9BBB330.........
......033BBBB9AA9BBBB330........
.....033BBBBB9AA9BBBBB330.......
....0FF033BBB9AA9BBB330FF0......
....0FF033BBB9AA9BBB330FF0......
.....00.033BB9AA9BB330.00.......
........033339AA933330..........
........01111111111110..........
........01111000011110..........
........01110....01110..........
........01110....01110..........
.......009990....099900.........
.......000000....000000.........
................................
................................
................................
................................

# --- Stage 1: Tile Slime (32x32) ---
@SPRITE :mob_slime 32x32 pal:1
................................
................................
................................
..........000000000000..........
........00BBBBBBBBBBBB00........
.......0BB777BBBBBBBBBBB0.......
......0BB77BBBBBBBBBBBBBB0......
.....0BBBBBBBBBBBBBBBBBBBB0.....
....0BBBB00000000000000BBBB0....
....0BBB0777777777777770BBB0....
...0BBBB0777888888887770BBBB0...
...0BBBB0778877777788770BBBB0...
...0BBBB0778877887788770BBBB0...
...0BBBB0778877887788770BBBB0...
...0BBBB0778877777788770BBBB0...
...0BBBB0777888888887770BBBB0...
...0BBBB0777777777777770BBBB0...
...0BBBB0000000000000000BBBB0...
...0BBB00BBBBBBBBBBBBBB00BBB0...
...0BBB07BBBBBBBBBBBBBB07BBB0...
...0BBBBBBBBBBBBBBBBBBBBBBBB0...
...033BBBBBBBBBBBBBBBBBBBB330...
....0333BBBBBBBBBBBBBBBB3330....
....033333BBBBBBBBBBBB333330....
.....0033333333333333333300.....
.......000000000000000000.......
................................
................................
................................
................................
................................
................................

# --- Stage 2: Bamboo Kappa (32x32) ---
@SPRITE :mob_kappa 32x32 pal:1
................................
...........0000000000...........
.........00777777777700.........
........077CCCCCCCCCC770........
........0000000000000000........
.......033BBBBBBBBBBBB330.......
......03BBBBBBBBBBBBBBBB30......
......03BB00BBBBBBBB00BB30......
......03BB07BBBBBBBB07BB30......
......03BBBBBB9999BBBBBB30......
.......03BBBB9AAAA9BBBB30.......
........03BBBB9999BBBB30........
.......00033BBBBBBBB33000.......
......0444033BBBBBB3304440......
.....04499403BBBBBB30499440.....
.....04499403BBAA3B30499440.....
.....04444403BBAA3B30444440.....
......0444033BBBBBB3304440......
.......000.03BBBBBB30.000.......
...........033BBBB330...........
..........033300003330..........
..........0330....0330..........
..........0330....0330..........
.........00BB0....0BB00.........
.........00000....00000.........
................................
................................
................................
................................
................................
................................
................................

# --- Stage 3: Tengu Dealer (32x32) ---
@SPRITE :mob_tengu 32x32 pal:2
................................
............00000000............
...........0111111110...........
..........0111AAAA1110..........
.........00000000000000.........
........0888888888888880........
.......088877888888778880.......
.......088070888888070880.......
....000088888888888888880.......
...0888888888888888888880.......
....000088888877778888880.......
........0888877777788880........
.........00888888888800.........
......00001122222222110000......
....0011112222AAAA2222111100....
...01111222222AAAA22222211110...
..01110.022222AAAA222220.01110..
..0110..0222222222222220..0110..
...00...0777777777777770...00...
........0777770000777770........
........077770....077770........
........077770....077770........
........000000....000000........
.........0440......0440.........
.........0440......0440.........
........000000....000000........
................................
................................
................................
................................
................................
................................

# --- Stage 4: Oni Banker (32x32) ---
@SPRITE :mob_oni 32x32 pal:2
................................
......000..............000......
.....0AA0..............0AA0.....
.....09A0..0000000000..0A90.....
......09000222222222200090......
.......002222222222222200.......
......02288888888888888220......
......02888008888880088820......
......028880A8888880A88820......
......02888888888888888820......
......02888708888880788820......
.......028877000000778820.......
........0088888888888800........
......00008888888888880000......
.....088888888AAAA888888880.....
....088888888A9999A888888880....
....0888088888AAAA8888808880....
....088808888888888888808880....
.....000.0AA000AA000AA0.000.....
.........0AA00AAAA00AA0.........
.........000AA0000AA000.........
.........08880....08880.........
.........08880....08880.........
........008880....088800........
........000000....000000........
................................
................................
................................
................................
................................
................................
................................

# --- Stage 5 Boss: Jade Dragon (32x32) ---
@SPRITE :mob_dragon 32x32 pal:2
................................
....000..................000....
...0AA0....0000000000....0AA0...
...09A0..0033BBBBBB3300..0A90...
....090003BBBBBBBBBBBB300090....
.....0033BB77BBBBBB77BB3300.....
....033BBBB0A0BBBB0A0BBBB330....
...033BBBBB000BBBB000BBBBB330...
...03BBBBBBBBBBBBBBBBBBBBBB30...
...03BBB0088888888888800BBB30...
....03BB0778888888888770BB30....
.....0033000000000000003300.....
...0000033BBBBAAAAABBB3300000...
..033BBBB33BBBAAAAABB33BBBB330..
.033BBBBBB33BBAAAAABB3BBBBBB330.
.03BBB333333BBBBBBBB333333BBB30.
..0000..033BBBAAAAABB330..0000..
........033BBBAAAAABB330........
.......033BBBBAAAAABBBB330......
.......033BBBBBBBBBBBBB330......
........033BBB3333BBB330........
.........0033BBBBBB3300.........
........0333BBBBBBBB3330........
.......033BB00000000BB330.......
......033BB0........0BB330......
......00000..........00000......
................................
................................
................................
................................
................................
................................

# --- Custom SFX ---
@SFX :tile_click
wave:square freq:1100->520 dur:0.045 env:punch vol:0.55

@SFX :select
wave:triangle freq:620->780 dur:0.04 env:decay vol:0.45

@SFX :tsumo
wave:pulse12 freq:660->990->1320 dur:0.16 env:arp vol:0.65

@SFX :riichi
wave:saw freq:330->660->990 dur:0.28 env:attack vol:0.75

@SFX :ron
wave:pulse freq:440->880->1175 dur:0.35 env:punch vol:0.85

@SFX :yakuman
wave:saw freq:294->440->587->880->1175 dur:0.65 env:arp vol:0.9

@SFX :enemy_hit
wave:noise freq:240->80 dur:0.18 env:decay vol:0.7

@SFX :player_hit
wave:saw freq:190->65 dur:0.22 env:drop vol:0.8

@SFX :clear
wave:pulse12 freq:587->740->880->1175 dur:0.45 env:arp vol:0.8

@SFX :gameover
wave:triangle freq:440->392->330->262 dur:0.55 env:decay vol:0.75

# --- 4ch Oriental Jazz / Funk Main BGM (T132, D Dorian-Yo, 4 bars = 16 beats exact) ---
@MUSIC :bgm_main
ch0 wave=pulse12 vol=4 T132 L8 O5 d8 r8 f8 a8 g4 f8 d8 c8 d8 f8 g8 a4 r4 c8 a8 g8 f8 d4 c8 d8 f8 g8 a8 g8 d4 r4
ch1 wave=organ vol=3 T132 L8 O4 r4 f8 r8 a4 r4 r4 g8 r8 f4 r4 r4 a8 r8 g4 r4 r4 f8 r8 a4 r4
ch2 wave=tri vol=5 T132 L8 O3 d4 a8 c8 d4 f4 g4 d8 f8 g4 a4 a4 g8 f8 d4 c4 d4 f8 g8 a4 d4
ch3 wave=noise vol=2 T132 L16 O4 c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r

# --- 4ch Boss BGM (T154, D Hirajoshi-Jazz Rock, 4 bars = 16 beats exact) ---
@MUSIC :bgm_boss
ch0 wave=saw vol=4 T154 L8 O5 d8 d16 f16 a8 g8 f8 d8 c8 a8 d8 f8 g8 a8 c4 r4 d8 c8 a8 g8 f8 g8 a8 c8 d8 c8 a8 f8 d4 r4
ch1 wave=pulse vol=3 T154 L8 O4 a4 r4 f4 r4 g4 r4 a4 r4 c4 r4 a4 r4 g4 f4 d4 r4
ch2 wave=tri vol=5 T154 L8 O3 d8 d8 a8 c8 d8 d8 f8 g8 a8 a8 g8 f8 d8 c8 a8 c8 d8 d8 f8 g8 a8 a8 c8 a8 g8 f8 d8 c8 d4 a4
ch3 wave=noise vol=2 T154 L16 O4 c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r
