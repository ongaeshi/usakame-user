# ==============================================================================
# 78. SHISEN BLITZ
# ------------------------------------------------------------------------------
# 光る二角取り経路とコンボタイマー・ドラ牌延長で駆け抜ける爽快・麻雀牌二角取り（四川省）
# 320x320 正方形（スマホ縦最適） / 1ファイル完結 / クラスベースシーン / 4ch中華BGM / タップ完全対応
#
# 【操作方法】
#   マウス / スマホタップ : 同じ牌を2枚タップして二角取り消去、[HINT]/[SHUFFLE]タップ
#   ← / → / ↑ / ↓      : 盤面カーソル移動
#   Z (ボタン1)         : 牌を選択 / 解除 / ステージ継続コンティニュー
#   X (ボタン2)         : ヒント表示（時間コストあり）
# ==============================================================================

config(
  width: 320,
  height: 320,
  scale: 2.0,
  title: "78. SHISEN BLITZ",
  save_id: "shisen_blitz",
  save_salt: "p7g78shb",
  pad: false
)

# --- Shallow Config & Balance Table ---
$cfg = {
  w: 320,
  h: 320,
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  bot: arg(:bot, :none),         # :none | :idle | :mash | :human
  god: arg(:god, false),

  # Board geometry (8x6 max grid with large 34x34 tiles for mobile portrait tap!)
  tile_w: 34,
  tile_h: 34,
  board_top: 56,
  board_cx: 160,

  # Timing & Combo balance (60 FPS)
  base_time_sec: 18.0,
  max_time_sec: 30.0,
  match_time_bonus: 0.15,
  dora_time_bonus: 2.8,
  fever_extra_bonus: 0.15,
  combo_window_frames: 180,      # 3.0 sec combo decay window
  fever_combo_threshold: 5,
  miss_time_penalty: 3.0,
  hint_time_penalty: 1.5,
  shuffle_time_penalty: 3.0,
  hint_cooldown_frames: 120,
  pinch_time_sec: 9.0,

  # Scoring & Medal thresholds
  base_pair_score: 100,
  dora_score_mult: 3,
  stage_clear_time_mult: 80,
  all_clear_bonus: 3000,
  gold_score_req: 55000,
  silver_score_req: 35000,

  # Human-like bot parameters
  bot_scan_min: 11,              # Reaction delay (frames) before 1st tile pick
  bot_scan_max: 18,
  bot_second_min: 5,             # Delay before 2nd tile pick
  bot_second_max: 9,
  bot_miss_rate: 12,             # % chance to misclick a non-connectable pair
  bot_dora_pref: 80              # % chance to prioritize a reachable dora pair
}

# 5 Stages with progressive board size & gimmicks (max 8x6 = 92 pairs total)
$stages = {
  1 => {
    name: "BAMBOO HALL",
    jp: "壱ノ卓・入門",
    cols: 6,
    rows: 4,
    gimmick: :normal,
    gimmick_label: "NORMAL",
    time_sec: 18.0,
    dora_kinds: 1,
    stones: [],
    bg_tint: "#174E42"
  },
  2 => {
    name: "JADE CASCADE",
    jp: "弐ノ卓・重力落下",
    cols: 8,
    rows: 4,
    gimmick: :gravity,
    gimmick_label: "GRAVITY ↓",
    time_sec: 18.0,
    dora_kinds: 1,
    stones: [],
    bg_tint: "#1A4A58"
  },
  3 => {
    name: "CRIMSON TIDE",
    jp: "参ノ卓・左寄せ",
    cols: 8,
    rows: 5,
    gimmick: :slide_left,
    gimmick_label: "SLIDE ←",
    time_sec: 19.0,
    dora_kinds: 1,
    stones: [],
    bg_tint: "#4C2538"
  },
  4 => {
    name: "IRON GATE",
    jp: "四ノ卓・石壁",
    cols: 8,
    rows: 6,
    gimmick: :normal,
    gimmick_label: "STONE WALL",
    time_sec: 19.5,
    dora_kinds: 2,
    stones: [[4, 3], [5, 3], [4, 4], [5, 4]],
    bg_tint: "#3B314A"
  },
  5 => {
    name: "DRAGON PALACE",
    jp: "最終卓・龍宮",
    cols: 8,
    rows: 6,
    gimmick: :gravity,
    gimmick_label: "GRAV + STONE",
    time_sec: 18.5,
    dora_kinds: 2,
    stones: [[3, 3], [6, 3], [3, 4], [6, 4]],
    bg_tint: "#1D2C58"
  }
}

# Medal evaluator (0: none, 1: bronze, 2: silver, 3: gold)
def evaluate_medal(cleared_all, continues, score)
  return 0 unless cleared_all
  return 3 if continues == 0 && score >= $cfg[:gold_score_req]
  return 2 if continues == 0 || (continues <= 1 && score >= $cfg[:silver_score_req])
  1
end

def medal_name(rank)
  return "GOLD MEDAL" if rank == 3
  return "SILVER MEDAL" if rank == 2
  return "BRONZE MEDAL" if rank == 1
  "NONE"
end

def medal_color(rank)
  return 10 if rank == 3
  return 6 if rank == 2
  return 9 if rank == 1
  5
end

def medal_sprite(rank)
  return :medal_gold if rank == 3
  return :medal_silver if rank == 2
  :medal_bronze
end

# --- Portable Array Helpers (mrubyedge safe) ---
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
# MAHJONG TILE DEFINITIONS & SHISEN-SHO (2-TURN) ENGINE
# ==============================================================================
# Tile IDs (0..33):
#   0..8   : Manzu (1m..9m)
#   9..17  : Pinzu (1p..9p)
#   18..26 : Souzu (1s..9s)
#   27..30 : Winds (East, South, West, North)
#   31..33 : Dragons (Haku, Hatsu, Chun)
# Special cell value:
#   nil    : Empty cell (passable)
#   -1     : Stone block (impassable obstacle)
# ==============================================================================
module ShisenEngine
  STONE = -1
  KANJI_NUMS = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
  HONOR_CHARS = ["東", "南", "西", "北", "白", "發", "中"]
  HONOR_LABELS = ["E", "S", "W", "N", "W", "G", "R"]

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

  # Create a padded grid of (rows + 2) x (cols + 2) initialized to nil.
  # Playable coordinates are c in 1..cols, r in 1..rows.
  # Outer border (c=0, c=cols+1, r=0, r=rows+1) is always nil for 2-turn routing.
  def self.make_empty_grid(cols, rows)
    grid = []
    r = 0
    while r < rows + 2
      row = []
      c = 0
      while c < cols + 2
        row << nil
        c += 1
      end
      grid << row
      r += 1
    end
    grid
  end

  # Check if straight line strictly between (c1, r1) and (c2, r2) is clear.
  def self.line_clear?(grid, c1, r1, c2, r2)
    if r1 == r2
      min_c = c1 < c2 ? c1 : c2
      max_c = c1 > c2 ? c1 : c2
      c = min_c + 1
      while c < max_c
        return false unless grid[r1][c].nil?
        c += 1
      end
      return true
    elsif c1 == c2
      min_r = r1 < r2 ? r1 : r2
      max_r = r1 > r2 ? r1 : r2
      r = min_r + 1
      while r < max_r
        return false unless grid[r][c1].nil?
        r += 1
      end
      return true
    end
    false
  end

  # Find a valid Shisen-Sho path (0, 1, or 2 turns) between (c1, r1) and (c2, r2).
  # Returns [path_points, turns] where path_points is [[c, r], ...] or nil if no path.
  def self.find_path(grid, cols, rows, c1, r1, c2, r2)
    return nil if c1 == c2 && r1 == r2
    t1 = grid[r1][c1]
    t2 = grid[r2][c2]
    return nil if t1.nil? || t2.nil? || t1 == STONE || t2 == STONE
    return nil if t1 != t2

    # 0 turns: same row or same col
    if (r1 == r2 || c1 == c2) && line_clear?(grid, c1, r1, c2, r2)
      return [[[c1, r1], [c2, r2]], 0]
    end

    # 1 turn: two candidate corners (c1, r2) and (c2, r1)
    if grid[r2][c1].nil? && line_clear?(grid, c1, r1, c1, r2) && line_clear?(grid, c1, r2, c2, r2)
      return [[[c1, r1], [c1, r2], [c2, r2]], 1]
    end
    if grid[r1][c2].nil? && line_clear?(grid, c1, r1, c2, r1) && line_clear?(grid, c2, r1, c2, r2)
      return [[[c1, r1], [c2, r1], [c2, r2]], 1]
    end

    # 2 turns: scan shortest horizontal/vertical bridge first for clean visuals
    best_path = nil
    best_dist = 999999

    # Horizontal scan: bridge at column c (0..cols+1)
    c = 0
    while c <= cols + 1
      if c != c1 && c != c2
        if grid[r1][c].nil? && grid[r2][c].nil?
          if line_clear?(grid, c1, r1, c, r1) &&
             line_clear?(grid, c, r1, c, r2) &&
             line_clear?(grid, c, r2, c2, r2)
            dist = (c - c1).abs + (r2 - r1).abs + (c2 - c).abs
            if dist < best_dist
              best_dist = dist
              best_path = [[c1, r1], [c, r1], [c, r2], [c2, r2]]
            end
          end
        end
      end
      c += 1
    end

    # Vertical scan: bridge at row r (0..rows+1)
    r = 0
    while r <= rows + 1
      if r != r1 && r != r2
        if grid[r][c1].nil? && grid[r][c2].nil?
          if line_clear?(grid, c1, r1, c1, r) &&
             line_clear?(grid, c1, r, c2, r) &&
             line_clear?(grid, c2, r, c2, r2)
            dist = (r - r1).abs + (c2 - c1).abs + (r2 - r).abs
            if dist < best_dist
              best_dist = dist
              best_path = [[c1, r1], [c1, r], [c2, r], [c2, r2]]
            end
          end
        end
      end
      r += 1
    end

    return [best_path, 2] unless best_path.nil?
    nil
  end

  # Find all currently connectable pairs on the board.
  # Returns array of hashes: { c1:, r1:, c2:, r2:, id:, path:, turns: }
  def self.find_all_pairs(grid, cols, rows)
    by_id = {}
    r = 1
    while r <= rows
      c = 1
      while c <= cols
        val = grid[r][c]
        if !val.nil? && val != STONE
          by_id[val] ||= []
          by_id[val] << [c, r]
        end
        c += 1
      end
      r += 1
    end

    pairs = []
    by_id.each do |id, coords|
      n = coords.size
      i = 0
      while i < n
        a = coords[i]
        j = i + 1
        while j < n
          b = coords[j]
          res = find_path(grid, cols, rows, a[0], a[1], b[0], b[1])
          if !res.nil?
            pairs << {
              c1: a[0], r1: a[1],
              c2: b[0], r2: b[1],
              id: id,
              path: res[0],
              turns: res[1]
            }
          end
          j += 1
        end
        i += 1
      end
    end
    pairs
  end

  # Count remaining non-stone tiles
  def self.count_tiles(grid, cols, rows)
    cnt = 0
    r = 1
    while r <= rows
      c = 1
      while c <= cols
        val = grid[r][c]
        cnt += 1 if !val.nil? && val != STONE
        c += 1
      end
      r += 1
    end
    cnt
  end

  # Apply stage gimmick after removing a pair
  def self.apply_gimmick!(grid, cols, rows, gimmick)
    if gimmick == :gravity
      c = 1
      while c <= cols
        # Segment column by stones so tiles fall onto stones or bottom
        r_bot = rows
        while r_bot >= 1
          if grid[r_bot][c] == STONE
            r_bot -= 1
            next
          end
          # Find top of this non-stone segment
          r_top = r_bot
          while r_top > 1 && grid[r_top - 1][c] != STONE
            r_top -= 1
          end
          # Compact tiles downward within [r_top..r_bot]
          write_r = r_bot
          read_r = r_bot
          while read_r >= r_top
            val = grid[read_r][c]
            unless val.nil?
              grid[write_r][c] = val
              grid[read_r][c] = nil if write_r != read_r
              write_r -= 1
            end
            read_r -= 1
          end
          r_bot = r_top - 1
        end
        c += 1
      end
    elsif gimmick == :slide_left
      r = 1
      while r <= rows
        c_left = 1
        while c_left <= cols
          if grid[r][c_left] == STONE
            c_left += 1
            next
          end
          c_right = c_left
          while c_right < cols && grid[r][c_right + 1] != STONE
            c_right += 1
          end
          write_c = c_left
          read_c = c_left
          while read_c <= c_right
            val = grid[r][read_c]
            unless val.nil?
              grid[r][write_c] = val
              grid[r][read_c] = nil if write_c != read_c
              write_c += 1
            end
            read_c += 1
          end
          c_left = c_right + 1
        end
        r += 1
      end
    end
  end

  # Generate a stage board with guaranteed playable opening pairs
  def self.generate_board(stage_def)
    cols = stage_def[:cols]
    rows = stage_def[:rows]
    stones = stage_def[:stones]

    grid = make_empty_grid(cols, rows)
    stones.each do |pt|
      grid[pt[1]][pt[0]] = STONE
    end

    # Collect playable slots
    slots = []
    r = 1
    while r <= rows
      c = 1
      while c <= cols
        slots << [c, r] if grid[r][c].nil?
        c += 1
      end
      r += 1
    end

    total = slots.size
    # Choose tile kinds (4 of each, plus 2 of one extra kind if total % 4 == 2)
    all_kinds = shuffle_arr((0..33).to_a)
    pool = []
    kind_idx = 0
    while pool.size + 4 <= total
      k = all_kinds[kind_idx % all_kinds.size]
      4.times { pool << k }
      kind_idx += 1
    end
    if pool.size + 2 == total
      k = all_kinds[kind_idx % all_kinds.size]
      2.times { pool << k }
      kind_idx += 1
    end

    # Pick Dora tile kinds from actually used kinds
    used_kinds = []
    pool.each { |k| used_kinds << k unless arr_has?(used_kinds, k) }
    dora_ids = shuffle_arr(used_kinds).take(stage_def[:dora_kinds])

    # Shuffle until at least 3 playable pairs exist at start
    tries = 0
    while tries < 20
      shuffled = shuffle_arr(pool)
      i = 0
      while i < slots.size
        pos = slots[i]
        grid[pos[1]][pos[0]] = shuffled[i]
        i += 1
      end
      pairs = find_all_pairs(grid, cols, rows)
      break if pairs.size >= 3
      tries += 1
    end

    { grid: grid, dora_ids: dora_ids, total_tiles: total }
  end

  # Shuffle remaining tiles in place, guaranteeing at least 1 valid pair if tiles > 0
  def self.shuffle_remaining!(grid, cols, rows)
    coords = []
    vals = []
    r = 1
    while r <= rows
      c = 1
      while c <= cols
        v = grid[r][c]
        if !v.nil? && v != STONE
          coords << [c, r]
          vals << v
        end
        c += 1
      end
      r += 1
    end
    return false if coords.empty?

    tries = 0
    while tries < 24
      shuf = shuffle_arr(vals)
      i = 0
      while i < coords.size
        pt = coords[i]
        grid[pt[1]][pt[0]] = shuf[i]
        i += 1
      end
      return true unless find_all_pairs(grid, cols, rows).empty?
      tries += 1
    end

    # Fallback: place one identical pair adjacent on top-most available slots
    if coords.size >= 2
      target_id = vals[0]
      second_idx = -1
      k = 1
      while k < vals.size
        if vals[k] == target_id
          second_idx = k
          break
        end
        k += 1
      end
      if second_idx > 0
        tmp = vals[1]
        vals[1] = vals[second_idx]
        vals[second_idx] = tmp
      end
      i = 0
      while i < coords.size
        pt = coords[i]
        grid[pt[1]][pt[0]] = vals[i]
        i += 1
      end
    end
    true
  end
end

# ==============================================================================
# EFFECT SYSTEM (Hitstop, Shake, Particles, Glowing Laser Paths, Floating Text)
# ==============================================================================
class EffectSystem
  attr_reader :hitstop

  def initialize
    @hitstop = 0
    @shake_timer = 0
    @shake_amt = 0
    @flash_timer = 0
    @flash_col = 7
    @particles = []
    @lasers = []
    @rings = []
    @floats = []
  end

  def trigger_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def trigger_shake(frames, amt)
    @shake_timer = frames if frames > @shake_timer
    @shake_amt = amt if amt > @shake_amt
  end

  def trigger_flash(frames, col)
    @flash_timer = frames
    @flash_col = col
  end

  def add_laser(points_px, col, is_dora = false)
    @lasers << {
      pts: points_px,
      col: col,
      is_dora: is_dora,
      life: is_dora ? 22 : 16,
      max_life: is_dora ? 22 : 16
    }
  end

  def spawn_burst(x, y, col, count = 10)
    count.times do
      ang = rand(628) / 100.0
      spd = 0.8 + rand(24) / 10.0
      @particles << {
        x: x.to_f,
        y: y.to_f,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd - 0.6,
        col: col,
        life: 16 + rand(12),
        max_life: 28,
        size: 1 + rand(2)
      }
    end
  end

  def spawn_ring(x, y, col, max_r = 18)
    @rings << { x: x, y: y, col: col, r: 4.0, max_r: max_r.to_f, life: 14, max_life: 14 }
  end

  def spawn_float(text, x, y, col = 10, size = 8)
    @floats << {
      text: text,
      x: x.to_f,
      y: y.to_f,
      vy: -0.55,
      col: col,
      size: size,
      life: 44
    }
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

    @lasers.each { |l| l[:life] -= 1 }
    @lasers.reject! { |l| l[:life] <= 0 }

    @rings.each do |rg|
      rg[:life] -= 1
      t = 1.0 - (rg[:life].to_f / rg[:max_life])
      rg[:r] = 4.0 + (rg[:max_r] - 4.0) * t
    end
    @rings.reject! { |rg| rg[:life] <= 0 }

    @floats.each do |f|
      f[:y] += f[:vy]
      f[:life] -= 1
    end
    @floats.reject! { |f| f[:life] <= 0 }
  end

  def apply_camera
    if @shake_timer > 0 && @shake_amt > 0
      ox = rand(-@shake_amt..@shake_amt)
      oy = rand(-@shake_amt..@shake_amt)
      camera(ox, oy)
    else
      camera(0, 0)
    end
  end

  def draw_lasers
    return if @lasers.empty? && @rings.empty?
    blend(:add)
    @rings.each do |rg|
      al = rg[:life].to_f / rg[:max_life]
      circ(rg[:x], rg[:y], rg[:r].to_i, rg[:col], 2, al * 0.85)
    end
    @lasers.each do |l|
      t = l[:life].to_f / l[:max_life]
      pts = l[:pts]
      # Outer neon glow
      polyline(pts, l[:col], l[:is_dora] ? 8 : 6, t * 0.45)
      # Mid beam
      polyline(pts, l[:is_dora] ? 10 : l[:col], l[:is_dora] ? 4 : 3, t * 0.85)
      # Bright white core
      polyline(pts, 7, 1, t)
      # Endpoint flares
      p0 = pts[0]
      p1 = pts[pts.size - 1]
      r = (t * (l[:is_dora] ? 11 : 8)).to_i
      if r >= 1
        circfill(p0[0], p0[1], r, l[:col], t * 0.65)
        circfill(p1[0], p1[1], r, l[:col], t * 0.65)
        circfill(p0[0], p0[1], r / 2, 7, t)
        circfill(p1[0], p1[1], r / 2, 7, t)
      end
    end
    blend(:normal)
  end

  def draw_particles
    @particles.each do |p|
      al = p[:life] > 10 ? 1.0 : (p[:life].to_f / 10.0)
      rectfill(p[:x].to_i, p[:y].to_i, p[:size], p[:size], p[:col], al)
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
      al = (@flash_timer.to_f / 10.0) * 0.38
      al = 0.38 if al > 0.38
      rectfill(0, 0, $cfg[:w], $cfg[:h], @flash_col, al)
    end
  end
end

# ==============================================================================
# COMPACT MAHJONG TILE RENDERER (Crisp 28x30 tiles for 14x6 wide Shisen board)
# ==============================================================================
module TileDrawer
  def self.draw_tile(id, x, y, w, h, opts = {})
    selected = opts[:selected]
    hovered  = opts[:hovered]
    is_dora  = opts[:dora]
    is_hint  = opts[:hint]
    frame    = opts[:frame] || 0

    if id == ShisenEngine::STONE
      rectfill(x + 2, y + 2, w, h, 0, 0.5)
      rectfill(x, y, w, h, 5)
      rectfill(x + 2, y + 2, w - 4, h - 5, 1)
      spr(:stone_tile, x + (w - 16) / 2, y + (h - 16) / 2)
      rect(x, y, w, h, 0)
      return
    end

    # Drop shadow
    rectfill(x + 2, y + 2, w, h, 0, 0.45)

    # Tile back bevel (gold tint for dora, jade green for normal)
    back_col = is_dora ? 9 : 3
    rectfill(x, y, w, h, back_col)
    rect(x, y, w, h, 0)

    # Ivory face
    face_col = is_dora ? 15 : 7
    rectfill(x + 2, y + 2, w - 4, h - 5, face_col)

    # Highlight borders
    if is_dora
      dcol = (frame % 32) < 22 ? 10 : 9
      rect(x + 1, y + 1, w - 2, h - 3, dcol)
    end
    if is_hint
      hcol = (frame % 16) < 10 ? 11 : 10
      rect(x - 1, y - 1, w + 2, h + 2, hcol, 2)
    end
    if selected
      rect(x - 1, y - 1, w + 2, h + 2, 10, 2)
    elsif hovered
      rect(x - 1, y - 1, w + 2, h + 2, 12, 1)
    end

    suit = ShisenEngine.tile_suit(id)
    num  = ShisenEngine.tile_num(id)

    if suit == :man
      print_text("#{num}", x + 3, y + 3, 8, 8)
      print_text(ShisenEngine::KANJI_NUMS[num - 1], x + w / 2 + 2, y + 3, 8, 8, 1.0, :center)
      print_text("万", x + w / 2, y + 13, 2, 12, 1.0, :center)
    elsif suit == :pin
      print_text("#{num}", x + 3, y + 3, 1, 8)
      draw_pinzu(x + 4, y + 10, w - 8, h - 14, num)
    elsif suit == :sou
      col_s = (num == 1) ? 8 : 3
      print_text("#{num}", x + 3, y + 3, col_s, 8)
      draw_souzu(x + 4, y + 10, w - 8, h - 14, num)
    else
      ch = ShisenEngine::HONOR_CHARS[id - 27]
      if id == 31 # Haku
        rect(x + 5, y + 5, w - 10, h - 12, 12, 2)
        print_text("白", x + w / 2, y + 9, 1, 12, 1.0, :center)
      elsif id == 32 # Hatsu
        print_text("發", x + w / 2, y + 8, 3, 14, 1.0, :center)
      elsif id == 33 # Chun
        print_text("中", x + w / 2, y + 8, 8, 14, 1.0, :center)
      else # Winds
        print_text(ShisenEngine::HONOR_LABELS[id - 27], x + 3, y + 3, 1, 8)
        print_text(ch, x + w / 2 + 1, y + 11, 1, 12, 1.0, :center)
      end
    end

    if is_dora
      rectfill(x + w - 8, y + 2, 6, 7, 10)
      print_text("D", x + w - 7, y + 2, 0, 8)
    end
  end

  def self.draw_pinzu(x, y, w, h, num)
    cx = x + w / 2
    cy = y + h / 2
    if num == 1
      circfill(cx, cy, 6, 3)
      circfill(cx, cy, 4, 8)
      circfill(cx, cy, 1, 10)
      return
    end
    r = num >= 7 ? 2 : 2
    pts = case num
    when 2 then [[0.5, 0.25], [0.5, 0.78]]
    when 3 then [[0.22, 0.2], [0.5, 0.5], [0.78, 0.8]]
    when 4 then [[0.26, 0.25], [0.74, 0.25], [0.26, 0.75], [0.74, 0.75]]
    when 5 then [[0.24, 0.22], [0.76, 0.22], [0.5, 0.5], [0.24, 0.78], [0.76, 0.78]]
    when 6 then [[0.26, 0.18], [0.74, 0.18], [0.26, 0.52], [0.74, 0.52], [0.26, 0.84], [0.74, 0.84]]
    when 7 then [[0.2, 0.16], [0.5, 0.26], [0.8, 0.36], [0.26, 0.62], [0.74, 0.62], [0.26, 0.86], [0.74, 0.86]]
    when 8 then [[0.26, 0.14], [0.74, 0.14], [0.26, 0.38], [0.74, 0.38], [0.26, 0.62], [0.74, 0.62], [0.26, 0.86], [0.74, 0.86]]
    else        [[0.2, 0.2], [0.5, 0.2], [0.8, 0.2], [0.2, 0.5], [0.5, 0.5], [0.8, 0.5], [0.2, 0.8], [0.5, 0.8], [0.8, 0.8]]
    end
    pts.each_with_index do |pt, i|
      px = x + (w * pt[0]).to_i
      py = y + (h * pt[1]).to_i
      dc = ((num == 5 && i == 2) || (num == 6 && i >= 2) || (num == 7 && i >= 3) || (num == 9 && i >= 3 && i <= 5)) ? 8 : 1
      circfill(px, py, r, dc)
      pset(px, py, 7)
    end
  end

  def self.draw_souzu(x, y, w, h, num)
    if num == 1
      cx = x + w / 2
      cy = y + h / 2
      circfill(cx, cy, 5, 3)
      circfill(cx, cy, 3, 11)
      pset(cx, cy - 1, 8)
      return
    end
    cols = num <= 3 ? num : 3
    rows = num <= 3 ? 1 : (num <= 6 ? 2 : 3)
    drawn = 0
    r = 0
    while r < rows
      rc = (r == rows - 1) ? (num - drawn) : cols
      rc = cols if rc > cols
      sh = (h / rows) - 1
      sh = 4 if sh < 4
      sp = w / (rc + 1)
      c = 0
      while c < rc
        sx = x + sp * (c + 1) - 1
        sy = y + r * (sh + 1)
        sc = (num == 5 && r == 1 && c == 0) ? 8 : 3
        rectfill(sx, sy, 2, sh, sc)
        pset(sx + 1, sy, 11)
        drawn += 1
        c += 1
      end
      r += 1
    end
  end

  # Mini tile icon for HUD Dora indicator (16x18)
  def self.draw_mini_tile(id, x, y)
    rectfill(x, y, 16, 18, 9)
    rectfill(x + 1, y + 1, 14, 15, 7)
    rect(x, y, 16, 18, 10)
    suit = ShisenEngine.tile_suit(id)
    num  = ShisenEngine.tile_num(id)
    if suit == :man
      print_text("#{num}", x + 8, y + 2, 8, 8, 1.0, :center)
      print_text("m", x + 8, y + 9, 2, 8, 1.0, :center)
    elsif suit == :pin
      print_text("#{num}", x + 8, y + 2, 1, 8, 1.0, :center)
      print_text("p", x + 8, y + 9, 12, 8, 1.0, :center)
    elsif suit == :sou
      print_text("#{num}", x + 8, y + 2, 3, 8, 1.0, :center)
      print_text("s", x + 8, y + 9, 3, 8, 1.0, :center)
    else
      ch = ShisenEngine::HONOR_CHARS[id - 27]
      col = id == 33 ? 8 : (id == 32 ? 3 : 1)
      print_text(ch, x + 8, y + 4, col, 8, 1.0, :center)
    end
  end
end

# ==============================================================================
# BOT CONTROLLER (:none | :idle | :mash | :human)
# ==============================================================================
class BotController
  def initialize(mode)
    @mode = mode
    @timer = 12
    @pending_second = nil
  end

  def reset
    @timer = 12
    @pending_second = nil
  end

  def update(scene)
    return if @mode == :none || @mode == :idle
    return unless scene.phase == :play

    @timer -= 1
    return if @timer > 0

    if @mode == :mash
      # Naive masher: rapidly clicks random occupied cells without checking paths
      @timer = 4 + rand(4)
      occupied = scene.occupied_cells
      return if occupied.empty?
      pt = occupied[rand(occupied.size)]
      scene.select_cell(pt[0], pt[1])
      return
    end

    # :human bot
    if !@pending_second.nil?
      pt = @pending_second
      @pending_second = nil
      @timer = $cfg[:bot_scan_min] + rand($cfg[:bot_scan_max] - $cfg[:bot_scan_min] + 1)
      # Combo flow slightly speeds up scanning
      @timer = (@timer * 0.85).to_i if scene.combo >= 3
      @timer = 8 if @timer < 8
      scene.select_cell(pt[0], pt[1])
      return
    end

    pairs = scene.cached_pairs
    if pairs.empty?
      @timer = 10
      return
    end

    # Human misclick chance: pick two same-type tiles that are NOT connectable (or random tile)
    if rand(100) < $cfg[:bot_miss_rate]
      bad = scene.find_non_connectable_pair
      if !bad.nil?
        scene.select_cell(bad[0][0], bad[0][1])
        @pending_second = bad[1]
        @timer = $cfg[:bot_second_min] + rand($cfg[:bot_second_max] - $cfg[:bot_second_min] + 1)
        return
      end
    end

    # Human preference: prioritize Dora pairs (75%) and lower-turn (easier to spot) pairs
    dora_pairs = []
    easy_pairs = []
    pairs.each do |p|
      dora_pairs << p if arr_has?(scene.dora_ids, p[:id])
      easy_pairs << p if p[:turns] <= 1
    end

    chosen = nil
    if !dora_pairs.empty? && rand(100) < $cfg[:bot_dora_pref]
      chosen = dora_pairs[rand(dora_pairs.size)]
    elsif !easy_pairs.empty? && rand(100) < 70
      chosen = easy_pairs[rand(easy_pairs.size)]
    else
      chosen = pairs[rand(pairs.size)]
    end

    scene.select_cell(chosen[:c1], chosen[:r1])
    @pending_second = [chosen[:c2], chosen[:r2]]
    @timer = $cfg[:bot_second_min] + rand($cfg[:bot_second_max] - $cfg[:bot_second_min] + 1)
  end
end

# ==============================================================================
# TITLE SCENE (Tap [ PLAY ] & [ AUTO DEMO ] + High Score)
# ==============================================================================
class TitleScene
  def initialize
    @tick = 0
    @cursor = 0
    @best_score = save_get(:best_score, 0).to_i
    @best_stage = save_get(:best_stage, 0).to_i
    @best_medal = save_get(:best_medal, 0).to_i
    music(:bgm_main, 0.5)
  end

  def update
    @tick += 1

    if btnp(:left) || btnp(:right) || btnp(:up) || btnp(:down)
      @cursor = 1 - @cursor
      sfx(:select)
    end

    if btnp(1)
      sfx(:dora_match)
      if @cursor == 0
        run GameScene.new(1, :none)
      else
        run GameScene.new(1, :human, true)
      end
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      # [ PLAY ] button: x=24..152, y=214..252
      if mx >= 24 && mx <= 152 && my >= 214 && my <= 252
        sfx(:dora_match)
        run GameScene.new(1, :none)
        return
      end
      # [ AUTO DEMO ] button: x=168..296, y=214..252
      if mx >= 168 && mx <= 296 && my >= 214 && my <= 252
        sfx(:dora_match)
        run GameScene.new(1, :human, true)
        return
      end
    end
  end

  def draw
    cls(1)
    bg(:cave, tint: "#164A3E", dim: 0.48)

    # Decorative Mahjong table border (320x320 square)
    rect(8, 8, 304, 304, 9, 2)
    rect(12, 12, 296, 296, 10, 1)

    # Emblem & Title Banner
    spr(:dragon_emblem, 144, 22)
    print_text("SHISEN BLITZ", 160, 62, 10, 24, 1.0, :center, 0)
    print_text("光速・麻雀二角取り ＆ ドラ牌延長", 160, 92, 7, 8, 1.0, :center, 0)

    # Decorative floating tiles (5 crisp 34x34 tiles)
    sample_ids = [0, 9, 18, 27, 33]
    sample_ids.each_with_index do |tid, i|
      tx = 39 + i * 52
      ty = 118 + (Math.sin((@tick * 0.06) + i * 0.8) * 4).to_i
      TileDrawer.draw_tile(tid, tx, ty, 34, 34, { dora: (tid == 33 || tid == 0), frame: @tick })
    end

    # Glowing demo laser connecting left & right sample tiles
    if (@tick % 90) < 40
      al = 1.0 - ((@tick % 90) / 40.0)
      blend(:add)
      pts = [[56, 135], [56, 109], [264, 109], [264, 135]]
      polyline(pts, 10, 5, al * 0.5)
      polyline(pts, 7, 1, al)
      blend(:normal)
    end

    # Best Record & Earned Medal Badge
    if @best_medal > 0
      spr(medal_sprite(@best_medal), 84, 164)
      print_text(medal_name(@best_medal), 170, 168, medal_color(@best_medal), 8, 1.0, :center, 0)
      print_text("BEST: #{@best_score} (STG #{@best_stage}/5)", 160, 186, 11, 8, 1.0, :center, 0)
    elsif @best_score > 0
      print_text("BEST: #{@best_score}  (STAGE #{@best_stage}/5)", 160, 174, 11, 8, 1.0, :center, 0)
      print_text("CLEAR ALL 5 FOR GOLD/SILVER/BRONZE!", 160, 190, 15, 8, 1.0, :center)
    else
      print_text("MATCH PAIRS IN <= 2 TURNS!", 160, 172, 15, 8, 1.0, :center, 0)
      print_text("DORA EXTENDS TIME! AIM FOR GOLD!", 160, 188, 10, 8, 1.0, :center)
    end

    # Large Mobile-Friendly [ PLAY ] & [ AUTO DEMO ] Tap Buttons
    pulse_col = (@tick % 40) < 30 ? 10 : 7
    rectfill(24, 214, 128, 38, @cursor == 0 ? 3 : 1)
    rect(24, 214, 128, 38, @cursor == 0 ? pulse_col : 6, 2)
    print_text("[ PLAY ]", 88, 229, 7, 8, 1.0, :center, 0)

    rectfill(168, 214, 128, 38, @cursor == 1 ? 2 : 1)
    rect(168, 214, 128, 38, @cursor == 1 ? pulse_col : 6, 2)
    print_text("[ AUTO DEMO ]", 232, 229, 7, 8, 1.0, :center, 0)

    # High-duty-cycle prompt
    p_col = (@tick % 40) < 30 ? 10 : 6
    print_text("TAP BUTTON OR PRESS Z TO START", 160, 272, p_col, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# GAME SCENE (Core Shisen-Sho Gameplay, 5 Stages, Gimmicks, Combo & Dora)
# ==============================================================================
class GameScene
  attr_reader :stage, :phase, :score, :combo, :max_combo, :time_left, :max_time
  attr_reader :pairs_matched, :dora_matches, :misses, :shuffles, :stages_cleared
  attr_reader :cleared_all, :frame, :grid, :cols, :rows, :dora_ids, :selected, :cached_pairs
  attr_reader :continues, :medal_rank

  def initialize(start_stage = 1, bot_mode = :none, is_demo = false)
    @stage = start_stage
    @stage = 1 if @stage < 1 || @stage > 5
    @bot_mode = bot_mode
    @is_demo = is_demo
    @bot = BotController.new(@bot_mode)
    @fx = EffectSystem.new

    @score = 0
    @stage_start_score = 0
    @continues = 0
    @medal_rank = 0
    @combo = 0
    @max_combo = 0
    @combo_timer = 0
    @pairs_matched = 0
    @dora_matches = 0
    @misses = 0
    @shuffles = 0
    @stages_cleared = 0
    @cleared_all = false
    @frame = 0

    @phase = :play       # :play | :stage_clear | :victory | :gameover
    @phase_timer = 0
    @hint_pair = nil
    @hint_timer = 0
    @hint_cd = 0
    @pinch_bgm = false
    @dead_logged = false
    @clear_logged = false

    setup_stage(@stage, false)
    music(:bgm_main, 0.55)
  end

  def setup_stage(st, is_continue = false)
    @stage = st
    @sdef = $stages[st]
    @cols = @sdef[:cols]
    @rows = @sdef[:rows]
    @gimmick = @sdef[:gimmick]
    @stage_start_score = @score unless is_continue

    gen = ShisenEngine.generate_board(@sdef)
    @grid = gen[:grid]
    @dora_ids = gen[:dora_ids]
    @total_tiles = gen[:total_tiles]
    @tiles_left = @total_tiles

    @max_time = $cfg[:max_time_sec]
    @time_left = @sdef[:time_sec]
    @selected = nil
    @cursor_c = (@cols / 2) + 1
    @cursor_r = (@rows / 2) + 1
    @hint_pair = nil
    @hint_timer = 0
    @hint_cd = 0
    @combo = 0
    @combo_timer = 0
    @phase = :play
    @phase_timer = 0

    @board_x0 = $cfg[:board_cx] - (@cols * $cfg[:tile_w]) / 2
    @board_y0 = $cfg[:board_top] + ((6 - @rows) * $cfg[:tile_h]) / 2

    @cached_pairs = ShisenEngine.find_all_pairs(@grid, @cols, @rows)
    @bot.reset
    update_bgm_mood
  end

  def continue_current_stage
    @continues += 1
    @score = @stage_start_score
    sfx(:dora_match)
    setup_stage(@stage, true)
    @fx.spawn_float("CONTINUE STG #{@stage}!", 160, 148, 10, 12)
    trace_event(:continue, { stage: @stage, continues: @continues })
  end

  def cell_to_px(c, r)
    [
      @board_x0 + (c - 1) * $cfg[:tile_w],
      @board_y0 + (r - 1) * $cfg[:tile_h]
    ]
  end

  def cell_center_px(c, r)
    [
      @board_x0 + (c - 1) * $cfg[:tile_w] + $cfg[:tile_w] / 2,
      @board_y0 + (r - 1) * $cfg[:tile_h] + $cfg[:tile_h] / 2
    ]
  end

  def occupied_cells
    res = []
    r = 1
    while r <= @rows
      c = 1
      while c <= @cols
        v = @grid[r][c]
        res << [c, r] if !v.nil? && v != ShisenEngine::STONE
        c += 1
      end
      r += 1
    end
    res
  end

  def find_non_connectable_pair
    by_id = {}
    r = 1
    while r <= @rows
      c = 1
      while c <= @cols
        v = @grid[r][c]
        if !v.nil? && v != ShisenEngine::STONE
          by_id[v] ||= []
          by_id[v] << [c, r]
        end
        c += 1
      end
      r += 1
    end
    by_id.each do |id, coords|
      next if coords.size < 2
      a = coords[0]
      b = coords[1]
      if ShisenEngine.find_path(@grid, @cols, @rows, a[0], a[1], b[0], b[1]).nil?
        return [a, b]
      end
    end
    nil
  end

  def update_bgm_mood
    return if @phase != :play
    want_pinch = (@time_left <= $cfg[:pinch_time_sec])
    if want_pinch && !@pinch_bgm
      @pinch_bgm = true
      music(:bgm_pinch, 0.55)
    elsif !want_pinch && @pinch_bgm
      @pinch_bgm = false
      music(:bgm_main, 0.55)
    end
  end

  def update
    @frame += 1
    @fx.update

    # Demo exit on corner tap or button 2
    if @is_demo
      if btnp(2) || (btnp(:mouse_l) && mouse_x >= 250 && mouse_y <= 28)
        sfx(:select)
        run TitleScene.new
        return
      end
    end

    if @fx.hitstop > 0
      return
    end

    if @phase == :stage_clear
      @phase_timer -= 1
      if @phase_timer <= 0 || (!@is_demo && @bot_mode == :none && (btnp(1) || btnp(:mouse_l)))
        if @stage < 5
          setup_stage(@stage + 1, false)
        else
          finish_victory
        end
      end
      return
    end

    if @phase == :victory || @phase == :gameover
      @phase_timer += 1
      if @is_demo && @phase_timer >= 150
        run GameScene.new(1, :human, true)
        return
      end
      if !@is_demo && @bot_mode == :none
        if btnp(1)
          if @phase == :gameover
            continue_current_stage
          else
            sfx(:dora_match)
            run GameScene.new(1, :none)
          end
          return
        elsif btnp(2)
          sfx(:select)
          run TitleScene.new
          return
        elsif btnp(:mouse_l)
          mx = mouse_x
          my = mouse_y
          if mx >= 20 && mx <= 154 && my >= 252 && my <= 288
            if @phase == :gameover
              continue_current_stage
            else
              sfx(:dora_match)
              run GameScene.new(1, :none)
            end
            return
          elsif mx >= 166 && mx <= 300 && my >= 252 && my <= 288
            sfx(:select)
            run TitleScene.new
            return
          end
        end
      end
      return
    end

    # --- Active Play Phase ---
    unless $cfg[:god]
      @time_left -= 1.0 / 60.0
    end
    update_bgm_mood

    if @combo > 0
      @combo_timer -= 1
      if @combo_timer <= 0
        @combo = 0
      end
    end

    @hint_timer -= 1 if @hint_timer > 0
    @hint_cd -= 1 if @hint_cd > 0
    @hint_pair = nil if @hint_timer <= 0

    if @time_left <= 0.0
      @time_left = 0.0
      finish_gameover
      return
    end

    # Input: Bot or Human
    if @bot_mode != :none
      @bot.update(self)
    else
      handle_human_input
    end

    # Per-frame lightweight trace (no-op when --trace / --stats disabled)
    trace({
      stage: @stage,
      score: @score,
      combo: @combo,
      tiles: @tiles_left,
      time: (@time_left * 10).to_i
    })
  end

  def handle_human_input
    if btnp(:left)
      @cursor_c = @cursor_c > 1 ? @cursor_c - 1 : @cols
      sfx(:select, -1, 0.35)
    elsif btnp(:right)
      @cursor_c = @cursor_c < @cols ? @cursor_c + 1 : 1
      sfx(:select, -1, 0.35)
    elsif btnp(:up)
      @cursor_r = @cursor_r > 1 ? @cursor_r - 1 : @rows
      sfx(:select, -1, 0.35)
    elsif btnp(:down)
      @cursor_r = @cursor_r < @rows ? @cursor_r + 1 : 1
      sfx(:select, -1, 0.35)
    end

    if btnp(1)
      select_cell(@cursor_c, @cursor_r)
    elsif btnp(2)
      use_hint
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      # Bottom action bar buttons (y: 286..316)
      if my >= 286 && my <= 316
        if mx >= 10 && mx <= 154
          use_hint
          return
        elsif mx >= 166 && mx <= 310
          use_manual_shuffle
          return
        end
      end

      # Board tile tap
      rel_x = mx - @board_x0
      rel_y = my - @board_y0
      if rel_x >= 0 && rel_y >= 0
        c = (rel_x / $cfg[:tile_w]).to_i + 1
        r = (rel_y / $cfg[:tile_h]).to_i + 1
        if c >= 1 && c <= @cols && r >= 1 && r <= @rows
          @cursor_c = c
          @cursor_r = r
          select_cell(c, r)
        end
      end
    end
  end

  def select_cell(c, r)
    return if @phase != :play
    val = @grid[r][c]
    return if val.nil? || val == ShisenEngine::STONE

    if @selected.nil?
      @selected = [c, r]
      sfx(:select)
      return
    end

    sc = @selected[0]
    sr = @selected[1]
    if sc == c && sr == r
      @selected = nil
      sfx(:select, -1, 0.4, 0.85)
      return
    end

    res = ShisenEngine.find_path(@grid, @cols, @rows, sc, sr, c, r)
    if !res.nil?
      execute_match(sc, sr, c, r, val, res[0], res[1])
    else
      execute_miss(c, r)
    end
  end

  def execute_match(c1, r1, c2, r2, tile_id, path, turns)
    @selected = nil
    @hint_pair = nil
    @grid[r1][c1] = nil
    @grid[r2][c2] = nil
    @tiles_left -= 2
    @pairs_matched += 1

    # Combo & Fever
    @combo += 1
    @max_combo = @combo if @combo > @max_combo
    @combo_timer = $cfg[:combo_window_frames]
    is_fever = (@combo >= $cfg[:fever_combo_threshold])
    is_dora = arr_has?(@dora_ids, tile_id)

    # Time extension & Scoring
    t_gain = is_dora ? $cfg[:dora_time_bonus] : $cfg[:match_time_bonus]
    t_gain += $cfg[:fever_extra_bonus] if is_fever
    @time_left += t_gain
    @time_left = @max_time if @time_left > @max_time

    mult = @combo > 10 ? 10 : @combo
    pts = $cfg[:base_pair_score] * mult
    pts *= $cfg[:dora_score_mult] if is_dora
    pts = (pts * 1.25).to_i if is_fever
    @score += pts

    # Convert path grid points to screen pixel coordinates
    pts_px = path.map { |pt| cell_center_px(pt[0], pt[1]) }
    l_col = is_dora ? 10 : (is_fever ? 14 : 12)
    @fx.add_laser(pts_px, l_col, is_dora)

    p1 = cell_center_px(c1, r1)
    p2 = cell_center_px(c2, r2)
    @fx.spawn_burst(p1[0], p1[1], l_col, is_dora ? 14 : 8)
    @fx.spawn_burst(p2[0], p2[1], l_col, is_dora ? 14 : 8)
    @fx.spawn_ring(p1[0], p1[1], l_col, is_dora ? 24 : 18)
    @fx.spawn_ring(p2[0], p2[1], l_col, is_dora ? 24 : 18)

    mid_x = (p1[0] + p2[0]) / 2
    mid_y = (p1[1] + p2[1]) / 2 - 6
    if is_dora
      @dora_matches += 1
      @fx.spawn_float("DORA! +#{t_gain.round(1)}s +#{pts}", mid_x, mid_y, 10, 8)
      @fx.trigger_hitstop(3)
      @fx.trigger_shake(6, 3)
      @fx.trigger_flash(7, 10)
      sfx(:dora_match)
      trace_event(:dora_match, { stage: @stage, combo: @combo, score: @score })
    else
      lbl = @combo >= 2 ? "#{@combo}x +#{pts}" : "+#{pts}"
      @fx.spawn_float(lbl, mid_x, mid_y, is_fever ? 14 : 11, 8)
      @fx.trigger_hitstop(2)
      pitch = 0.92 + (@combo > 12 ? 12 : @combo) * 0.06
      sfx(:match, -1, 0.72, pitch)
    end

    if @combo == $cfg[:fever_combo_threshold]
      @fx.spawn_float("FEVER TIME!", 160, 152, 10, 16)
      sfx(:fever)
      trace_event(:combo5, { stage: @stage, score: @score })
    end

    # Apply stage gimmick (gravity / slide_left)
    ShisenEngine.apply_gimmick!(@grid, @cols, @rows, @gimmick)

    # Check Stage Clear
    if @tiles_left <= 0
      handle_stage_clear
      return
    end

    # Recompute playable pairs; auto-shuffle on deadlock
    @cached_pairs = ShisenEngine.find_all_pairs(@grid, @cols, @rows)
    if @cached_pairs.empty?
      ShisenEngine.shuffle_remaining!(@grid, @cols, @rows)
      @cached_pairs = ShisenEngine.find_all_pairs(@grid, @cols, @rows)
      @shuffles += 1
      @combo = 0
      @combo_timer = 0
      @fx.spawn_float("DEADLOCK! SHUFFLE", 160, 154, 9, 8)
      sfx(:shuffle)
      trace_event(:shuffle, { stage: @stage, auto: 1 })
    end
  end

  def execute_miss(c, r)
    @selected = nil
    @misses += 1
    @combo = 0
    @combo_timer = 0
    unless $cfg[:god]
      @time_left -= $cfg[:miss_time_penalty]
      @time_left = 0.0 if @time_left < 0.0
    end
    pt = cell_center_px(c, r)
    @fx.spawn_float("MISS -#{$cfg[:miss_time_penalty]}s", pt[0], pt[1] - 6, 8, 8)
    @fx.trigger_shake(6, 3)
    @fx.trigger_flash(5, 8)
    sfx(:miss)
    trace_event(:hit, { stage: @stage, misses: @misses })
  end

  def use_hint
    return if @phase != :play || @hint_cd > 0 || @cached_pairs.empty?
    @hint_pair = @cached_pairs[0]
    @hint_timer = 90
    @hint_cd = $cfg[:hint_cooldown_frames]
    unless $cfg[:god]
      @time_left -= $cfg[:hint_time_penalty]
      @time_left = 0.1 if @time_left < 0.1
    end
    @fx.spawn_float("HINT -#{$cfg[:hint_time_penalty]}s", 82, 266, 11, 8)
    sfx(:hint)
  end

  def use_manual_shuffle
    return if @phase != :play || @tiles_left <= 0
    ShisenEngine.shuffle_remaining!(@grid, @cols, @rows)
    @cached_pairs = ShisenEngine.find_all_pairs(@grid, @cols, @rows)
    @selected = nil
    @shuffles += 1
    @combo = 0
    @combo_timer = 0
    unless $cfg[:god]
      @time_left -= $cfg[:shuffle_time_penalty]
      @time_left = 0.1 if @time_left < 0.1
    end
    @fx.spawn_float("SHUFFLE -#{$cfg[:shuffle_time_penalty]}s", 238, 266, 9, 8)
    sfx(:shuffle)
    trace_event(:shuffle, { stage: @stage, auto: 0 })
  end

  def handle_stage_clear
    @stages_cleared += 1
    time_bonus = (@time_left * $cfg[:stage_clear_time_mult]).to_i
    @score += time_bonus
    @fx.spawn_float("STAGE #{@stage} CLEAR! +#{time_bonus}", 160, 146, 10, 12)
    @fx.trigger_flash(10, 11)
    sfx(:stage_clear)
    trace_event(:stage_clear, { stage: @stage, score: @score, time_bonus: time_bonus })

    if @stage >= 5
      finish_victory
    else
      @phase = :stage_clear
      @phase_timer = 45
    end
  end

  def finish_victory
    @score += $cfg[:all_clear_bonus] unless @cleared_all
    @cleared_all = true
    @medal_rank = evaluate_medal(true, @continues, @score)
    @phase = :victory
    @phase_timer = 0
    save_records
    sfx(:victory)
    unless @clear_logged
      @clear_logged = true
      trace_event(:clear, { score: @score, max_combo: @max_combo, dora: @dora_matches, medal: @medal_rank })
    end
  end

  def finish_gameover
    @phase = :gameover
    @phase_timer = 0
    save_records
    sfx(:gameover)
    unless @dead_logged
      @dead_logged = true
      trace_event(:dead, { stage: @stage, score: @score, pairs: @pairs_matched })
    end
  end

  def save_records
    return if @is_demo || @bot_mode != :none
    prev_score = save_get(:best_score, 0).to_i
    save_set(:best_score, @score) if @score > prev_score
    prev_stage = save_get(:best_stage, 0).to_i
    save_set(:best_stage, @stages_cleared) if @stages_cleared > prev_stage
    if @medal_rank > 0
      prev_medal = save_get(:best_medal, 0).to_i
      save_set(:best_medal, @medal_rank) if @medal_rank > prev_medal
    end
  end

  def draw
    cls(1)
    bg(:cave, tint: @sdef[:bg_tint], dim: 0.42)

    @fx.apply_camera
    draw_board
    @fx.draw_lasers
    @fx.draw_particles
    @fx.draw_floats
    camera(0, 0)

    draw_hud
    draw_bottom_bar
    @fx.draw_flash

    draw_stage_clear_overlay if @phase == :stage_clear
    draw_end_overlay if @phase == :victory || @phase == :gameover
  end

  def draw_board
    # Felt table backdrop with outer routing lane visible
    bw = @cols * $cfg[:tile_w]
    bh = @rows * $cfg[:tile_h]
    is_fever = (@combo >= $cfg[:fever_combo_threshold])
    border_col = is_fever ? ((@frame % 16) < 8 ? 10 : 14) : 9
    rectfill(@board_x0 - 14, @board_y0 - 6, bw + 28, bh + 12, 0, 0.52)
    rect(@board_x0 - 14, @board_y0 - 6, bw + 28, bh + 12, border_col, is_fever ? 2 : 1)

    # Subtle gimmick direction guide on board frame
    if @gimmick == :gravity
      print_text("↓", @board_x0 - 9, @board_y0 + bh / 2 - 4, 12, 8)
      print_text("↓", @board_x0 + bw + 3, @board_y0 + bh / 2 - 4, 12, 8)
    elsif @gimmick == :slide_left
      print_text("←", @board_x0 - 11, @board_y0 + bh / 2 - 4, 14, 8)
      print_text("←", @board_x0 + bw + 3, @board_y0 + bh / 2 - 4, 14, 8)
    end

    r = 1
    while r <= @rows
      c = 1
      while c <= @cols
        val = @grid[r][c]
        unless val.nil?
          pos = cell_to_px(c, r)
          is_sel = (!@selected.nil? && @selected[0] == c && @selected[1] == r)
          is_hov = (@bot_mode == :none && @cursor_c == c && @cursor_r == r && @phase == :play)
          is_dora = (val != ShisenEngine::STONE && arr_has?(@dora_ids, val))
          is_hint = (!@hint_pair.nil? &&
                     ((@hint_pair[:c1] == c && @hint_pair[:r1] == r) ||
                      (@hint_pair[:c2] == c && @hint_pair[:r2] == r)))
          ty = is_sel ? pos[1] - 2 : pos[1]
          TileDrawer.draw_tile(val, pos[0], ty, $cfg[:tile_w], $cfg[:tile_h], {
            selected: is_sel,
            hovered: is_hov,
            dora: is_dora,
            hint: is_hint,
            frame: @frame
          })
        end
        c += 1
      end
      r += 1
    end
  end

  def draw_hud
    rectfill(0, 0, 320, 48, 0, 0.86)
    line(0, 48, 320, 48, 9)

    # Row 1 (y: 4..18): Stage & Gimmick (left) + Score or Demo Exit (right)
    print_text("STG #{@stage}/5  #{@sdef[:gimmick_label]}", 8, 5, 10, 8, 1.0, :left, 0)
    if @is_demo
      rectfill(254, 3, 60, 18, 2)
      rect(254, 3, 60, 18, 10)
      print_text("EXIT", 284, 8, 10, 8, 1.0, :center)
    else
      print_text("SCORE #{@score}", 312, 5, 7, 8, 1.0, :right, 0)
    end

    # Row 2 (y: 20..44): Time Bar (left) + Combo (center) + Dora Icons (right)
    pinch = (@time_left <= $cfg[:pinch_time_sec])
    t_str = format("TIME %04.1fs", @time_left)
    t_col = pinch ? ((@frame % 16) < 10 ? 8 : 10) : 7
    print_text(t_str, 8, 20, t_col, 8, 1.0, :left, 0)

    rectfill(8, 31, 124, 11, 1)
    tr = @time_left / @max_time
    tr = 0.0 if tr < 0.0
    tr = 1.0 if tr > 1.0
    bar_col = pinch ? 8 : (@time_left < 16.0 ? 9 : 11)
    rectfill(9, 32, (tr * 122).to_i, 9, bar_col)
    rect(8, 31, 124, 11, pinch ? 10 : 7)

    # Combo Meter
    if @combo >= 2
      c_col = @combo >= $cfg[:fever_combo_threshold] ? 10 : 12
      c_lbl = @combo >= $cfg[:fever_combo_threshold] ? "FEVER x#{@combo}" : "COMBO x#{@combo}"
      print_text(c_lbl, 178, 20, c_col, 8, 1.0, :center, 0)
      cr = @combo_timer.to_f / $cfg[:combo_window_frames]
      rectfill(142, 32, 72, 9, 1)
      rectfill(143, 33, (cr * 70).to_i, 7, c_col)
      rect(142, 32, 72, 9, 7)
    else
      print_text("COMBO x#{@combo}", 178, 28, 6, 8, 1.0, :center)
    end

    # Dora Mini Icons
    print_text("DORA", 232, 29, 10, 8)
    @dora_ids.each_with_index do |did, idx|
      TileDrawer.draw_mini_tile(did, 268 + idx * 20, 24)
    end
  end

  def draw_bottom_bar
    rectfill(0, 268, 320, 52, 0, 0.86)
    line(0, 268, 320, 268, 5)

    # Row 1: Live Counters
    print_text("TILES: #{@tiles_left}/#{@total_tiles}", 12, 273, 7, 8)
    p_col = @cached_pairs.size <= 2 ? 9 : 11
    print_text("PAIRS: #{@cached_pairs.size}", 160, 273, p_col, 8, 1.0, :center)
    print_text("CONT: #{@continues}", 308, 273, @continues == 0 ? 11 : 9, 8, 1.0, :right)

    # Row 2: Large Mobile Tap Buttons
    h_ready = (@hint_cd <= 0 && !@cached_pairs.empty?)
    rectfill(10, 286, 144, 28, h_ready ? 3 : 1)
    rect(10, 286, 144, 28, h_ready ? 11 : 5, 2)
    print_text("HINT (X) -1.5s", 82, 296, h_ready ? 7 : 6, 8, 1.0, :center, 0)

    rectfill(166, 286, 144, 28, 2)
    rect(166, 286, 144, 28, 9, 2)
    print_text("SHUFFLE -3.0s", 238, 296, 7, 8, 1.0, :center, 0)
  end

  def draw_stage_clear_overlay
    rectfill(24, 108, 272, 98, 0, 0.94)
    rect(24, 108, 272, 98, 10, 2)
    print_text("STAGE #{@stage} CLEARED!", 160, 122, 10, 16, 1.0, :center, 0)
    print_text("#{@sdef[:name]}  COMPLETE", 160, 150, 11, 8, 1.0, :center)
    print_text("NEXT: #{$stages[@stage + 1][:name]}", 160, 170, 7, 8, 1.0, :center)
    print_text("(#{$stages[@stage + 1][:gimmick_label]})", 160, 184, 12, 8, 1.0, :center)
  end

  def draw_end_overlay
    rectfill(0, 0, 320, 320, 0, 0.86)
    is_win = (@phase == :victory)

    if is_win
      print_text("ALL 5 STAGES CLEARED!", 160, 24, 10, 16, 1.0, :center, 0)

      # Earned Medal Showcase (2x scale = 32x32)
      m_col = medal_color(@medal_rank)
      rectfill(52, 54, 216, 72, 1, 0.9)
      rect(52, 54, 216, 72, m_col, 2)
      spr_ext(medal_sprite(@medal_rank), 70, 74, 0, 2.0, 2.0)
      print_text(medal_name(@medal_rank), 184, 68, m_col, 12, 1.0, :center, 0)
      if @medal_rank == 3
        print_text("PERFECT MASTER!", 184, 92, 7, 8, 1.0, :center)
      elsif @medal_rank == 2
        print_text("GOLD: 0 CONT & #{$cfg[:gold_score_req]}+", 184, 92, 15, 8, 1.0, :center)
      else
        print_text("SILVER: <=1 CONT & #{$cfg[:silver_score_req]}+", 184, 92, 15, 8, 1.0, :center)
      end

      print_text("SCORE: #{@score}", 160, 144, 10, 12, 1.0, :center, 0)
      print_text("PAIRS: #{@pairs_matched}  MAX COMBO: x#{@max_combo}", 160, 168, 11, 8, 1.0, :center)
      print_text("DORA: #{@dora_matches}  MISS: #{@misses}  CONT: #{@continues}", 160, 186, 7, 8, 1.0, :center)
    else
      print_text("TIME UP!", 160, 44, 8, 24, 1.0, :center, 0)
      print_text("STAGE #{@stage}/5  (#{@sdef[:name]})", 160, 84, 10, 8, 1.0, :center, 0)
      print_text("SCORE: #{@score}", 160, 112, 7, 12, 1.0, :center, 0)
      print_text("PAIRS: #{@pairs_matched}  MAX COMBO: x#{@max_combo}", 160, 138, 11, 8, 1.0, :center)
      print_text("DORA: #{@dora_matches}  MISS: #{@misses}  CONT: #{@continues}", 160, 156, 15, 8, 1.0, :center)
      print_text("KEEP GOING FROM STAGE #{@stage}!", 160, 192, 11, 8, 1.0, :center, 0)
      print_text("CLEAR ALL 5 TO EARN A MEDAL!", 160, 208, 10, 8, 1.0, :center)
    end

    # Left Button: CONTINUE (on gameover) / PLAY AGAIN (on victory)
    rectfill(20, 252, 134, 36, 3)
    rect(20, 252, 134, 36, 10, 2)
    btn_lbl = is_win ? "PLAY AGAIN (Z)" : "CONTINUE (Z)"
    print_text(btn_lbl, 87, 266, 7, 8, 1.0, :center, 0)

    # Right Button: TITLE
    rectfill(166, 252, 134, 36, 1)
    rect(166, 252, 134, 36, 6, 2)
    print_text("[ TITLE (X) ]", 233, 266, 7, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# VERIFICATION HOOKS (uk_verify_once / uk_verify / check_balance)
# ==============================================================================
def uk_verify_once(scene)
  # 1. Unit tests for ShisenEngine.find_path (0, 1, 2 turns, outer lane, stone block, blocked)
  g = ShisenEngine.make_empty_grid(6, 4)

  # 0-turn adjacent
  g[2][2] = 5
  g[2][3] = 5
  res = ShisenEngine.find_path(g, 6, 4, 2, 2, 3, 2)
  raise "0-turn adjacent failed" if res.nil? || res[1] != 0

  # 1-turn L-shape
  g = ShisenEngine.make_empty_grid(6, 4)
  g[1][1] = 7
  g[3][4] = 7
  res = ShisenEngine.find_path(g, 6, 4, 1, 1, 4, 3)
  raise "1-turn L-shape failed" if res.nil? || res[1] != 1

  # 2-turn via outer border (row 0)
  g = ShisenEngine.make_empty_grid(6, 4)
  g[1][2] = 3
  g[1][5] = 3
  g[1][3] = 9
  g[1][4] = 9
  res = ShisenEngine.find_path(g, 6, 4, 2, 1, 5, 1)
  raise "2-turn outer border failed" if res.nil? || res[1] != 2

  # Blocked by surrounding tiles / stones
  g = ShisenEngine.make_empty_grid(6, 4)
  g[2][2] = 1
  g[3][4] = 1
  g[1][2] = ShisenEngine::STONE
  g[3][2] = ShisenEngine::STONE
  g[2][1] = ShisenEngine::STONE
  g[2][3] = ShisenEngine::STONE
  res = ShisenEngine.find_path(g, 6, 4, 2, 2, 4, 3)
  raise "Blocked tile should not connect" unless res.nil?

  # 2. Deadlock detection unit test (2x2 checkerboard surrounded by stones)
  g = ShisenEngine.make_empty_grid(4, 4)
  r = 1
  while r <= 4
    c = 1
    while c <= 4
      g[r][c] = ShisenEngine::STONE
      c += 1
    end
    r += 1
  end
  g[2][2] = 10
  g[2][3] = 11
  g[3][2] = 11
  g[3][3] = 10
  dead_pairs = ShisenEngine.find_all_pairs(g, 4, 4)
  raise "Deadlock detection failed: found #{dead_pairs.size}" unless dead_pairs.empty?

  # 3. Validate all 5 stages board generation invariants
  st = 1
  while st <= 5
    sd = $stages[st]
    gen = ShisenEngine.generate_board(sd)
    cnt = ShisenEngine.count_tiles(gen[:grid], sd[:cols], sd[:rows])
    raise "Stage #{st} tile count must be even, got #{cnt}" if cnt % 2 != 0 || cnt <= 0
    pairs = ShisenEngine.find_all_pairs(gen[:grid], sd[:cols], sd[:rows])
    raise "Stage #{st} generated with 0 playable pairs" if pairs.empty?
    st += 1
  end

  # 4. Validate medal evaluation rules
  raise "Medal rule failed (not cleared)" unless evaluate_medal(false, 0, 99999) == 0
  raise "Medal rule failed (gold)" unless evaluate_medal(true, 0, 60000) == 3
  raise "Medal rule failed (silver 0-cont)" unless evaluate_medal(true, 0, 20000) == 2
  raise "Medal rule failed (silver 1-cont)" unless evaluate_medal(true, 1, 40000) == 2
  raise "Medal rule failed (bronze)" unless evaluate_medal(true, 2, 70000) == 1

  true
end

def uk_verify(scene)
  if scene.is_a?(GameScene)
    cnt = ShisenEngine.count_tiles(scene.grid, scene.cols, scene.rows)
    raise "Odd tiles remaining: #{cnt}" if cnt % 2 != 0
    raise "Negative score: #{scene.score}" if scene.score < 0
    raise "Negative combo: #{scene.combo}" if scene.combo < 0
    raise "Invalid stage: #{scene.stage}" if scene.stage < 1 || scene.stage > 5
    raise "Time overflow: #{scene.time_left}" if scene.time_left > scene.max_time + 1.0
    if !scene.selected.nil?
      sc = scene.selected[0]
      sr = scene.selected[1]
      v = scene.grid[sr][sc]
      raise "Selected cell is empty or stone" if v.nil? || v == ShisenEngine::STONE
    end
  end
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  {
    score: scene.score,
    stages_cleared: scene.stages_cleared,
    pairs_matched: scene.pairs_matched,
    max_combo: scene.max_combo,
    dora_matches: scene.dora_matches,
    misses: scene.misses,
    shuffles: scene.shuffles,
    cleared: scene.cleared_all ? 1 : 0,
    medal: scene.medal_rank,
    time_left_sec: (scene.time_left * 10).round / 10.0
  }
end

# ==============================================================================
# BOOTSTRAP
# ==============================================================================
if $cfg[:scene] == :play
  run GameScene.new($cfg[:stage], $cfg[:bot], false)
else
  run TitleScene.new
end

__END__

@PALETTE 1
0: #0E0B16
1: #1C2B4A
3: #156E52
B: #34D484
9: #F59E28
A: #FFE854
8: #E62E4D
2: #7A1A36
5: #4A4E69
6: #9A9EB8
7: #FFF4E8

# --- Title Emblem: Golden Jade Dragon (32x32) ---
@SPRITE :dragon_emblem 32x32 pal:1
................................
...........0000000000...........
........00099AAAAAA99000........
......0099AA77777777AA9900......
.....09AA77333BBBB33377AA90.....
....09A733BBBBBBBBBBBB337A90....
...09A73BBBB00000000BBBB37A90...
..09A73BBB008888888800BBB37A90..
..0A73BBB0888AAAA888880BBB37A0..
.09A73BB088AA7777AA88880BB37A90.
.0A73BBB08A77000077A8880BBB37A0.
.0A73BBB08A70888807A8880BBB37A0.
.0A73BBB08A708AA807A8880BBB37A0.
.0A73BBB08A70888807A8880BBB37A0.
.0A73BBB08A77000077A8880BBB37A0.
.09A73BB088AA7777AA88880BB37A90.
..0A73BBB0888AAAA888880BBB37A0..
..09A73BBB008888888800BBB37A90..
...09A73BBBB00000000BBBB37A90...
....09A733BBBBBBBBBBBB337A90....
.....09AA77333BBBB33377AA90.....
......0099AA77777777AA9900......
........00099AAAAAA99000........
...........0000000000...........
................................
................................
................................
................................
................................
................................
................................
................................

# --- Stone Obstacle Tile (16x16) ---
@SPRITE :stone_tile 16x16 pal:1
0000000000000000
0666666666666650
0655555555555510
0656665555666510
0656555555556510
0655550000555510
0655501111055510
0655501661055510
0655501661055510
0655501111055510
0655550000555510
0656555555556510
0656665555666510
0655555555555510
0511111111111110
0000000000000000

# --- Gold Medal (16x16) ---
@SPRITE :medal_gold 16x16 pal:1
....00000000....
...0888228880...
...0882222880...
....00000000....
...0099AA9900...
..09AA7777AA90..
.09A77AAAA77A90.
.09A7AA77AA7A90.
.09A7A7AA7A7A90.
.09A7AA77AA7A90.
.09A77AAAA77A90.
..09AA9999AA90..
...0099999900...
.....000000.....
................
................

# --- Silver Medal (16x16) ---
@SPRITE :medal_silver 16x16 pal:1
....00000000....
...0111CC1110...
...011CCCC110...
....00000000....
...0055665500...
..056677776650..
.05677666677650.
.05676677667650.
.05676766767650.
.05676677667650.
.05677666677650.
..056655556650..
...0055555500...
.....000000.....
................
................

# --- Bronze Medal (16x16) ---
@SPRITE :medal_bronze 16x16 pal:1
....00000000....
...0333BB3330...
...033BBBB330...
....00000000....
...0022442200...
..024499994420..
.02499444499420.
.02494499449420.
.02494944949420.
.02494499449420.
.02499444499420.
..024422224420..
...0022222200...
.....000000.....
................
................

# --- Custom SFX ---
@SFX :select
wave:triangle freq:740->920 dur:0.035 env:punch vol:0.5

@SFX :match
wave:pulse12 freq:523->784->1046 dur:0.12 env:arp vol:0.7

@SFX :dora_match
wave:pulse freq:587->880->1175->1568 dur:0.28 env:arp vol:0.85

@SFX :fever
wave:saw freq:523->659->784->1046->1318 dur:0.35 env:arp vol:0.82

@SFX :miss
wave:saw freq:180->110 dur:0.18 env:drop vol:0.75

@SFX :shuffle
wave:noise freq:900->350 dur:0.22 env:decay vol:0.65

@SFX :hint
wave:sine freq:880->1320->1760 dur:0.18 env:arp vol:0.65

@SFX :stage_clear
wave:pulse12 freq:523->659->784->1046->1318 dur:0.48 env:arp vol:0.85

@SFX :victory
wave:pulse freq:523->659->784->1046->1318->1568 dur:0.72 env:arp vol:0.9

@SFX :gameover
wave:triangle freq:440->392->330->262 dur:0.55 env:decay vol:0.75

# --- 4ch Chinese Arcade Pentatonic Main BGM (T144, C Major Pentatonic, 8 bars = 32 beats exact) ---
@MUSIC :bgm_main
ch0 wave=pulse12 vol=4 T144 L8 O5 c8 d8 e8 g8 a4 g8 e8 d8 e8 g8 a8 c4 r4 a8 g8 e8 d8 c8 d8 e8 g8 a8 g8 e8 d8 c4 r4 e8 g8 a8 g8 c4 a8 g8 e8 g8 a8 c8 d4 r4 c8 a8 g8 e8 d8 e8 g8 a8 g8 e8 d8 e8 c4 r4
ch1 wave=organ vol=3 T144 L8 O4 r4 e8 r8 g4 r4 r4 d8 r8 e4 r4 r4 g8 r8 e4 r4 r4 d8 r8 c4 r4 r4 g8 r8 a4 r4 r4 e8 r8 g4 r4 r4 a8 r8 g4 r4 r4 e8 r8 c4 r4
ch2 wave=tri vol=5 T144 L8 O3 c4 g8 e8 c4 g4 d4 a8 g8 d4 a4 a4 e8 g8 a4 e4 g4 d8 e8 g4 c4 c4 g8 a8 c4 g4 d4 a8 c8 d4 g4 a4 e8 g8 c4 a4 g4 d8 e8 c4 g4
ch3 wave=noise vol=2 T144 L16 O4 c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r r r

# --- 4ch Chinese Arcade Pinch BGM (T176, High-Speed Pentatonic Rush, 4 bars = 16 beats exact) ---
@MUSIC :bgm_pinch
ch0 wave=saw vol=4 T176 L8 O5 c8 c16 d16 e8 g8 a8 g8 e8 d8 c8 d8 e8 g8 a4 r4 c8 a8 g8 e8 d8 e8 g8 a8 c8 a8 g8 e8 c4 r4
ch1 wave=pulse vol=3 T176 L8 O4 g4 r4 e4 r4 a4 r4 g4 r4 c4 r4 a4 r4 g4 e4 c4 r4
ch2 wave=tri vol=5 T176 L8 O3 c8 c8 g8 e8 c8 c8 g8 a8 d8 d8 a8 g8 d8 c8 g8 a8 c8 c8 e8 g8 a8 a8 g8 e8 d8 d8 g8 e8 c4 g4
ch3 wave=noise vol=2 T176 L16 O4 c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r
