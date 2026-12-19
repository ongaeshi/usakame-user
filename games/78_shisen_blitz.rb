# ==============================================================================
# 78. SHISEN BLITZ
# ------------------------------------------------------------------------------
# 光る二角取り経路とコンボタイマー・ドラ牌延長で駆け抜ける爽快・麻雀牌二角取り（四川省）
# 480x270 / 1ファイル完結 / クラスベースシーン / 4ch中華ペンタトニックBGM / タップ完全対応
#
# 【操作方法】
#   マウス / スマホタップ : 同じ牌を2枚タップして二角取り消去、[HINT]/[SHUFFLE]タップ
#   ← / → / ↑ / ↓      : 盤面カーソル移動
#   Z (ボタン1)         : 牌を選択 / 解除
#   X (ボタン2)         : ヒント表示（時間コストあり）
# ==============================================================================

config(
  width: 480,
  height: 270,
  scale: 2.0,
  title: "78. SHISEN BLITZ",
  save_id: "shisen_blitz",
  save_salt: "p7g78shb"
)

# --- Shallow Config & Balance Table ---
$cfg = {
  w: 480,
  h: 270,
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  bot: arg(:bot, :none),         # :none | :idle | :mash | :human
  god: arg(:god, false),

  # Board geometry (10x6 max grid with crisp 32x31 tiles + outer routing margin)
  tile_w: 32,
  tile_h: 31,
  board_top: 40,
  board_cx: 240,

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

  # Scoring
  base_pair_score: 100,
  dora_score_mult: 3,
  stage_clear_time_mult: 80,
  all_clear_bonus: 3000,

  # Human-like bot parameters
  bot_scan_min: 11,              # Reaction delay (frames) before 1st tile pick
  bot_scan_max: 18,
  bot_second_min: 5,             # Delay before 2nd tile pick
  bot_second_max: 9,
  bot_miss_rate: 12,             # % chance to misclick a non-connectable pair
  bot_dora_pref: 80              # % chance to prioritize a reachable dora pair
}

# 5 Stages with progressive board size & gimmicks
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
    cols: 10,
    rows: 5,
    gimmick: :normal,
    gimmick_label: "STONE WALL",
    time_sec: 19.5,
    dora_kinds: 2,
    stones: [[5, 2], [6, 2], [5, 3], [6, 3], [5, 4], [6, 4]],
    bg_tint: "#3B314A"
  },
  5 => {
    name: "DRAGON PALACE",
    jp: "最終卓・龍宮",
    cols: 10,
    rows: 5,
    gimmick: :gravity,
    gimmick_label: "GRAV + STONE",
    time_sec: 18.5,
    dora_kinds: 2,
    stones: [[3, 2], [8, 2], [3, 3], [8, 3], [5, 4], [6, 4]],
    bg_tint: "#1D2C58"
  }
}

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
      # [ PLAY ] button: x=92..232, y=184..216
      if mx >= 92 && mx <= 232 && my >= 184 && my <= 216
        sfx(:dora_match)
        run GameScene.new(1, :none)
        return
      end
      # [ AUTO DEMO ] button: x=248..388, y=184..216
      if mx >= 248 && mx <= 388 && my >= 184 && my <= 216
        sfx(:dora_match)
        run GameScene.new(1, :human, true)
        return
      end
    end
  end

  def draw
    cls(1)
    bg(:cave, tint: "#164A3E", dim: 0.48)

    # Decorative Mahjong table border
    rect(10, 10, 460, 250, 9, 2)
    rect(14, 14, 452, 242, 10, 1)

    # Emblem & Decorative floating tiles
    spr(:dragon_emblem, 224, 24)
    sample_ids = [0, 8, 9, 18, 27, 32, 33]
    sample_ids.each_with_index do |tid, i|
      tx = 64 + i * 54
      ty = 122 + (Math.sin((@tick * 0.06) + i * 0.8) * 4).to_i
      TileDrawer.draw_tile(tid, tx, ty, 28, 30, { dora: (tid == 33 || tid == 0), frame: @tick })
    end

    # Glowing demo laser connecting two sample tiles
    if (@tick % 90) < 40
      al = 1.0 - ((@tick % 90) / 40.0)
      blend(:add)
      pts = [[78, 137], [78, 114], [402, 114], [402, 137]]
      polyline(pts, 10, 5, al * 0.5)
      polyline(pts, 7, 1, al)
      blend(:normal)
    end

    # Title Banner
    print_text("SHISEN BLITZ", 240, 62, 10, 24, 1.0, :center, 0)
    print_text("光速・麻雀二角取り ＆ ドラ牌タイム延長", 240, 92, 7, 8, 1.0, :center, 0)

    # Best Record
    if @best_score > 0
      print_text("BEST: #{@best_score}  (STAGE #{@best_stage}/5)", 240, 162, 11, 8, 1.0, :center, 0)
    else
      print_text("MATCH PAIRS IN <= 2 TURNS! DORA EXTENDS TIME!", 240, 162, 15, 8, 1.0, :center, 0)
    end

    # [ PLAY ] & [ AUTO DEMO ] Tap Buttons
    pulse_col = (@tick % 40) < 30 ? 10 : 7
    rectfill(92, 184, 140, 32, @cursor == 0 ? 3 : 1)
    rect(92, 184, 140, 32, @cursor == 0 ? pulse_col : 6, 2)
    print_text("[ PLAY ]", 162, 196, 7, 8, 1.0, :center, 0)

    rectfill(248, 184, 140, 32, @cursor == 1 ? 2 : 1)
    rect(248, 184, 140, 32, @cursor == 1 ? pulse_col : 6, 2)
    print_text("[ AUTO DEMO ]", 318, 196, 7, 8, 1.0, :center, 0)

    # High-duty-cycle prompt (never disappears for long during screenshot)
    p_col = (@tick % 40) < 30 ? 10 : 6
    print_text("TAP BUTTON OR PRESS Z TO START", 240, 232, p_col, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# GAME SCENE (Core Shisen-Sho Gameplay, 5 Stages, Gimmicks, Combo & Dora)
# ==============================================================================
class GameScene
  attr_reader :stage, :phase, :score, :combo, :max_combo, :time_left, :max_time
  attr_reader :pairs_matched, :dora_matches, :misses, :shuffles, :stages_cleared
  attr_reader :cleared_all, :frame, :grid, :cols, :rows, :dora_ids, :selected, :cached_pairs

  def initialize(start_stage = 1, bot_mode = :none, is_demo = false)
    @stage = start_stage
    @stage = 1 if @stage < 1 || @stage > 5
    @bot_mode = bot_mode
    @is_demo = is_demo
    @bot = BotController.new(@bot_mode)
    @fx = EffectSystem.new

    @score = 0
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

    setup_stage(@stage)
    music(:bgm_main, 0.55)
  end

  def setup_stage(st)
    @stage = st
    @sdef = $stages[st]
    @cols = @sdef[:cols]
    @rows = @sdef[:rows]
    @gimmick = @sdef[:gimmick]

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
      if btnp(2) || (btnp(:mouse_l) && mouse_x >= 380 && mouse_y <= 36)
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
          setup_stage(@stage + 1)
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
          sfx(:dora_match)
          run GameScene.new(1, :none)
          return
        elsif btnp(2)
          sfx(:select)
          run TitleScene.new
          return
        elsif btnp(:mouse_l)
          mx = mouse_x
          my = mouse_y
          if mx >= 100 && mx <= 230 && my >= 198 && my <= 228
            sfx(:dora_match)
            run GameScene.new(1, :none)
            return
          elsif mx >= 250 && mx <= 380 && my >= 198 && my <= 228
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
      # Bottom action bar buttons (y: 238..264)
      if my >= 238 && my <= 264
        if mx >= 12 && mx <= 132
          use_hint
          return
        elsif mx >= 142 && mx <= 268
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
      @fx.spawn_float("FEVER TIME!", 240, 128, 10, 16)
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
      @fx.spawn_float("DEADLOCK! AUTO SHUFFLE", 240, 130, 9, 8)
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
    @fx.spawn_float("HINT -#{$cfg[:hint_time_penalty]}s", 72, 224, 11, 8)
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
    @fx.spawn_float("SHUFFLE -#{$cfg[:shuffle_time_penalty]}s", 205, 224, 9, 8)
    sfx(:shuffle)
    trace_event(:shuffle, { stage: @stage, auto: 0 })
  end

  def handle_stage_clear
    @stages_cleared += 1
    time_bonus = (@time_left * $cfg[:stage_clear_time_mult]).to_i
    @score += time_bonus
    @fx.spawn_float("STAGE #{@stage} CLEAR! +#{time_bonus}", 240, 116, 10, 16)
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
    @phase = :victory
    @phase_timer = 0
    save_records
    sfx(:victory)
    unless @clear_logged
      @clear_logged = true
      trace_event(:clear, { score: @score, max_combo: @max_combo, dora: @dora_matches })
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
    rectfill(0, 0, 480, 34, 0, 0.84)
    line(0, 34, 480, 34, 9)

    # Left: Stage & Gimmick
    print_text("STG #{@stage}/5", 8, 4, 10, 8, 1.0, :left, 0)
    print_text(@sdef[:gimmick_label], 8, 18, 11, 8)

    # Center: Time Bar + Combo Meter
    pinch = (@time_left <= $cfg[:pinch_time_sec])
    t_str = format("TIME %04.1fs", @time_left)
    t_col = pinch ? ((@frame % 16) < 10 ? 8 : 10) : 7
    print_text(t_str, 166, 4, t_col, 8, 1.0, :center, 0)

    rectfill(104, 16, 124, 12, 1)
    tr = @time_left / @max_time
    tr = 0.0 if tr < 0.0
    tr = 1.0 if tr > 1.0
    bar_col = pinch ? 8 : (@time_left < 28.0 ? 9 : 11)
    rectfill(105, 17, (tr * 122).to_i, 10, bar_col)
    rect(104, 16, 124, 12, pinch ? 10 : 7)

    # Combo Display
    if @combo >= 2
      c_col = @combo >= $cfg[:fever_combo_threshold] ? 10 : 12
      c_lbl = @combo >= $cfg[:fever_combo_threshold] ? "FEVER x#{@combo}" : "COMBO x#{@combo}"
      print_text(c_lbl, 274, 4, c_col, 8, 1.0, :center, 0)
      cr = @combo_timer.to_f / $cfg[:combo_window_frames]
      rectfill(238, 17, 72, 8, 1)
      rectfill(239, 18, (cr * 70).to_i, 6, c_col)
      rect(238, 17, 72, 8, 7)
    else
      print_text("COMBO x#{@combo}", 274, 12, 6, 8, 1.0, :center)
    end

    # Dora Mini Icons
    print_text("DORA", 322, 12, 10, 8)
    @dora_ids.each_with_index do |did, idx|
      TileDrawer.draw_mini_tile(did, 352 + idx * 18, 8)
    end

    # Right: Score or Demo Exit
    if @is_demo
      rectfill(408, 4, 68, 26, 2)
      rect(408, 4, 68, 26, 10)
      print_text("DEMO", 442, 7, 10, 8, 1.0, :center)
      print_text("EXIT", 442, 18, 7, 8, 1.0, :center)
    else
      print_text("SCORE", 472, 4, 6, 8, 1.0, :right)
      print_text("#{@score}", 472, 16, 10, 8, 1.0, :right, 0)
    end
  end

  def draw_bottom_bar
    rectfill(0, 236, 480, 34, 0, 0.84)
    line(0, 236, 480, 236, 5)

    # [ HINT ] Button
    h_ready = (@hint_cd <= 0 && !@cached_pairs.empty?)
    rectfill(12, 240, 120, 24, h_ready ? 3 : 1)
    rect(12, 240, 120, 24, h_ready ? 11 : 5)
    print_text("HINT (X) -1.5s", 72, 248, h_ready ? 7 : 6, 8, 1.0, :center)

    # [ SHUFFLE ] Button
    rectfill(142, 240, 126, 24, 2)
    rect(142, 240, 126, 24, 9)
    print_text("SHUFFLE -3.0s", 205, 248, 7, 8, 1.0, :center)

    # Live Counters
    print_text("TILES: #{@tiles_left}/#{@total_tiles}", 342, 248, 7, 8, 1.0, :center)
    p_col = @cached_pairs.size <= 2 ? 9 : 11
    print_text("PAIRS: #{@cached_pairs.size}", 436, 248, p_col, 8, 1.0, :center)
  end

  def draw_stage_clear_overlay
    rectfill(96, 86, 288, 92, 0, 0.92)
    rect(96, 86, 288, 92, 10, 2)
    print_text("STAGE #{@stage} CLEARED!", 240, 100, 10, 16, 1.0, :center, 0)
    print_text("#{@sdef[:name]}  COMPLETE", 240, 126, 11, 8, 1.0, :center)
    print_text("NEXT: #{$stages[@stage + 1][:name]} (#{$stages[@stage + 1][:gimmick_label]})", 240, 148, 7, 8, 1.0, :center)
  end

  def draw_end_overlay
    rectfill(0, 0, 480, 270, 0, 0.84)
    is_win = (@phase == :victory)
    print_text(is_win ? "ALL 5 STAGES CLEARED!" : "TIME UP!", 240, 42, is_win ? 10 : 8, 16, 1.0, :center, 0)
    print_text("FINAL SCORE: #{@score}   STAGE: #{@stages_cleared}/5", 240, 84, 7, 8, 1.0, :center, 0)
    print_text("PAIRS: #{@pairs_matched}   MAX COMBO: x#{@max_combo}   DORA: #{@dora_matches}", 240, 108, 11, 8, 1.0, :center, 0)
    print_text("MISSES: #{@misses}   SHUFFLES: #{@shuffles}", 240, 130, 15, 8, 1.0, :center, 0)

    rectfill(100, 198, 130, 30, 3)
    rect(100, 198, 130, 30, 10, 2)
    print_text("[ RETRY (Z) ]", 165, 209, 7, 8, 1.0, :center, 0)

    rectfill(250, 198, 130, 30, 1)
    rect(250, 198, 130, 30, 6, 2)
    print_text("[ TITLE (X) ]", 315, 209, 7, 8, 1.0, :center, 0)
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
