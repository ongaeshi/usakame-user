# ==============================================================================
# 77. TENPAI DUNGEON
# ------------------------------------------------------------------------------
# 本格14枚麻雀（34種136枚・4面子1雀頭／七対子／国士無双）× 複数枚一括交換 ×
# 山牌改造ローグライト！限られた交換回数（残り手数）内で目標スコアを突破せよ！
# 480x270 / 1ファイル完結 / クラスベースシーン / 4ch和風ジャズBGM / タップ完全対応
#
# 【操作方法】
#   マウス / スマホタップ : 牌タップで交換選択(最大5〜7枚)、[SWAP]で一括交換、[AGARI!]で和了
#   ← / →              : 手牌カーソル・報酬カード選択
#   Z / ↑              : 選択トグル（和了可能時は Z で即和了も可）
#   X                  : 選択中の牌を一括交換（未選択時はカーソル牌を1枚交換）
#   ↓                  : 選択をすべて解除
# ==============================================================================

config(
  width: 480,
  height: 270,
  scale: 2.0,
  title: "77. TENPAI DUNGEON",
  save_id: "tenpai_dungeon",
  save_salt: "p7g77tpd",
  pad: false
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

  base_max_select: 5,          # Max tiles selectable per swap
  swap_clear_bonus: 400,       # Bonus score per remaining swap on floor clear
  bot_delay_min: 5,
  bot_delay_max: 8,
  bot_miss_rate: 10            # % chance of suboptimal swap choice
}

# 3 Starter Charm Builds (balanced via 20-seed build= ablation)
$builds = {
  speed: {
    name: "SWIFT FAN",
    jp: "速攻の扇",
    desc: "TANYAO/PINFU/SANSHOKU +2 HAN & +3 SWAPS",
    short: "TANYAO/PINFU +2 / +3T",
    col: 11,
    extra_swaps: 3,
    extra_select: 0,
    han_bonus_yaku: [:tanyao, :pinfu, :iipeiko, :ryanpeiko, :sanshoku],
    bonus_han: 2,
    score_mult: 1.15,
    start_purge_winds: false
  },
  flush: {
    name: "DRAGON SEAL",
    jp: "龍脈の印",
    desc: "FLUSH/YAKUHAI/ITTSUU +2 HAN & NO WINDS",
    short: "FLUSH +2 / NO WINDS",
    col: 8,
    extra_swaps: 1,
    extra_select: 0,
    han_bonus_yaku: [:honitsu, :chinitsu, :yakuhai, :ittsuu, :chanta, :junchan, :shousangen],
    bonus_han: 2,
    score_mult: 1.15,
    start_purge_winds: true
  },
  riichi: {
    name: "GAMBLER DICE",
    jp: "勝負師の賽",
    desc: "7PAIRS/TOITOI/3ANKOU +2 HAN & SWAP 6",
    short: "7PAIRS/TOITOI / 6SEL",
    col: 12,
    extra_swaps: 2,
    extra_select: 1,
    han_bonus_yaku: [:chiitoitsu, :toitoi, :sanankou, :honrouto, :kokushi, :suuankou],
    bonus_han: 2,
    score_mult: 1.25,
    start_purge_winds: false
  }
}

$build_order = [:speed, :flush, :riichi]

# 5 Dungeon Floors (Reach target score within the swap limit!)
$floors = {
  1 => { name: "FIRST GATE",    jp: "壱ノ門・入門", target: 2500,  swaps: 14, bg_tint: "#1F5844", is_boss: false },
  2 => { name: "BAMBOO HALL",   jp: "弐ノ門・竹林", target: 5500,  swaps: 14, bg_tint: "#1C4F52", is_boss: false },
  3 => { name: "CRIMSON DEN",   jp: "参ノ門・紅楼", target: 9500,  swaps: 15, bg_tint: "#4E2A3C", is_boss: false },
  4 => { name: "ONI PARLOR",    jp: "四ノ門・鬼卓", target: 14500, swaps: 15, bg_tint: "#4A2226", is_boss: false },
  5 => { name: "DRAGON THRONE", jp: "最終門・龍座", target: 21000, swaps: 16, bg_tint: "#1D2F5E", is_boss: true  }
}

# --- Portable Array Helpers ---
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
# 14-TILE FULL MAHJONG ENGINE (34 Tile Types = 1m..9m, 1p..9p, 1s..9s, E/S/W/N/Wh/Gr/Rd)
# Tile IDs:
#   0..8   : Manzu  1m..9m
#   9..17  : Pinzu  1p..9p
#   18..26 : Souzu  1s..9s
#   27..30 : Winds  East(27), South(28), West(29), North(30)
#   31..33 : Dragons White(31), Green(32), Red(33)
# Tile Object: { id: 0..33, red: true/false }
# ==============================================================================
module MahjongEngine
  KANJI_NUMS = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
  HONOR_CHARS = ["東", "南", "西", "北", "白", "發", "中"]
  HONOR_LABELS = ["E", "S", "W", "N", "Wh", "Gr", "Rd"]
  YAOCHU_IDS = [0, 8, 9, 17, 18, 26, 27, 28, 29, 30, 31, 32, 33]
  GREEN_IDS = [19, 20, 21, 23, 25, 32] # 2s, 3s, 4s, 6s, 8s, Hatsu

  def self.tile_suit(id)
    return :man if id >= 0 && id <= 8
    return :pin if id >= 9 && id <= 17
    return :sou if id >= 18 && id <= 26
    :honor
  end

  def self.tile_num(id)
    return id + 1 if id >= 0 && id <= 8
    return id - 8 if id >= 9 && id <= 17
    return id - 17 if id >= 18 && id <= 26
    0
  end

  def self.terminal?(id)
    id == 0 || id == 8 || id == 9 || id == 17 || id == 18 || id == 26
  end

  def self.honor?(id)
    id >= 27 && id <= 33
  end

  def self.wind?(id)
    id >= 27 && id <= 30
  end

  def self.dragon?(id)
    id >= 31 && id <= 33
  end

  def self.yaochu?(id)
    terminal?(id) || honor?(id)
  end

  def self.simple?(id)
    !yaochu?(id)
  end

  def self.next_dora(ind)
    return (ind == 8 ? 0 : ind + 1) if ind <= 8
    return (ind == 17 ? 9 : ind + 1) if ind <= 17
    return (ind == 26 ? 18 : ind + 1) if ind <= 26
    return (ind == 30 ? 27 : ind + 1) if ind <= 30
    return 32 if ind == 31
    return 33 if ind == 32
    31
  end

  def self.tile_label(id)
    return "#{id + 1}m" if id <= 8
    return "#{id - 8}p" if id <= 17
    return "#{id - 17}s" if id <= 26
    HONOR_LABELS[id - 27]
  end

  def self.to_counts(tiles)
    c = Array.new(34, 0)
    tiles.each do |t|
      id = t.is_a?(Hash) ? t[:id] : t
      c[id] += 1 if id >= 0 && id < 34
    end
    c
  end

  # Kokushi Musou (13 Orphans)
  def self.kokushi?(counts)
    pair_found = false
    YAOCHU_IDS.each do |id|
      return false if counts[id] == 0
      pair_found = true if counts[id] == 2
    end
    # Ensure no non-yaochu tiles exist
    total = 0
    YAOCHU_IDS.each { |id| total += counts[id] }
    pair_found && total == 14
  end

  # Chiitoitsu (7 distinct pairs)
  def self.chiitoitsu?(counts)
    pairs = 0
    i = 0
    while i < 34
      return false if counts[i] != 0 && counts[i] != 2
      pairs += 1 if counts[i] == 2
      i += 1
    end
    pairs == 7
  end

  # Fast check for 4 melds in counts
  def self.has_four_melds?(counts, start_idx, found)
    idx = start_idx
    while idx < 34 && counts[idx] == 0
      idx += 1
    end
    return found == 4 if idx >= 34
    return false if found >= 4

    if counts[idx] >= 3
      counts[idx] -= 3
      ok = has_four_melds?(counts, idx, found + 1)
      counts[idx] += 3
      return true if ok
    end

    can_seq = (idx <= 6) || (idx >= 9 && idx <= 15) || (idx >= 18 && idx <= 24)
    if can_seq && counts[idx] >= 1 && counts[idx + 1] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      counts[idx + 2] -= 1
      ok = has_four_melds?(counts, idx, found + 1)
      counts[idx] += 1
      counts[idx + 1] += 1
      counts[idx + 2] += 1
      return true if ok
    end
    false
  end

  def self.can_win_counts?(counts)
    return true if kokushi?(counts)
    return true if chiitoitsu?(counts)
    i = 0
    while i < 34
      if counts[i] >= 2
        counts[i] -= 2
        ok = has_four_melds?(counts, 0, 0)
        counts[i] += 2
        return true if ok
      end
      i += 1
    end
    false
  end

  def self.can_win?(tiles)
    return false if tiles.size != 14
    can_win_counts?(to_counts(tiles))
  end

  # Enumerate all standard decompositions (4 melds + 1 pair)
  def self.standard_decompositions(counts)
    results = []
    i = 0
    while i < 34
      if counts[i] >= 2
        counts[i] -= 2
        find_four_melds(counts, 0, [], results, i)
        counts[i] += 2
      end
      i += 1
    end
    results
  end

  def self.find_four_melds(counts, start_idx, acc, results, pair_id)
    if acc.size == 4
      j = 0
      while j < 34
        return if counts[j] != 0
        j += 1
      end
      results << { pair: pair_id, melds: [acc[0], acc[1], acc[2], acc[3]] }
      return
    end

    idx = start_idx
    while idx < 34 && counts[idx] == 0
      idx += 1
    end
    return if idx >= 34

    if counts[idx] >= 3
      counts[idx] -= 3
      acc.push([:koutsu, idx])
      find_four_melds(counts, idx, acc, results, pair_id)
      acc.pop
      counts[idx] += 3
    end

    can_seq = (idx <= 6) || (idx >= 9 && idx <= 15) || (idx >= 18 && idx <= 24)
    if can_seq && counts[idx] >= 1 && counts[idx + 1] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      counts[idx + 2] -= 1
      acc.push([:shuntsu, idx])
      find_four_melds(counts, idx, acc, results, pair_id)
      acc.pop
      counts[idx] += 1
      counts[idx + 1] += 1
      counts[idx + 2] += 1
    end
  end

  # Fast Shanten calculation for 14-tile hand (-1 = complete win, 0 = tenpai, 1 = 1-shanten...)
  def self.shanten(tiles)
    return 8 if tiles.size != 14
    counts = to_counts(tiles)
    return -1 if can_win_counts?(counts)

    # 1. Kokushi shanten
    y_uniq = 0
    y_pair = 0
    YAOCHU_IDS.each do |id|
      if counts[id] > 0
        y_uniq += 1
        y_pair = 1 if counts[id] >= 2
      end
    end
    best = 13 - y_uniq - y_pair

    # 2. Chiitoitsu shanten
    pairs = 0
    uniq = 0
    i = 0
    while i < 34
      if counts[i] > 0
        uniq += 1
        pairs += 1 if counts[i] >= 2
      end
      i += 1
    end
    c_sh = 6 - pairs + (uniq < 7 ? (7 - uniq) : 0)
    best = c_sh if c_sh < best

    # 3. Standard shanten (per-suit decomposition -> ultra fast)
    s_std = standard_shanten(counts)
    best = s_std if s_std < best
    best
  end

  def self.standard_shanten(counts)
    # Try without pair, and with each possible pair
    best = 8
    m_base, t_base = total_melds_taatsu(counts)
    t_eff = (m_base + t_base > 4) ? (4 - m_base) : t_base
    sh = 8 - m_base * 2 - t_eff
    best = sh if sh < best

    i = 0
    while i < 34
      if counts[i] >= 2
        counts[i] -= 2
        m, t = total_melds_taatsu(counts)
        counts[i] += 2
        t_e = (m + t > 4) ? (4 - m) : t
        sh = 8 - m * 2 - t_e - 1
        best = sh if sh < best
      end
      i += 1
    end
    best
  end

  def self.total_melds_taatsu(counts)
    m_tot = 0
    t_tot = 0
    # 3 numbered suits
    [0, 9, 18].each do |base|
      sm, st = suit_melds_taatsu(counts, base)
      m_tot += sm
      t_tot += st
    end
    # Honors (triplets & pairs only)
    i = 27
    while i < 34
      if counts[i] >= 3
        m_tot += 1
      elsif counts[i] == 2
        t_tot += 1
      end
      i += 1
    end
    [m_tot, t_tot]
  end

  def self.suit_melds_taatsu(counts, base)
    # Fast recursive search on a single 9-tile suit
    res = [0, 0] # [best_melds, best_taatsu] maximizing 2*m + t
    suit_dfs(counts, base, 0, 0, 0, res)
    res
  end

  def self.suit_dfs(counts, base, off, m, t, res)
    while off < 9 && counts[base + off] == 0
      off += 1
    end
    if off >= 9
      if (m * 2 + t) > (res[0] * 2 + res[1])
        res[0] = m
        res[1] = t
      end
      return
    end

    idx = base + off
    # Try triplet
    if counts[idx] >= 3
      counts[idx] -= 3
      suit_dfs(counts, base, off, m + 1, t, res)
      counts[idx] += 3
    end
    # Try sequence
    if off <= 6 && counts[idx] >= 1 && counts[idx + 1] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      counts[idx + 2] -= 1
      suit_dfs(counts, base, off, m + 1, t, res)
      counts[idx] += 1
      counts[idx + 1] += 1
      counts[idx + 2] += 1
    end
    # Try pair as taatsu
    if counts[idx] >= 2
      counts[idx] -= 2
      suit_dfs(counts, base, off, m, t + 1, res)
      counts[idx] += 2
    end
    # Try adjacent taatsu
    if off <= 7 && counts[idx] >= 1 && counts[idx + 1] >= 1
      counts[idx] -= 1
      counts[idx + 1] -= 1
      suit_dfs(counts, base, off, m, t + 1, res)
      counts[idx] += 1
      counts[idx + 1] += 1
    end
    # Try gap-1 taatsu
    if off <= 6 && counts[idx] >= 1 && counts[idx + 2] >= 1
      counts[idx] -= 1
      counts[idx + 2] -= 1
      suit_dfs(counts, base, off, m, t + 1, res)
      counts[idx] += 1
      counts[idx + 2] += 1
    end
    # Skip tile
    suit_dfs(counts, base, off + 1, m, t, res)
  end

  # Base score table from Han
  def self.base_score_from_han(han, yakuman = false)
    return 40000 + (han > 13 ? (han - 13) * 4000 : 0) if yakuman || han >= 13
    return 30000 if han >= 11
    return 20000 if han >= 8
    return 15000 if han >= 6
    return 10000 if han == 5
    return 7500 if han == 4
    return 5000 if han == 3
    return 3000 if han == 2
    1500
  end

  def self.rank_label(han, yakuman = false)
    return "YAKUMAN!" if yakuman || han >= 13
    return "SANBAIMAN!" if han >= 11
    return "BAIMAN!" if han >= 8
    return "HANEMAN!" if han >= 6
    return "MANGAN!" if han == 5
    "#{han} HAN"
  end

  # Evaluate best Yaku, Han, and Score for a winning 14-tile hand
  # opts: { dora_ids: [], build_key:, charm_lv:, score_mult:, mangan_mult: }
  def self.evaluate_hand(tiles, opts = {})
    return nil if tiles.size != 14
    counts = to_counts(tiles)
    is_kokushi = kokushi?(counts)
    is_chiitoi = chiitoitsu?(counts)
    decomps = standard_decompositions(counts)
    return nil if !is_kokushi && !is_chiitoi && decomps.empty?

    dora_ids = opts[:dora_ids] || []
    dora_count = 0
    red_count = 0
    tiles.each do |t|
      tid = t.is_a?(Hash) ? t[:id] : t
      dora_ids.each { |did| dora_count += 1 if tid == did }
      red_count += 1 if t.is_a?(Hash) && t[:red]
    end

    # Global hand properties
    all_simples = true
    all_yaochu = true
    all_terminals = true
    all_honors = true
    all_green = true
    has_man = false
    has_pin = false
    has_sou = false
    has_honor = false

    tiles.each do |t|
      tid = t.is_a?(Hash) ? t[:id] : t
      all_simples = false unless simple?(tid)
      all_yaochu = false unless yaochu?(tid)
      all_terminals = false unless terminal?(tid)
      all_honors = false unless honor?(tid)
      all_green = false unless arr_has?(GREEN_IDS, tid)
      s = tile_suit(tid)
      has_man = true if s == :man
      has_pin = true if s == :pin
      has_sou = true if s == :sou
      has_honor = true if s == :honor
    end

    suit_count = (has_man ? 1 : 0) + (has_pin ? 1 : 0) + (has_sou ? 1 : 0)
    is_chinitsu = (suit_count == 1 && !has_honor)
    is_honitsu = (suit_count == 1 && has_honor)

    candidates = []

    if is_kokushi
      candidates << finalize_candidate([[:kokushi, "KOKUSHI MUSOU", 13]], 13, true, 0, 0, opts)
    end

    decomps.each do |dec|
      yaku = []
      han = 0
      yakuman = false
      melds = dec[:melds]
      pair_id = dec[:pair]

      koutsu_ids = []
      shuntsu_ids = []
      melds.each do |m|
        if m[0] == :koutsu
          koutsu_ids << m[1]
        else
          shuntsu_ids << m[1]
        end
      end

      dragon_trips = 0
      wind_trips = 0
      koutsu_ids.each do |kid|
        dragon_trips += 1 if dragon?(kid)
        wind_trips += 1 if wind?(kid)
      end

      # Check Yakuman
      if dragon_trips == 3
        yaku << [:daisangen, "DAISANGEN", 13]
        han += 13
        yakuman = true
      elsif wind_trips == 4
        yaku << [:daisuushii, "DAISUUSHII", 13]
        han += 13
        yakuman = true
      elsif wind_trips == 3 && wind?(pair_id)
        yaku << [:shousuushii, "SHOUSUUSHII", 13]
        han += 13
        yakuman = true
      elsif all_honors
        yaku << [:tsuuiisou, "TSUUIISOU", 13]
        han += 13
        yakuman = true
      elsif all_terminals
        yaku << [:chinrouto, "CHINROUTO", 13]
        han += 13
        yakuman = true
      elsif all_green
        yaku << [:ryuuiisou, "RYUUIISOU", 13]
        han += 13
        yakuman = true
      elsif koutsu_ids.size == 4
        yaku << [:suuankou, "SUUANKOU", 13]
        han += 13
        yakuman = true
      elsif is_chinitsu && chuuren?(counts)
        yaku << [:chuuren, "CHUUREN POUTOU", 13]
        han += 13
        yakuman = true
      end

      unless yakuman
        if all_simples
          yaku << [:tanyao, "TANYAO", 1]
          han += 1
        end

        if shuntsu_ids.size == 4 && !dragon?(pair_id) && pair_id != 27 && pair_id != 28
          yaku << [:pinfu, "PINFU", 1]
          han += 1
        end

        # Iipeiko / Ryanpeiko
        sh_dup = count_duplicate_sequences(shuntsu_ids)
        if sh_dup >= 2
          yaku << [:ryanpeiko, "RYANPEIKO", 3]
          han += 3
        elsif sh_dup == 1
          yaku << [:iipeiko, "IIPEIKO", 1]
          han += 1
        end

        # Yakuhai (Dragons + East/South winds)
        yh = dragon_trips
        yh += 1 if arr_has?(koutsu_ids, 27)
        yh += 1 if arr_has?(koutsu_ids, 28)
        if yh > 0
          yaku << [:yakuhai, yh > 1 ? "YAKUHAI x#{yh}" : "YAKUHAI", yh]
          han += yh
        end

        if dragon_trips == 2 && dragon?(pair_id)
          yaku << [:shousangen, "SHOUSANGEN", 2]
          han += 2
        end

        if koutsu_ids.size == 4
          yaku << [:toitoi, "TOITOI", 2]
          han += 2
        elsif koutsu_ids.size == 3
          yaku << [:sanankou, "SANANKOU", 2]
          han += 2
        end

        # Sanshoku Doujun (same sequence in Man, Pin, Sou)
        if has_sanshoku?(shuntsu_ids)
          yaku << [:sanshoku, "SANSHOKU", 2]
          han += 2
        end

        # Ittsuu (123 + 456 + 789 in same suit)
        if has_ittsuu?(shuntsu_ids)
          yaku << [:ittsuu, "ITTSUU", 2]
          han += 2
        end

        # Honrouto / Junchan / Chanta
        if all_yaochu
          yaku << [:honrouto, "HONROUTO", 2]
          han += 2
        elsif !shuntsu_ids.empty? && yaochu?(pair_id)
          all_m_yaochu = true
          all_m_term = !honor?(pair_id)
          melds.each do |m|
            all_m_yaochu = false unless meld_has_yaochu?(m)
            all_m_term = false unless meld_has_terminal?(m)
          end
          if all_m_term
            yaku << [:junchan, "JUNCHAN", 3]
            han += 3
          elsif all_m_yaochu
            yaku << [:chanta, "CHANTA", 2]
            han += 2
          end
        end

        if is_chinitsu
          yaku << [:chinitsu, "CHINITSU", 6]
          han += 6
        elsif is_honitsu
          yaku << [:honitsu, "HONITSU", 3]
          han += 3
        end
      end

      candidates << finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
    end

    if is_chiitoi
      yaku = []
      han = 0
      yakuman = false
      if all_honors
        yaku << [:tsuuiisou, "TSUUIISOU", 13]
        han += 13
        yakuman = true
      elsif all_green
        yaku << [:ryuuiisou, "RYUUIISOU", 13]
        han += 13
        yakuman = true
      end

      unless yakuman
        yaku << [:chiitoitsu, "7 PAIRS", 2]
        han += 2
        if all_simples
          yaku << [:tanyao, "TANYAO", 1]
          han += 1
        end
        if all_yaochu
          yaku << [:honrouto, "HONROUTO", 2]
          han += 2
        end
        if is_chinitsu
          yaku << [:chinitsu, "CHINITSU", 6]
          han += 6
        elsif is_honitsu
          yaku << [:honitsu, "HONITSU", 3]
          han += 3
        end
      end
      candidates << finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
    end

    best = candidates[0]
    candidates.each do |cand|
      best = cand if cand[:score] > best[:score] || (cand[:score] == best[:score] && cand[:han] > best[:han])
    end
    best
  end

  def self.chuuren?(counts)
    [0, 9, 18].each do |b|
      next if counts[b] < 3 || counts[b + 8] < 3
      ok = true
      k = 1
      while k <= 7
        ok = false if counts[b + k] < 1
        k += 1
      end
      return true if ok
    end
    false
  end

  def self.count_duplicate_sequences(shuntsu_ids)
    used = Array.new(shuntsu_ids.size, false)
    dups = 0
    i = 0
    while i < shuntsu_ids.size
      unless used[i]
        j = i + 1
        while j < shuntsu_ids.size
          if !used[j] && shuntsu_ids[i] == shuntsu_ids[j]
            used[i] = true
            used[j] = true
            dups += 1
            break
          end
          j += 1
        end
      end
      i += 1
    end
    dups
  end

  def self.has_sanshoku?(shuntsu_ids)
    o = 0
    while o <= 6
      if arr_has?(shuntsu_ids, o) && arr_has?(shuntsu_ids, 9 + o) && arr_has?(shuntsu_ids, 18 + o)
        return true
      end
      o += 1
    end
    false
  end

  def self.has_ittsuu?(shuntsu_ids)
    [0, 9, 18].each do |b|
      if arr_has?(shuntsu_ids, b) && arr_has?(shuntsu_ids, b + 3) && arr_has?(shuntsu_ids, b + 6)
        return true
      end
    end
    false
  end

  def self.meld_has_yaochu?(meld)
    return yaochu?(meld[1]) if meld[0] == :koutsu
    s = meld[1]
    s == 0 || s == 6 || s == 9 || s == 15 || s == 18 || s == 24
  end

  def self.meld_has_terminal?(meld)
    return terminal?(meld[1]) if meld[0] == :koutsu
    s = meld[1]
    s == 0 || s == 6 || s == 9 || s == 15 || s == 18 || s == 24
  end

  def self.finalize_candidate(yaku, han, yakuman, dora_count, red_count, opts)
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
        yaku << [:charm, b[:name], bonus]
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

    if han <= 0
      yaku << [:tsumo, "MENZEN TSUMO", 1]
      han = 1
    end

    base = base_score_from_han(han, yakuman)
    s_mult = opts[:score_mult] || 1.0
    m_mult = (han >= 5 || yakuman) ? (opts[:mangan_mult] || 1.0) : 1.0
    final_score = ((base * s_mult * m_mult) / 100.0).round * 100

    {
      yaku: yaku,
      han: han,
      yakuman: yakuman,
      rank: rank_label(han, yakuman),
      score: final_score
    }
  end

  # Smart multi-swap heuristic for BotController (:human)
  # Returns array of indices (1..max_sel) to discard & redraw
  def self.choose_best_swaps(hand, max_sel, build_key, dora_ids)
    counts = to_counts(hand)
    # Count pairs for Chiitoitsu detection
    pair_count = 0
    i = 0
    while i < 34
      pair_count += 1 if counts[i] >= 2
      i += 1
    end
    go_chiitoi = (pair_count >= 5) || (build_key == :riichi && pair_count >= 4)

    # Identify dominant suit for flush synergy
    suit_cnt = { man: 0, pin: 0, sou: 0, honor: 0 }
    hand.each { |t| suit_cnt[tile_suit(t[:id])] += 1 }
    dom_suit = :man
    dom_val = suit_cnt[:man]
    if suit_cnt[:pin] > dom_val
      dom_suit = :pin
      dom_val = suit_cnt[:pin]
    end
    if suit_cnt[:sou] > dom_val
      dom_suit = :sou
      dom_val = suit_cnt[:sou]
    end
    go_flush = (dom_val >= 8) || (build_key == :flush && dom_val >= 6)

    # Compute keep-value for each tile in hand
    # First mark tiles that form complete melds (triplets/sequences)
    c = counts.dup
    locked_ids = []
    unless go_chiitoi
      # Extract triplets
      id = 0
      while id < 34
        if c[id] >= 3
          c[id] -= 3
          3.times { locked_ids << id }
        end
        id += 1
      end
      # Extract sequences
      [0, 9, 18].each do |base|
        o = 0
        while o <= 6
          while c[base + o] >= 1 && c[base + o + 1] >= 1 && c[base + o + 2] >= 1
            c[base + o] -= 1
            c[base + o + 1] -= 1
            c[base + o + 2] -= 1
            locked_ids << (base + o)
            locked_ids << (base + o + 1)
            locked_ids << (base + o + 2)
          end
          o += 1
        end
      end
    end

    # Score each hand index (lower = better to swap out)
    scored = []
    used_lock = locked_ids.dup
    idx = 0
    while idx < hand.size
      t = hand[idx]
      id = t[:id]
      sc = 0

      if go_chiitoi
        if counts[id] == 2
          sc += 500
        elsif counts[id] >= 3
          # Swap excess copies above 2
          sc += 40
        else
          sc += 10
        end
      else
        lock_pos = used_lock.index(id)
        if !lock_pos.nil?
          used_lock.delete_at(lock_pos)
          sc += 600
        else
          # Remaining tiles: check pair, neighbor, gap-1
          sc += 260 if c[id] >= 2
          s = tile_suit(id)
          if s != :honor
            num = tile_num(id)
            sc += 150 if (num > 1 && c[id - 1] > 0) || (num < 9 && c[id + 1] > 0)
            sc += 70 if (num > 2 && c[id - 2] > 0) || (num < 8 && c[id + 2] > 0)
            # Middle tiles have higher connectivity
            sc += 25 if num >= 3 && num <= 7
          else
            # Isolated winds/dragons are weak unless paired
            sc += (dragon?(id) ? 15 : 0)
          end
        end
      end

      # Dora / Red / Build affinity
      sc += 55 if t[:red]
      dora_ids.each { |d| sc += 50 if id == d }
      if go_flush
        s = tile_suit(id)
        if s == dom_suit
          sc += 130
        elsif s == :honor
          sc += 40
        else
          sc -= 140
        end
      elsif build_key == :speed
        sc += 35 if simple?(id)
        sc -= 40 if honor?(id)
      end

      scored << [sc, idx]
      idx += 1
    end

    # Sort ascending by keep-value (worst tiles first)
    scored.sort_by! { |pair| pair[0] }

    # Pick weak tiles (never swap locked meld tiles unless all tiles are high)
    sh = shanten(hand)
    limit = sh <= 0 ? 1 : (sh == 1 ? 2 : max_sel)
    limit = max_sel if limit > max_sel

    picks = []
    scored.each do |pair|
      break if picks.size >= limit
      if picks.empty? || pair[0] < 380
        picks << pair[1]
      end
    end
    picks << scored[0][1] if picks.empty?
    picks
  end
end

# ==============================================================================
# MEDAL EVALUATION (0: none, 1: bronze, 2: silver, 3: gold)
# ==============================================================================
def evaluate_medal(cleared_all, total_score, total_yakumans)
  return 0 unless cleared_all
  return 3 if total_yakumans >= 1 || total_score >= 45000
  return 2 if total_score >= 25000
  1
end

def medal_label(rank)
  return "GOLD MEDAL" if rank == 3
  return "SILVER MEDAL" if rank == 2
  return "BRONZE MEDAL" if rank == 1
  ""
end

def medal_color(rank)
  return 10 if rank == 3
  return 7 if rank == 2
  9
end

# ==============================================================================
# VERIFICATION & BALANCE HOOKS
# ==============================================================================
def uk_verify_once(_scene = nil)
  # 1. Pinfu + Tanyao + Iipeiko (2m3m4m 2m3m4m 3p4p5p 6s7s8s 5p5p)
  h1 = [1, 2, 3, 1, 2, 3, 11, 12, 13, 23, 24, 25, 13, 13].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h1 should win" unless MahjongEngine.can_win?(h1)
  r1 = MahjongEngine.evaluate_hand(h1)
  y1 = r1[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h1 missing :tanyao (#{y1})" unless arr_has?(y1, :tanyao)
  raise "uk_verify_once: h1 missing :pinfu (#{y1})" unless arr_has?(y1, :pinfu)
  raise "uk_verify_once: h1 missing :iipeiko (#{y1})" unless arr_has?(y1, :iipeiko)

  # 2. Chiitoitsu (7 distinct pairs)
  h2 = [0, 0, 2, 2, 10, 10, 14, 14, 20, 20, 27, 27, 31, 31].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h2 (7 pairs) should win" unless MahjongEngine.can_win?(h2)
  r2 = MahjongEngine.evaluate_hand(h2)
  y2 = r2[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h2 missing :chiitoitsu" unless arr_has?(y2, :chiitoitsu)

  # 3. Kokushi Musou (13 Orphans)
  h3 = (MahjongEngine::YAOCHU_IDS + [33]).map { |id| { id: id, red: false } }
  raise "uk_verify_once: h3 (kokushi) should win" unless MahjongEngine.can_win?(h3)
  r3 = MahjongEngine.evaluate_hand(h3)
  raise "uk_verify_once: h3 should be yakuman" unless r3[:yakuman]

  # 4. Chinitsu + Ittsuu (1m..9m + 2m3m4m + 5m5m)
  h4 = [0, 1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 4].map { |id| { id: id, red: false } }
  r4 = MahjongEngine.evaluate_hand(h4)
  y4 = r4[:yaku].map { |yk| yk[0] }
  raise "uk_verify_once: h4 missing :chinitsu" unless arr_has?(y4, :chinitsu)
  raise "uk_verify_once: h4 missing :ittsuu" unless arr_has?(y4, :ittsuu)

  # 5. Daisangen (Yakuman)
  h5 = [31, 31, 31, 32, 32, 32, 33, 33, 33, 1, 2, 3, 10, 10].map { |id| { id: id, red: false } }
  r5 = MahjongEngine.evaluate_hand(h5)
  raise "uk_verify_once: h5 should be yakuman" unless r5[:yakuman]

  # 6. Shanten check: 1 tile away from win -> shanten == 0 (tenpai)
  h6 = [1, 2, 3, 1, 2, 3, 11, 12, 13, 23, 24, 25, 13, 27].map { |id| { id: id, red: false } }
  raise "uk_verify_once: h6 should not win" if MahjongEngine.can_win?(h6)
  sh6 = MahjongEngine.shanten(h6)
  raise "uk_verify_once: h6 shanten expected 0, got #{sh6}" unless sh6 == 0

  raise "uk_verify_once: expected 5 floors" unless $floors.size == 5
  raise "uk_verify_once: expected 3 builds" unless $builds.size == 3

  # 7. Medal evaluation rules
  raise "uk_verify_once: medal none failed" unless evaluate_medal(false, 99999, 1) == 0
  raise "uk_verify_once: medal bronze failed" unless evaluate_medal(true, 18000, 0) == 1
  raise "uk_verify_once: medal silver failed" unless evaluate_medal(true, 25000, 0) == 2
  raise "uk_verify_once: medal gold (score) failed" unless evaluate_medal(true, 45000, 0) == 3
  raise "uk_verify_once: medal gold (yakuman) failed" unless evaluate_medal(true, 12000, 1) == 3
  true
end

def uk_verify(scene = nil)
  return true unless scene.is_a?(GameScene)
  raise "Invalid swaps_left: #{scene.swaps_left}" if scene.swaps_left < 0
  raise "Invalid max_swaps: #{scene.max_swaps}" if scene.max_swaps < 1
  raise "Invalid floor: #{scene.floor}" if scene.floor < 1 || scene.floor > 5
  raise "Invalid score: #{scene.total_score}" if scene.total_score < 0
  if scene.phase == :play
    raise "Invalid hand size: #{scene.hand.size}" unless scene.hand.size == 14
  end
  true
end

def check_balance(scene = nil)
  return {} unless scene.is_a?(GameScene)
  avg_han = scene.total_wins > 0 ? (scene.total_han.to_f / scene.total_wins).round : 0
  {
    score: scene.total_score,
    floor_reached: scene.floor,
    floors_cleared: scene.floors_cleared,
    wins: scene.total_wins,
    yakumans: scene.total_yakumans,
    swaps_used: scene.total_swaps_used,
    swaps_saved: scene.total_swaps_saved,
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
# 14-TILE RENDERER (Crisp 31x46 hand tiles: Manzu, Pinzu, Souzu, Winds, Dragons)
# ==============================================================================
module TileDrawer
  def self.draw_tile(tile, x, y, w = 31, h = 46, hovered = false, selected = false, is_dora = false)
    id = tile.is_a?(Hash) ? tile[:id] : tile
    is_red = tile.is_a?(Hash) && tile[:red]

    # Drop shadow
    rectfill(x + 2, y + 2, w, h, 0, 0.45)

    # Jade / Crimson Back Bevel
    back_col = is_red ? 2 : 3
    rectfill(x, y, w, h, back_col)
    rect(x, y, w, h, 0)

    # Ivory Face
    face_col = is_red ? 15 : 7
    rectfill(x + 2, y + 2, w - 4, h - 5, face_col)

    # Dora / Selected / Hovered highlight
    if is_dora
      rect(x + 1, y + 1, w - 2, h - 3, 10)
    end
    if selected
      rect(x - 1, y - 1, w + 2, h + 2, 10, 2)
    elsif hovered
      rect(x - 1, y - 1, w + 2, h + 2, 12, 1)
    end

    suit = MahjongEngine.tile_suit(id)
    num = MahjongEngine.tile_num(id)

    if suit == :man
      print_text("#{num}", x + 3, y + 3, 8, 8)
      k = MahjongEngine::KANJI_NUMS[num - 1]
      print_text(k, x + w / 2, y + 12, 8, 8, 1.0, :center)
      print_text("万", x + w / 2, y + h - 18, 2, 16, 1.0, :center)
    elsif suit == :pin
      col_p = is_red ? 8 : 1
      print_text("#{num}p", x + 3, y + 3, col_p, 8)
      draw_pinzu_art(x + 4, y + 13, w - 8, h - 18, num, is_red)
    elsif suit == :sou
      col_s = (is_red || num == 1) ? 8 : 3
      print_text("#{num}s", x + 3, y + 3, col_s, 8)
      draw_souzu_art(x + 4, y + 13, w - 8, h - 18, num, is_red)
    else
      ch = MahjongEngine::HONOR_CHARS[id - 27]
      if id == 31 # Haku
        rect(x + 5, y + 8, w - 10, h - 16, 12, 2)
        print_text("白", x + w / 2, y + 15, 1, 16, 1.0, :center)
      elsif id == 32 # Hatsu
        print_text("發", x + w / 2, y + 15, 3, 16, 1.0, :center)
      elsif id == 33 # Chun
        print_text("中", x + w / 2, y + 15, 8, 16, 1.0, :center)
      else # Winds E/S/W/N
        print_text(MahjongEngine::HONOR_LABELS[id - 27], x + 3, y + 3, 1, 8)
        print_text(ch, x + w / 2, y + 16, 1, 16, 1.0, :center)
      end
    end

    # Red Dora star / Dora badge
    if is_red
      print_text("★", x + w - 9, y + 3, 8, 8)
    elsif is_dora
      rectfill(x + w - 9, y + 3, 7, 8, 10)
      print_text("D", x + w - 8, y + 3, 0, 8)
    end
  end

  def self.draw_pinzu_art(x, y, w, h, num, is_red)
    cx = x + w / 2
    cy = y + h / 2
    if num == 1
      circfill(cx, cy, 8, is_red ? 8 : 3)
      circfill(cx, cy, 5, 8)
      circfill(cx, cy, 2, 10)
      return
    end
    # Crisp dot patterns for 2p..9p
    col = is_red ? 8 : 1
    r = num >= 7 ? 2 : 3
    pts = case num
    when 2 then [[0.5, 0.25], [0.5, 0.75]]
    when 3 then [[0.25, 0.2], [0.5, 0.5], [0.75, 0.8]]
    when 4 then [[0.28, 0.25], [0.72, 0.25], [0.28, 0.75], [0.72, 0.75]]
    when 5 then [[0.25, 0.22], [0.75, 0.22], [0.5, 0.5], [0.25, 0.78], [0.75, 0.78]]
    when 6 then [[0.28, 0.2], [0.72, 0.2], [0.28, 0.55], [0.72, 0.55], [0.28, 0.82], [0.72, 0.82]]
    when 7 then [[0.22, 0.16], [0.5, 0.25], [0.78, 0.34], [0.28, 0.6], [0.72, 0.6], [0.28, 0.84], [0.72, 0.84]]
    when 8 then [[0.28, 0.15], [0.72, 0.15], [0.28, 0.38], [0.72, 0.38], [0.28, 0.62], [0.72, 0.62], [0.28, 0.85], [0.72, 0.85]]
    else        [[0.2, 0.2], [0.5, 0.2], [0.8, 0.2], [0.2, 0.5], [0.5, 0.5], [0.8, 0.5], [0.2, 0.8], [0.5, 0.8], [0.8, 0.8]]
    end
    pts.each_with_index do |pt, i|
      px = x + (w * pt[0]).to_i
      py = y + (h * pt[1]).to_i
      dc = (is_red || (num == 5 && i == 2) || (num == 6 && i >= 2) || (num == 7 && i >= 3) || (num == 9 && i >= 3 && i <= 5)) ? 8 : col
      circfill(px, py, r, dc)
      pset(px, py, 7)
    end
  end

  def self.draw_souzu_art(x, y, w, h, num, is_red)
    col = is_red ? 8 : 3
    hi = is_red ? 9 : 11
    if num == 1
      cx = x + w / 2
      cy = y + h / 2
      circfill(cx, cy, 7, 3)
      circfill(cx, cy, 4, 11)
      circfill(cx, cy - 1, 2, 8)
      return
    end
    cols = num <= 3 ? num : 3
    rows = num <= 3 ? 1 : (num <= 6 ? 2 : 3)
    drawn = 0
    r = 0
    while r < rows
      row_count = (r == rows - 1) ? (num - drawn) : cols
      row_count = cols if row_count > cols
      stick_h = (h / rows) - 2
      stick_h = 6 if stick_h < 6
      spacing = w / (row_count + 1)
      c = 0
      while c < row_count
        sx = x + spacing * (c + 1) - 1
        sy = y + r * (stick_h + 2) + 1
        scol = (num == 5 && r == 1 && c == 0) ? 8 : col
        rectfill(sx, sy, 3, stick_h, scol)
        line(sx + 1, sy + 1, sx + 1, sy + stick_h - 2, hi)
        drawn += 1
        c += 1
      end
      r += 1
    end
  end
end

# ==============================================================================
# BOT CONTROLLER (:none, :idle, :mash, :human)
# ==============================================================================
class BotController
  def initialize(mode)
    @mode = mode
    @timer = 0
  end

  def active?
    @mode != :none
  end

  def reset_delay
    @timer = $cfg[:bot_delay_min] + rand($cfg[:bot_delay_max] - $cfg[:bot_delay_min] + 1)
  end

  def update(scene)
    return if @mode == :none || @mode == :idle
    @timer -= 1 if @timer > 0
    return if @timer > 0

    if scene.phase == :shop
      if @mode == :mash
        scene.choose_upgrade(0)
        @timer = 6
      else
        scene.choose_upgrade(scene.best_upgrade_for_build)
        reset_delay
      end
      return
    end

    return unless scene.phase == :play

    if @mode == :mash
      # Blindly swaps 1 random tile without forming hands
      scene.execute_swap([rand(14)])
      @timer = 4
      return
    end

    # :human bot
    if scene.can_agari?
      ev = scene.preview_win
      need = scene.floor_target - scene.floor_score
      # Agari immediately if it clears the floor, is Mangan+, or swaps are low
      if ev[:score] >= need || ev[:han] >= 5 || scene.swaps_left <= 3
        scene.trigger_agari!
        reset_delay
        return
      end
    end

    # Check if picking one of the 5 Table Offers reduces shanten!
    best_pick = scene.find_shanten_reducing_offer
    if best_pick && rand(100) >= $cfg[:bot_miss_rate]
      scene.pick_offer(best_pick[0], best_pick[1])
      reset_delay
      return
    end

    picks = MahjongEngine.choose_best_swaps(scene.hand, scene.max_select, scene.build_key, scene.dora_ids)
    # Human miss rate: occasionally drop 1 swap
    if rand(100) < $cfg[:bot_miss_rate] && picks.size > 1
      picks.pop
    end
    scene.execute_swap(picks)
    reset_delay
  end
end

# ==============================================================================
# TITLE SCENE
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
    @best_floor = save_get("best_floor", 0).to_i
    @best_medal = save_get(:best_medal, 0).to_i
    @demo_tiles = [
      { id: 0, red: false }, { id: 4, red: true }, { id: 8, red: false },
      { id: 9, red: false }, { id: 13, red: true }, { id: 17, red: false },
      { id: 18, red: false }, { id: 22, red: true }, { id: 26, red: false },
      { id: 27, red: false }, { id: 31, red: false }, { id: 32, red: false }, { id: 33, red: false }
    ]
    music(:bgm_main, true, 0.55)
  end

  def update
    @tick += 1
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

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      i = 0
      while i < 3
        bx = 24 + i * 148
        if point_in_rect?(mx, my, bx, 112, 136, 44)
          @build_idx = i
          sfx(:tile_click, -1, 0.8)
          return
        end
        i += 1
      end
      if point_in_rect?(mx, my, 92, 170, 138, 28)
        start_game(:none)
        return
      end
      if point_in_rect?(mx, my, 250, 170, 138, 28)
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

    rect(8, 8, 464, 254, 9, 2, 0.75)
    rect(12, 12, 456, 246, 10, 1, 0.45)

    # Decorative 13-orphan tile wave along bottom
    i = 0
    while i < @demo_tiles.size
      tx = 22 + i * 34
      ty = 212 + (sin(@tick * 0.06 + i * 0.55) * 3.0).to_i
      TileDrawer.draw_tile(@demo_tiles[i], tx, ty, 31, 46, false, false, i == 4 || i == 7)
      i += 1
    end

    spr(:hero, 36, 30, false, nil, 0.0, 1.5)

    print_text("TENPAI DUNGEON", 240, 24, 10, 16, 1.0, :center, 0)
    print_text("14-TILE MAHJONG DECKBUILDER", 240, 48, 7, 8, 1.0, :center, 0)
    print_text("SWAP UP TO 5 TILES & BEAT THE TARGET SCORE!", 240, 64, 11, 8, 1.0, :center, 0)

    if @best_score > 0
      best_line = "BEST: #{@best_score}   MAX FLOOR: #{@best_floor}/5"
      best_line += "   [#{medal_label(@best_medal)}]" if @best_medal > 0
      print_text(best_line, 240, 80, @best_medal > 0 ? medal_color(@best_medal) : 15, 8, 1.0, :center, 0)
    else
      print_text("SELECT YOUR CHARM BUILD (←/→ OR TAP)", 240, 80, 6, 8, 1.0, :center, 0)
    end
    print_text("Z:PLAY   X:AUTO DEMO   TAP SUPPORTED", 240, 96, 6, 8, 0.9, :center, 0)

    # 3 Charm Build Cards
    i = 0
    while i < 3
      bkey = $build_order[i]
      b = $builds[bkey]
      bx = 24 + i * 148
      by = 112
      sel = (i == @build_idx)
      rectfill(bx, by, 136, 44, sel ? 1 : 0, 0.9)
      rect(bx, by, 136, 44, sel ? 10 : 5, sel ? 2 : 1)
      print_text(b[:name], bx + 68, by + 6, sel ? 10 : b[:col], 8, 1.0, :center, 0)
      print_text(b[:jp], bx + 68, by + 18, 7, 8, 1.0, :center)
      print_text(b[:short], bx + 68, by + 31, 6, 8, 1.0, :center)
      i += 1
    end

    play_sel = (@menu_idx == 0)
    play_col = ((@tick % 40) < 30) ? 10 : 9
    rectfill(92, 170, 138, 28, play_sel ? 3 : 1, 0.92)
    rect(92, 170, 138, 28, play_sel ? play_col : 6, 2)
    print_text("[ PLAY ]", 161, 180, play_sel ? 7 : 6, 8, 1.0, :center, 0)

    demo_sel = (@menu_idx == 2)
    rectfill(250, 170, 138, 28, demo_sel ? 2 : 1, 0.92)
    rect(250, 170, 138, 28, demo_sel ? 14 : 12, 2)
    print_text("[ AUTO DEMO ]", 319, 180, demo_sel ? 10 : 12, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# GAME SCENE (5-Floor 14-Tile Mahjong Score-Challenge Roguelite)
# ==============================================================================
class GameScene
  attr_reader :floor, :swaps_left, :max_swaps, :max_select, :floor_score, :floor_target
  attr_reader :total_score, :frame, :phase, :hand, :build_key, :dora_ids, :preview_win
  attr_reader :floors_cleared, :total_wins, :total_yakumans
  attr_reader :total_swaps_used, :total_swaps_saved, :total_han, :cleared_all

  def initialize(start_floor = 1, bot_mode = :none, build_key = :any)
    @floor = start_floor < 1 ? 1 : (start_floor > 5 ? 5 : start_floor)
    @bot = BotController.new(bot_mode)
    @demo_mode = (bot_mode == :human && $cfg[:scene] != :play)

    if build_key == :any || $builds[build_key].nil?
      @build_key = $build_order[rand(3)]
    else
      @build_key = build_key
    end

    # Deckbuilder upgrades
    b = $builds[@build_key]
    @charm_lv = 1
    @extra_reds = 0
    @extra_doras = 0
    @bonus_swaps = 0
    @bonus_select = 0
    @score_mult = b[:score_mult]
    @mangan_mult = 1.0
    @purge_winds = b[:start_purge_winds] ? true : false
    @trim_pin = 0
    @trim_sou = 0

    @max_swaps = 9
    @swaps_left = 9
    @max_select = $cfg[:base_max_select] + b[:extra_select]
    @floor_score = 0
    @floor_target = 4000
    @total_score = 0
    @frame = 0

    # Stats for check_balance
    @floors_cleared = 0
    @total_wins = 0
    @total_yakumans = 0
    @total_swaps_used = 0
    @total_swaps_saved = 0
    @total_han = 0
    @cleared_all = false

    @fx = EffectSystem.new
    @cursor = 0
    @selected = []
    @shop_cursor = 0
    @upgrades = []
    @phase = :play
    @phase_timer = 0
    @last_win_info = nil
    @win_banner_timer = 0

    setup_floor(@floor)
    play_floor_music
  end

  def play_floor_music
    fl = $floors[@floor]
    if fl[:is_boss]
      music(:bgm_boss, true, 0.58)
    else
      music(:bgm_main, true, 0.55)
    end
  end

  def setup_floor(fl_num)
    @floor = fl_num
    fl = $floors[@floor]
    @floor_name = fl[:name]
    @floor_jp = fl[:jp]
    @floor_target = fl[:target]
    @floor_score = 0
    @bg_tint = fl[:bg_tint]

    b = $builds[@build_key]
    @max_swaps = fl[:swaps] + b[:extra_swaps] + @bonus_swaps
    @swaps_left = @max_swaps
    @max_select = $cfg[:base_max_select] + b[:extra_select] + @bonus_select
    @max_select = 7 if @max_select > 7

    start_new_hand
    @phase = :play
    @phase_timer = 0
  end

  def build_deck
    deck = []
    id = 0
    while id < 34
      # Deck modification: Purge Winds
      if @purge_winds && MahjongEngine.wind?(id)
        id += 1
        next
      end
      # Deck modification: Trim Pinzu / Souzu copies
      copies = 4
      if MahjongEngine.tile_suit(id) == :pin && @trim_pin > 0
        copies -= @trim_pin * 2
        copies = 0 if copies < 0
      elsif MahjongEngine.tile_suit(id) == :sou && @trim_sou > 0
        copies -= @trim_sou * 2
        copies = 0 if copies < 0
      end

      c = 0
      while c < copies
        is_red = ((id == 4 || id == 13 || id == 22) && c == 0)
        deck << { id: id, red: is_red }
        c += 1
      end
      id += 1
    end

    # Extra Red Dora infusions from upgrades
    red_targets = [4, 13, 22, 2, 6, 11, 15, 20, 24]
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
    @selected = []
    @offers = []
    @offer_win = nil

    # Dora indicators (1 + extra_doras, max 4)
    @dora_indicators = []
    @dora_ids = []
    d_count = 1 + @extra_doras
    d_count = 4 if d_count > 4
    d_count.times do
      break if @deck.empty?
      ind = @deck.pop
      @dora_indicators << ind
      @dora_ids << MahjongEngine.next_dora(ind[:id])
    end

    @hand = []
    14.times { @hand << @deck.pop unless @deck.empty? }
    sort_hand!
    refresh_offers
    @cursor = 0
    recompute_hand_state
  end

  def refresh_offers
    @offers = []
    if @deck.size < 5
      @deck = build_deck
    end
    5.times { @offers << @deck.pop unless @deck.empty? }
  end

  def sort_hand!
    @hand.sort_by! { |t| t[:id] * 2 + (t[:red] ? 1 : 0) }
  end

  def recompute_hand_state
    @shanten = MahjongEngine.shanten(@hand)
    @can_agari = (@shanten == -1)
    @offer_win = nil
    @preview_win = nil

    eval_opts = {
      dora_ids: @dora_ids,
      build_key: @build_key,
      charm_lv: @charm_lv,
      score_mult: @score_mult,
      mangan_mult: @mangan_mult
    }

    if @can_agari
      @preview_win = MahjongEngine.evaluate_hand(@hand, eval_opts)
    elsif @shanten == 0 && !@offers.nil?
      # Check if any Table Offer completes the hand (Offer Ron!)
      best_ev = nil
      best_pair = nil
      @offers.each_with_index do |ot, oidx|
        hidx = 0
        while hidx < @hand.size
          orig = @hand[hidx]
          @hand[hidx] = ot
          if MahjongEngine.can_win?(@hand)
            ev = MahjongEngine.evaluate_hand(@hand, eval_opts)
            if ev && (best_ev.nil? || ev[:score] > best_ev[:score])
              best_ev = ev
              best_pair = [oidx, hidx]
            end
          end
          @hand[hidx] = orig
          hidx += 1
        end
      end
      if best_ev
        @can_agari = true
        @preview_win = best_ev
        @offer_win = best_pair
      end
    end

    # Deck suit counts for right-side deck inspector
    @deck_stats = { man: 0, pin: 0, sou: 0, honor: 0 }
    @deck.each { |t| @deck_stats[MahjongEngine.tile_suit(t[:id])] += 1 }
  end

  def find_shanten_reducing_offer
    return nil if @offers.nil? || @offers.empty? || @shanten <= 0
    # Test swapping the weakest hand tile(s) with each offer tile
    weak = MahjongEngine.choose_best_swaps(@hand, 3, @build_key, @dora_ids)
    best_sh = @shanten
    best_move = nil
    @offers.each_with_index do |ot, oidx|
      weak.each do |hidx|
        orig = @hand[hidx]
        @hand[hidx] = ot
        sh = MahjongEngine.shanten(@hand)
        @hand[hidx] = orig
        if sh < best_sh
          best_sh = sh
          best_move = [oidx, hidx]
        end
      end
    end
    best_move
  end

  def pick_offer(offer_idx, hand_idx = nil)
    return unless @phase == :play
    return if @offers.nil? || offer_idx < 0 || offer_idx >= @offers.size

    # If picking the winning offer tile, trigger Agari immediately!
    if !@offer_win.nil? && @offer_win[0] == offer_idx
      trigger_agari!
      return
    end

    if @swaps_left <= 0
      if !@bot.active? && can_agari?
        sfx(:select, -1, 0.7)
        return
      end
      trigger_out_of_swaps!
      return
    end

    target_h = hand_idx
    if target_h.nil?
      target_h = @selected.empty? ? @cursor : @selected[0]
    end
    return if target_h < 0 || target_h >= @hand.size

    unless $cfg[:god]
      @swaps_left -= 1
      @swaps_left = 0 if @swaps_left < 0
    end
    @total_swaps_used += 1

    old_t = @hand[target_h]
    @river << old_t
    @river.shift if @river.size > 10
    @hand[target_h] = @offers[offer_idx]

    @selected = []
    sort_hand!
    refresh_offers
    sfx(:tile_click, -1, 0.9)
    recompute_hand_state

    if can_agari?
      sfx(:tsumo, -1, 0.9)
      @fx.trigger_flash(4, 10)
    elsif @swaps_left <= 0
      trigger_out_of_swaps!
    end
  end

  def can_agari?
    @phase == :play && @can_agari && !@preview_win.nil?
  end

  def toggle_select(idx)
    return unless @phase == :play
    return if idx < 0 || idx >= @hand.size
    if arr_has?(@selected, idx)
      @selected.delete(idx)
      sfx(:select, -1, 0.5)
    elsif @selected.size < @max_select
      @selected << idx
      sfx(:tile_click, -1, 0.7)
    else
      sfx(:player_hit, -1, 0.35)
    end
  end

  def execute_swap(indices = nil)
    return unless @phase == :play
    picks = indices.nil? ? @selected.dup : indices.dup
    if picks.empty?
      picks = [@cursor]
    end
    # Deduplicate and clamp to valid indices & max_select
    clean = []
    picks.each do |idx|
      if idx >= 0 && idx < @hand.size && !arr_has?(clean, idx) && clean.size < @max_select
        clean << idx
      end
    end
    return if clean.empty?

    if @swaps_left <= 0
      if !@bot.active? && can_agari?
        sfx(:select, -1, 0.7)
        return
      end
      trigger_out_of_swaps!
      return
    end

    # Consume 1 swap
    unless $cfg[:god]
      @swaps_left -= 1
      @swaps_left = 0 if @swaps_left < 0
    end
    @total_swaps_used += 1

    # Reshuffle deck if not enough tiles
    if @deck.size < clean.size
      @deck = build_deck
    end

    # Replace selected tiles
    clean.each do |idx|
      old_t = @hand[idx]
      @river << old_t
      @river.shift if @river.size > 10
      @hand[idx] = @deck.pop
    end

    @selected = []
    sort_hand!
    refresh_offers
    sfx(:tile_click, -1, 0.85)
    recompute_hand_state

    if can_agari?
      sfx(:tsumo, -1, 0.9)
      @fx.trigger_flash(4, 10)
    elsif @swaps_left <= 0
      trigger_out_of_swaps!
    end
  end

  def trigger_agari!
    return unless can_agari?
    res = @preview_win
    return if res.nil?

    if !@offer_win.nil?
      @hand[@offer_win[1]] = @offers[@offer_win[0]]
      sort_hand!
    end

    han = res[:han]
    yakuman = res[:yakuman]
    pts = res[:score]

    @floor_score += pts
    @total_score += pts
    @total_wins += 1
    @total_han += han

    if yakuman
      @total_yakumans += 1
      sfx(:yakuman, -1, 1.0)
      @fx.trigger_hitstop(10)
      @fx.trigger_shake(16, 6)
      @fx.trigger_flash(10, 10)
      @fx.burst(240, 88, 10, 34, 4.0)
      @fx.burst(240, 88, 8, 22, 3.2)
      trace_event(:yakuman, { floor: @floor, han: han, score: pts })
    else
      sfx(:ron, -1, 0.92)
      @fx.trigger_hitstop(5)
      @fx.trigger_shake(8, 4)
      @fx.trigger_flash(5, han >= 5 ? 10 : 11)
      @fx.burst(240, 88, han >= 5 ? 10 : 11, 20, 3.2)
      trace_event(:agari, { floor: @floor, han: han, score: pts, swaps_left: @swaps_left })
    end

    @fx.float_text(240, 62, "+#{pts}!", yakuman ? 10 : 11, 16)

    @last_win_info = {
      rank: res[:rank],
      yaku: res[:yaku],
      han: han,
      score: pts,
      yakuman: yakuman
    }
    @win_banner_timer = 52

    if @floor_score >= @floor_target
      @floors_cleared += 1
      @total_swaps_saved += @swaps_left
      bonus = @swaps_left * $cfg[:swap_clear_bonus]
      @total_score += bonus
      @fx.float_text(82, 54, "+#{bonus} SWAP BONUS!", 10, 8) if bonus > 0
      trace_event(:floor_clear, { floor: @floor, total_score: @total_score, swaps_left: @swaps_left })

      if @floor >= 5
        @cleared_all = true
        @phase = :victory
        save_records!
        sfx(:clear, -1, 1.0)
        trace_event(:clear, { score: @total_score, swaps_saved: @total_swaps_saved, wins: @total_wins })
      else
        setup_shop
        @phase = :shop
        @shop_cursor = 0
        sfx(:clear, -1, 0.85)
      end
    else
      # Still need more points on this floor! Grant +3 bonus swaps for continuing (Renchan!)
      @swaps_left += 3
      @fx.float_text(82, 54, "RENCHAN +3 SWAPS!", 12, 8)
      start_new_hand
    end
  end

  def setup_shop
    b = $builds[@build_key]
    pool = []
    unless @purge_winds
      pool << { id: :purge_winds, title: "PURGE WINDS", jp: "風牌 全追放", desc: "REMOVE E/S/W/N FROM DECK", col: 11 }
    end
    if @trim_pin < 2
      pool << { id: :trim_pin, title: "TRIM PINZU", jp: "筒子 半減", desc: "CUT PINZU (EASIER FLUSH)", col: 12 }
    end
    if @trim_sou < 2
      pool << { id: :trim_sou, title: "TRIM SOUZU", jp: "索子 半減", desc: "CUT SOUZU (EASIER FLUSH)", col: 11 }
    end
    pool << { id: :red_infuse,   title: "RED INFUSION", jp: "赤ドラ +4枚", desc: "+4 RED DORA IN DECK", col: 8 }
    pool << { id: :dora_shrine,  title: "DORA SHRINE",  jp: "ドラ表示 +1", desc: "+1 EXTRA DORA INDICATOR", col: 10 }
    pool << { id: :charm_up,     title: "CHARM LV+#{@charm_lv + 1}", jp: "#{b[:jp]} 強化", desc: "+1 HAN & +0.25x SCORE", col: 10 }
    pool << { id: :extra_swaps,  title: "TIME SANDS",   jp: "手数&交換枠+", desc: "+2 MAX SWAPS & +1 SELECT", col: 12 }
    pool << { id: :mangan_boost, title: "MANGAN SEAL",  jp: "満貫倍率強化", desc: "5+ HAN SCORE x1.35", col: 9 }

    @upgrades = shuffle_arr(pool).take(3)
  end

  def best_upgrade_for_build
    # Smart upgrade priority for :human bot
    pref = if @build_key == :flush
      [:purge_winds, :trim_pin, :trim_sou, :mangan_boost, :charm_up, :dora_shrine, :extra_swaps, :red_infuse]
    elsif @build_key == :riichi
      [:extra_swaps, :mangan_boost, :charm_up, :dora_shrine, :purge_winds, :red_infuse, :trim_pin, :trim_sou]
    else
      [:purge_winds, :charm_up, :extra_swaps, :dora_shrine, :red_infuse, :mangan_boost, :trim_pin, :trim_sou]
    end
    best_i = 0
    best_rank = 99
    @upgrades.each_with_index do |u, idx|
      r = pref.index(u[:id]) || 50
      if r < best_rank
        best_rank = r
        best_i = idx
      end
    end
    best_i
  end

  def choose_upgrade(idx)
    return unless @phase == :shop
    u = @upgrades[idx]
    return if u.nil?

    case u[:id]
    when :purge_winds
      @purge_winds = true
    when :trim_pin
      @trim_pin += 1
    when :trim_sou
      @trim_sou += 1
    when :red_infuse
      @extra_reds += 4
    when :dora_shrine
      @extra_doras += 1
    when :charm_up
      @charm_lv += 1
      @score_mult += 0.25
    when :extra_swaps
      @bonus_swaps += 2
      @bonus_select += 1
    when :mangan_boost
      @mangan_mult *= 1.35
    end

    sfx(:riichi, -1, 0.85)
    trace_event(:upgrade, { floor: @floor, choice: u[:id].to_s })
    setup_floor(@floor + 1)
    play_floor_music
  end

  def trigger_out_of_swaps!
    return if @phase == :gameover
    @phase = :gameover
    save_records!
    sfx(:gameover, -1, 0.95)
    @fx.trigger_hitstop(6)
    @fx.trigger_shake(10, 5)
    @fx.trigger_flash(6, 8)
    @fx.float_text(240, 80, "OUT OF SWAPS!", 8, 16)
    trace_event(:dead, { floor: @floor, frame: @frame, score: @total_score, floor_score: @floor_score, target: @floor_target })
  end

  def save_records!
    best_sc = save_get("best_score", 0).to_i
    save_set("best_score", @total_score) if @total_score > best_sc
    best_fl = save_get("best_floor", 0).to_i
    save_set("best_floor", @floor) if @floor > best_fl
    @medal_rank = evaluate_medal(@phase == :victory, @total_score, @total_yakumans)
    if @medal_rank > 0
      prev_medal = save_get(:best_medal, 0).to_i
      save_set(:best_medal, @medal_rank) if @medal_rank > prev_medal
    end
  end

  def update
    @frame += 1
    @fx.update
    @win_banner_timer -= 1 if @win_banner_timer > 0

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

    return if @fx.hitstop > 0

    if @phase == :play
      if @bot.active?
        @bot.update(self)
      else
        update_play_input
      end
    elsif @phase == :shop
      if @bot.active?
        @bot.update(self)
      else
        update_shop_input
      end
    elsif @phase == :gameover || @phase == :victory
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

    trace({ floor: @floor, swaps_left: @swaps_left, floor_score: @floor_score, score: @total_score, wins: @total_wins })
  end

  def update_play_input
    if btnp(:left)
      @cursor = (@cursor - 1) % @hand.size
      sfx(:select, -1, 0.45)
    elsif btnp(:right)
      @cursor = (@cursor + 1) % @hand.size
      sfx(:select, -1, 0.45)
    elsif btnp(:up)
      toggle_select(@cursor)
    elsif btnp(:down)
      unless @selected.empty?
        @selected = []
        sfx(:select, -1, 0.45)
      end
    end

    # Z (btn 1): Agari if ready & nothing selected, else toggle select
    if btnp(1)
      if can_agari? && @selected.empty?
        trigger_agari!
      else
        toggle_select(@cursor)
      end
      return
    end

    # X (btn 2): Swap selected tiles (or cursor tile if none selected)
    if btnp(2)
      execute_swap
      return
    end

    # Mouse / Touch controls
    mx = mouse_x
    my = mouse_y
    i = 0
    while i < @hand.size
      tx = tile_slot_x(i)
      if point_in_rect?(mx, my, tx, 190, 31, 70)
        @cursor = i
        if btnp(:mouse_l)
          toggle_select(i)
          return
        end
      end
      i += 1
    end

    if btnp(:mouse_l)
      # Table Offer tiles (5 tiles at y=84..130)
      if !@offers.nil?
        oi = 0
        while oi < @offers.size
          ox = 171 + oi * 35
          if point_in_rect?(mx, my, ox, 84, 31, 46)
            pick_offer(oi)
            return
          end
          oi += 1
        end
      end
      # [ AGARI! ] button (left)
      if can_agari? && point_in_rect?(mx, my, 12, 152, 154, 28)
        trigger_agari!
        return
      end
      # [ SWAP ] button (center)
      if point_in_rect?(mx, my, 174, 152, 166, 28)
        execute_swap
        return
      end
      # [ CLEAR SEL ] button (right)
      if !@selected.empty? && point_in_rect?(mx, my, 348, 152, 120, 28)
        @selected = []
        sfx(:select, -1, 0.5)
        return
      end
    end
  end

  def update_shop_input
    if btnp(:left)
      @shop_cursor = (@shop_cursor - 1) % @upgrades.size
      sfx(:select, -1, 0.65)
    elsif btnp(:right)
      @shop_cursor = (@shop_cursor + 1) % @upgrades.size
      sfx(:select, -1, 0.65)
    elsif btnp(1)
      choose_upgrade(@shop_cursor)
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      i = 0
      while i < @upgrades.size
        rx = 26 + i * 148
        if point_in_rect?(mx, my, rx, 92, 136, 102)
          choose_upgrade(i)
          return
        end
        i += 1
      end
    end
  end

  def tile_slot_x(i)
    10 + i * 33
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.48, tint: @bg_tint)

    @fx.apply_camera
    draw_table
    @fx.draw_particles
    @fx.draw_floats
    camera(0, 0)

    draw_hud
    draw_action_bar
    draw_hand

    draw_win_banner if @win_banner_timer > 0 && !@last_win_info.nil?
    draw_shop_overlay if @phase == :shop
    draw_end_overlay if @phase == :gameover || @phase == :victory
    @fx.draw_flash
  end

  def draw_hud
    rectfill(0, 0, 480, 24, 0, 0.9)
    line(0, 24, 480, 24, 9)

    print_text("FLR #{@floor}/5", 8, 8, 10, 8)
    b = $builds[@build_key]
    print_text("#{b[:name]} LV#{@charm_lv}", 68, 8, b[:col], 8)

    # Dora preview
    print_text("DORA:", 198, 8, 6, 8)
    @dora_ids.each_with_index do |did, idx|
      lbl = MahjongEngine.tile_label(did)
      dx = 234 + idx * 23
      rectfill(dx, 4, 20, 15, 7)
      rect(dx, 4, 20, 15, 10)
      dc = did <= 8 ? 8 : (did <= 17 ? 1 : (did <= 26 ? 3 : 2))
      print_text(lbl, dx + 10, 8, dc, 8, 1.0, :center)
    end

    if @demo_mode
      rectfill(390, 3, 86, 17, 2)
      rect(390, 3, 86, 17, 14)
      print_text("EXIT DEMO", 433, 8, 10, 8, 1.0, :center)
    else
      print_text("TOTAL #{@total_score}", 472, 8, 7, 8, 1.0, :right)
    end
  end

  def draw_table
    # Left Panel: Target Score & Remaining Swaps
    rectfill(12, 30, 140, 114, 0, 0.78)
    rect(12, 30, 140, 114, 9, 1)
    print_text(@floor_jp, 82, 36, 10, 8, 1.0, :center, 0)
    print_text("TARGET", 22, 50, 6, 8)
    print_text("#{@floor_target}", 142, 50, 10, 8, 1.0, :right)
    print_text("SCORE", 22, 62, 6, 8)
    print_text("#{@floor_score}", 142, 62, 11, 8, 1.0, :right)

    # Progress bar
    rectfill(20, 76, 124, 10, 1)
    ratio = @floor_score.to_f / @floor_target
    ratio = 1.0 if ratio > 1.0
    rectfill(21, 77, (ratio * 122).to_i, 8, ratio >= 1.0 ? 10 : 11)
    rect(20, 76, 124, 10, 7)

    # Swaps Left (Remaining Turns)
    low_t = (@swaps_left <= 2)
    s_lbl = (@swaps_left == 0 && can_agari?) ? "LAST CHANCE!" : "SWAPS #{@swaps_left}/#{@max_swaps}"
    s_col = low_t ? (((@frame % 14) < 7) ? 8 : 10) : 7
    print_text(s_lbl, 82, 98, s_col, 8, 1.0, :center, 0)
    rectfill(20, 112, 124, 10, 0)
    sw_r = @swaps_left.to_f / @max_swaps
    sw_r = 1.0 if sw_r > 1.0
    sw_col = @swaps_left > 4 ? 12 : (@swaps_left > 2 ? 9 : 8)
    rectfill(21, 113, (sw_r * 122).to_i, 8, sw_col)
    rect(20, 112, 124, 10, low_t ? 10 : 7)
    print_text("MAX SEL: #{@max_select} TILES", 82, 129, 6, 8, 1.0, :center)

    # Center Felt Table: Live Hand Status + 5 Table Offer Tiles (Pick or Ron!)
    rectfill(160, 30, 196, 114, 3, 0.58)
    rect(160, 30, 196, 114, can_agari? ? 10 : 9, can_agari? ? 2 : 1)

    if can_agari?
      ev = @preview_win
      hdr = @offer_win.nil? ? "TSUMO AGARI!" : "OFFER RON!"
      print_text("#{hdr} #{ev[:rank]} +#{ev[:score]}", 258, 36, 10, 8, 1.0, :center, 0)
      y_str = ev[:yaku].map { |yk| yk[1] }.take(3).join(" + ")
      print_text(y_str, 258, 50, 7, 8, 1.0, :center)
      need = @floor_target - @floor_score
      hint = ev[:score] >= need ? "CLEARS FLOOR! PRESS Z/TAP" : "NEED #{need - ev[:score]} MORE"
      print_text(hint, 258, 64, ev[:score] >= need ? 11 : 9, 8, 1.0, :center, 0)
    else
      sh_txt = @shanten == 0 ? "TENPAI! (1 AWAY)" : "#{@shanten}-SHANTEN"
      sh_col = @shanten == 0 ? 10 : (@shanten == 1 ? 11 : 7)
      print_text(sh_txt, 258, 38, sh_col, 8, 1.0, :center, 0)
      print_text("TABLE OFFER (TAP TO PICK)", 258, 54, 15, 8, 1.0, :center)
      print_text("OR SELECT HAND & SWAP", 258, 67, 6, 8, 1.0, :center)
    end

    # Draw 5 Table Offer Tiles
    if !@offers.nil?
      oi = 0
      while oi < @offers.size
        ot = @offers[oi]
        ox = 171 + oi * 35
        oy = 84
        is_win_offer = (!@offer_win.nil? && @offer_win[0] == oi)
        is_d = arr_has?(@dora_ids, ot[:id])
        TileDrawer.draw_tile(ot, ox, oy, 31, 46, false, is_win_offer, is_d)
        if is_win_offer
          print_text("WIN!", ox + 15, oy - 9, 10, 8, 1.0, :center, 0)
        end
        oi += 1
      end
    end

    # Right Panel: Deck Composition & Multipliers
    rectfill(364, 30, 104, 114, 0, 0.78)
    rect(364, 30, 104, 114, 9, 1)
    print_text("DECK: #{@deck.size}", 416, 36, 10, 8, 1.0, :center, 0)
    print_text("MAN: #{@deck_stats[:man]}", 374, 52, 8, 8)
    print_text("PIN: #{@deck_stats[:pin]}", 374, 64, 12, 8)
    print_text("SOU: #{@deck_stats[:sou]}", 374, 76, 11, 8)
    print_text("HON: #{@deck_stats[:honor]}", 374, 88, 15, 8)
    sm_str = (@score_mult * 100).round / 100.0
    print_text("MULT: x#{sm_str}", 374, 106, 10, 8)
    if @mangan_mult > 1.01
      mm_str = (@mangan_mult * 100).round / 100.0
      print_text("5+HAN x#{mm_str}", 374, 120, 9, 8)
    else
      print_text("RED5: +#{@extra_reds}", 374, 120, 8, 8)
    end
  end

  def draw_action_bar
    # Left button: [ AGARI! ]
    if can_agari?
      pulse = (@frame % 20) < 14
      rectfill(12, 152, 154, 28, 8)
      rect(12, 152, 154, 28, pulse ? 10 : 7, 2)
      print_text("AGARI! +#{@preview_win[:score]}", 89, 162, 7, 8, 1.0, :center, 0)
    else
      rectfill(12, 152, 154, 28, 0, 0.55)
      rect(12, 152, 154, 28, 5)
      print_text("SELECTED: #{@selected.size}/#{@max_select}", 89, 162, 6, 8, 1.0, :center)
    end

    # Center button: [ SWAP ]
    has_sel = !@selected.empty?
    rectfill(174, 152, 166, 28, has_sel ? 3 : 1, 0.92)
    rect(174, 152, 166, 28, has_sel ? 10 : 6, has_sel ? 2 : 1)
    sw_txt = has_sel ? "SWAP #{@selected.size} (X/TAP)" : "SWAP 1 (X/TAP)"
    print_text(sw_txt, 257, 162, has_sel ? 7 : 6, 8, 1.0, :center, 0)

    # Right button: [ CLEAR SEL ]
    rectfill(348, 152, 120, 28, has_sel ? 2 : 0, 0.7)
    rect(348, 152, 120, 28, has_sel ? 14 : 5)
    print_text("CLEAR (↓)", 408, 162, has_sel ? 7 : 5, 8, 1.0, :center)
  end

  def draw_hand
    rectfill(0, 188, 480, 82, 0, 0.72)
    line(0, 188, 480, 188, 5)

    i = 0
    while i < @hand.size
      t = @hand[i]
      tx = tile_slot_x(i)
      hov = (i == @cursor && @phase == :play)
      sel = arr_has?(@selected, i)
      ty = sel ? 198 : (hov ? 206 : 212)
      is_d = arr_has?(@dora_ids, t[:id])
      TileDrawer.draw_tile(t, tx, ty, 31, 46, hov, sel, is_d)
      if sel
        print_text("▲", tx + 15, ty - 9, 10, 8, 1.0, :center)
      elsif hov
        trifill(tx + 12, ty - 5, tx + 19, ty - 5, tx + 15, ty - 1, 12)
      end
      i += 1
    end
  end

  def draw_win_banner
    info = @last_win_info
    rectfill(56, 46, 368, 76, 0, 0.94)
    rect(56, 46, 368, 76, info[:yakuman] ? 10 : 11, 2)
    print_text(info[:rank], 240, 54, 10, 16, 1.0, :center, 0)
    y_names = info[:yaku].map { |yk| yk[1] }.take(4).join(" + ")
    print_text(y_names, 240, 78, 7, 8, 1.0, :center)
    print_text("#{info[:han]} HAN  =>  +#{info[:score]} PTS!", 240, 96, 11, 8, 1.0, :center, 0)
  end

  def draw_shop_overlay
    rectfill(0, 0, 480, 270, 0, 0.82)
    print_text("FLOOR #{@floor} CLEARED!", 240, 26, 10, 16, 1.0, :center, 0)
    print_text("CHOOSE 1 DECK UPGRADE (←/→ + Z OR TAP)", 240, 54, 7, 8, 1.0, :center, 0)
    print_text("TOTAL SCORE: #{@total_score}", 240, 70, 11, 8, 1.0, :center, 0)

    i = 0
    while i < @upgrades.size
      u = @upgrades[i]
      rx = 26 + i * 148
      ry = 92
      sel = (i == @shop_cursor)
      rectfill(rx, ry, 136, 102, sel ? 1 : 0, 0.95)
      rect(rx, ry, 136, 102, sel ? 10 : u[:col], sel ? 2 : 1)
      print_text(u[:title], rx + 68, ry + 14, u[:col], 8, 1.0, :center, 0)
      print_text(u[:jp], rx + 68, ry + 34, 7, 8, 1.0, :center)
      print_text(u[:desc], rx + 68, ry + 56, 6, 8, 1.0, :center)
      print_text("[ SELECT ]", rx + 68, ry + 82, sel ? 10 : 6, 8, 1.0, :center)
      i += 1
    end
  end

  def draw_end_overlay
    rectfill(0, 0, 480, 270, 0, 0.85)
    is_win = (@phase == :victory)
    print_text(is_win ? "DUNGEON CONQUERED!" : "OUT OF SWAPS...", 240, 42, is_win ? 10 : 8, 16, 1.0, :center, 0)
    print_text("TOTAL SCORE: #{@total_score}   FLOOR: #{@floor}/5", 240, 82, 7, 8, 1.0, :center, 0)
    print_text("WINS: #{@total_wins}   YAKUMAN: #{@total_yakumans}", 240, 104, 11, 8, 1.0, :center, 0)
    print_text("SWAPS USED: #{@total_swaps_used}   SAVED: #{@total_swaps_saved}", 240, 124, 15, 8, 1.0, :center, 0)
    if @medal_rank.to_i > 0
      print_text("EARNED: #{medal_label(@medal_rank)}", 240, 152, medal_color(@medal_rank), 12, 1.0, :center, 0)
    end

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
