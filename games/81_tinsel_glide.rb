# ==============================================================================
# 81. TINSEL GLIDE
# ------------------------------------------------------------------------------
# 聖夜の巨大クリスマスツリーを星の妖精になって飛び回り、オーナメントを点灯させて
# 光の電飾（ティンセル）を張り巡らせながら頂上のスターを目指す縦持ちエアリアルアクション
# 270x420 スマホ縦持ち片手タップ完結（PAD不要） / 全3ステージ / ポータルメダル対応
#
# 【操作方法】
#   タップ / クリック : タップした方向へ星屑ダッシュ（最大2チャージ）
#                       ※未点灯オーナメント・ベルに体当たりすると即全回復＆バウンス！
#   キーボード併用    : 方向キー（空中微調整＋ダッシュ方向）＋ Z（ボタン1）でダッシュ
# ==============================================================================

config(
  width: 270,
  height: 420,
  scale: 2.0,
  title: "81. TINSEL GLIDE",
  save_id: "tinsel_glide_81",
  save_salt: "p8g81tng",
  pad: false
)

# --- Shallow Config & Balance Table (Hot-Reload Friendly) ---
$cfg = {
  w: 270,
  h: 420,
  scene: arg(:scene, :title),         # :title | :play
  stage: arg(:stage, 1),              # 1..3
  bot: arg(:bot, :none),              # :none | :idle | :mash | :human
  god: arg(:god, false),

  # Player Physics & Dash
  gravity: 0.125,
  max_vy: 3.50,
  drag_x: 0.985,
  drag_y: 0.992,
  dash_speed: 6.30,
  dash_frames: 18,
  dash_cd: 8,
  max_charges: 2,
  air_steer: 0.14,
  bounce_vy: -3.70,
  bell_boost_vy: -6.20,
  bell_radius: 118,
  player_hp: 3,
  invuln_frames: 72,

  # Scoring & Combo
  score_orn: 100,
  score_gold: 160,
  score_bell: 220,
  score_bell_chain: 80,
  score_wisp: 260,
  score_stage_base: 500,
  score_lit_bonus: 1500,
  combo_max: 8,
  combo_dur: 155,

  # Medal Thresholds (Portal Spec: 0=none, 1=bronze, 2=silver, 3=gold)
  medal_silver_score: 42000,
  medal_gold_score: 52000,

  # Frost Line (Rising Cold Mist)
  frost_grace: 80,
  frost_chase_gap: 240,
  frost_boost_vy: -6.40,

  # Human-like Bot parameters
  bot_react_min: 11,
  bot_react_max: 17,
  bot_aim_err: 18
}

$stages = [
  {
    id: 1,
    name: "WARM PINE",
    height: 1520,
    row_step: 76,
    frost_speed: 0.45,
    frost_count: 3,
    wisp_count: 2,
    bell_every: 5,
    sway_amp: 0.0
  },
  {
    id: 2,
    name: "FROST BOUGHS",
    height: 1860,
    row_step: 74,
    frost_speed: 0.54,
    frost_count: 8,
    wisp_count: 5,
    bell_every: 6,
    sway_amp: 14.0
  },
  {
    id: 3,
    name: "STARLIGHT CROWN",
    height: 2200,
    row_step: 72,
    frost_speed: 0.62,
    frost_count: 12,
    wisp_count: 8,
    bell_every: 6,
    sway_amp: 18.0
  }
]

# ==============================================================================
# Pure Helpers & Medal Logic
# ==============================================================================

def evaluate_medal(cleared, score)
  return 0 unless cleared
  return 3 if score >= $cfg[:medal_gold_score]
  return 2 if score >= $cfg[:medal_silver_score]
  1
end

def save_best_medal(rank)
  return if rank <= 0
  prev = save_get(:best_medal, 0).to_i
  save_set(:best_medal, rank) if rank > prev
end

def save_best_score(sc)
  prev = save_get(:best_score, 0).to_i
  save_set(:best_score, sc) if sc > prev
end

def medal_label(rank)
  return "GOLD" if rank >= 3
  return "SILVER" if rank == 2
  return "BRONZE" if rank == 1
  "NONE"
end

def medal_sprite(rank)
  return :medal_gold if rank >= 3
  return :medal_silver if rank == 2
  return :medal_bronze if rank == 1
  nil
end

def clamp_val(v, lo, hi)
  return lo if v < lo
  return hi if v > hi
  v
end

def dist2d(x1, y1, x2, y2)
  dx = x2 - x1
  dy = y2 - y1
  Math.sqrt(dx * dx + dy * dy)
end

def tree_half_width(y, stage_h)
  top_y = 120.0
  bot_y = stage_h - 60.0
  t = (y - top_y) / (bot_y - top_y)
  t = clamp_val(t, 0.0, 1.0)
  24.0 + t * 98.0
end

# Deterministic stage layout builder (verified by uk_verify_once)
def build_stage_layout(stage_idx)
  st = $stages[stage_idx - 1]
  h = st[:height]
  cx = $cfg[:w] * 0.5
  top_y = 132.0
  start_y = h - 76.0

  ornaments = []
  hazards = []
  wisps = []

  y = start_y - 72.0
  row = 0
  prev_anchor_x = cx
  while y > top_y + 52.0
    hw = tree_half_width(y, h)
    # Place 2 or 3 ornaments per branch row
    count = (hw > 76.0) ? 3 : 2
    row_xs = []

    if count == 2
      off = hw * 0.54
      row_xs = [cx - off, cx + off]
    else
      off = hw * 0.68
      jitter = ((row * 37 + stage_idx * 19) % 21) - 10
      row_xs = [cx - off, cx + jitter * 0.6, cx + off]
    end

    # Guarantee at least one ornament is well within single-dash reach of prev_anchor_x
    best_x = row_xs[0]
    best_d = (best_x - prev_anchor_x).abs
    row_xs.each do |rx|
      d = (rx - prev_anchor_x).abs
      if d < best_d
        best_d = d
        best_x = rx
      end
    end
    prev_anchor_x = best_x

    bell_slot = (row > 0 && (row % st[:bell_every]) == 0) ? (row % row_xs.length) : -1
    row_xs.each_with_index do |rx, idx|
      rx_c = clamp_val(rx, 24.0, $cfg[:w] - 24.0)
      ry_c = y + ((idx.even? ? -6.0 : 6.0))
      kind = if idx == bell_slot
               :bell
             else
               m = (row + idx + stage_idx) % 5
               if m == 0
                 :gold
               elsif m == 1 || m == 3
                 :red
               else
                 :blue
               end
             end
      sway = (st[:sway_amp] > 0.0 && ((row + idx) % 3 == 0) && kind != :bell) ? st[:sway_amp] : 0.0
      ornaments << {
        x: rx_c,
        base_x: rx_c,
        y: ry_c,
        kind: kind,
        lit: false,
        lit_anim: 0,
        sway: sway,
        phase: (row * 0.9 + idx * 1.7)
      }
    end

    y -= st[:row_step]
    row += 1
  end

  # Place Frost Thorns on Stage 2+ with guaranteed safe clearance from every ornament & start
  if st[:frost_count] > 0
    placed = 0
    step_y = (start_y - top_y - 220.0) / (st[:frost_count] + 1).to_f
    i = 0
    while i < st[:frost_count]
      fy = start_y - 160.0 - i * step_y
      hw = tree_half_width(fy, h)
      side = (i.even? ? -1.0 : 1.0)
      fx = clamp_val(cx + side * (hw * 0.42 + ((i * 23) % 24) - 12), 26.0, $cfg[:w] - 26.0)

      # Ensure clearance from ornaments
      safe = true
      ornaments.each do |o|
        if dist2d(fx, fy, o[:base_x], o[:y]) < 34.0
          safe = false
          break
        end
      end
      if safe
        hazards << { x: fx, y: fy, r: 9.0, phase: i * 1.1 }
        placed += 1
      else
        # Try opposite side
        fx2 = clamp_val(cx - side * hw * 0.48, 26.0, $cfg[:w] - 26.0)
        safe2 = true
        ornaments.each do |o|
          if dist2d(fx2, fy, o[:base_x], o[:y]) < 34.0
            safe2 = false
            break
          end
        end
        if safe2
          hazards << { x: fx2, y: fy, r: 9.0, phase: i * 1.1 }
          placed += 1
        end
      end
      i += 1
    end
  end

  # Place Snow Wisps (moving patrols) on Stage 2+
  if st[:wisp_count] > 0
    step_y = (start_y - top_y - 240.0) / (st[:wisp_count] + 1).to_f
    i = 0
    while i < st[:wisp_count]
      wy = start_y - 190.0 - i * step_y
      hw = tree_half_width(wy, h)
      wx = cx + (i.even? ? -hw * 0.5 : hw * 0.5)
      spd = 0.75 + (stage_idx - 2) * 0.25 + (i % 3) * 0.14
      wisps << {
        x: clamp_val(wx, 28.0, $cfg[:w] - 28.0),
        y: wy,
        vx: (i.even? ? spd : -spd),
        min_x: clamp_val(cx - hw - 10.0, 20.0, $cfg[:w] - 20.0),
        max_x: clamp_val(cx + hw + 10.0, 20.0, $cfg[:w] - 20.0),
        alive: true,
        phase: i * 1.3
      }
      i += 1
    end
  end

  {
    stage: st,
    top_star: { x: cx, y: top_y, lit: false },
    start_pos: { x: cx, y: start_y },
    ornaments: ornaments,
    hazards: hazards,
    wisps: wisps
  }
end

# ==============================================================================
# Effect System (Particles, Rings, Floating Popups, Screen Shake, Hitstop)
# ==============================================================================

class EffectSystem
  def initialize
    @particles = []
    @rings = []
    @popups = []
    @shake = 0
    @hitstop = 0
  end

  def hitstop?
    if @hitstop > 0
      @hitstop -= 1
      return true
    end
    false
  end

  def trigger_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def trigger_shake(frames)
    @shake = frames if frames > @shake
  end

  def shake_offset
    return [0, 0] if @shake <= 0
    ox = (rand(5) - 2) * (@shake > 4 ? 1.5 : 0.8)
    oy = (rand(5) - 2) * (@shake > 4 ? 1.5 : 0.8)
    [ox.to_i, oy.to_i]
  end

  def burst(x, y, col, count = 10, spd = 2.6, life = 24)
    i = 0
    while i < count
      ang = (i.to_f / count) * 6.283 + (rand(100) * 0.01)
      v = spd * (0.45 + rand(100) * 0.008)
      @particles << {
        x: x, y: y,
        vx: Math.cos(ang) * v,
        vy: Math.sin(ang) * v,
        col: col,
        life: life + rand(10),
        max_life: life + 10,
        size: (rand(3) == 0 ? 2 : 1)
      }
      i += 1
    end
  end

  def sparkle(x, y, col)
    @particles << {
      x: x + rand(7) - 3,
      y: y + rand(7) - 3,
      vx: (rand(11) - 5) * 0.08,
      vy: 0.3 + rand(5) * 0.1,
      col: col,
      life: 16 + rand(10),
      max_life: 26,
      size: 1
    }
  end

  def ring(x, y, max_r, col, dur = 22)
    @rings << { x: x, y: y, r: 4.0, max_r: max_r.to_f, col: col, life: dur, max_life: dur }
  end

  def popup(x, y, text, col = 10)
    @popups << { x: x, y: y, text: text, col: col, life: 36 }
  end

  def update
    @shake -= 1 if @shake > 0

    next_p = []
    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vx] *= 0.94
      p[:vy] = p[:vy] * 0.94 + 0.03
      p[:life] -= 1
      next_p << p if p[:life] > 0
    end
    @particles = next_p

    next_r = []
    @rings.each do |r|
      r[:life] -= 1
      t = 1.0 - (r[:life].to_f / r[:max_life])
      r[:r] = 4.0 + (r[:max_r] - 4.0) * t
      next_r << r if r[:life] > 0
    end
    @rings = next_r

    next_pop = []
    @popups.each do |pop|
      pop[:y] -= 0.55
      pop[:life] -= 1
      next_pop << pop if pop[:life] > 0
    end
    @popups = next_pop
  end

  def draw(cam_y)
    blend(:add)
    @rings.each do |r|
      sy = r[:y] - cam_y
      next if sy < -140 || sy > $cfg[:h] + 140
      a = r[:life].to_f / r[:max_life]
      circ(r[:x], sy, r[:r], r[:col], a * 0.85)
    end
    @particles.each do |p|
      sy = p[:y] - cam_y
      next if sy < -20 || sy > $cfg[:h] + 20
      a = p[:life].to_f / p[:max_life]
      if p[:size] > 1
        rectfill(p[:x] - 1, sy - 1, 3, 3, p[:col], a)
      else
        rectfill(p[:x], sy, 2, 2, p[:col], a)
      end
    end
    blend(:normal)

    @popups.each do |pop|
      sy = pop[:y] - cam_y
      next if sy < 4 || sy > $cfg[:h] - 12
      px = clamp_val(pop[:x].to_i, 36, $cfg[:w] - 36)
      print_text(pop[:text], px, sy.to_i, pop[:col], 8, 1.0, :center, 0)
    end
  end
end

# ==============================================================================
# Shared Background & Giant Tree Renderer
# ==============================================================================

def draw_night_sky(tick, cam_y)
  w = $cfg[:w]
  h = $cfg[:h]
  # Deep Christmas night sky gradient bands
  rectfill(0, 0, w, h, 1)
  rectfill(0, 0, w, 130, 0, 0.48)
  rectfill(0, 260, w, 160, 2, 0.22)

  # Subtle Aurora Borealis ribbons
  blend(:add)
  i = 0
  while i < 3
    ay = 56 + i * 28 + Math.sin(tick * 0.018 + i * 1.4) * 10
    col = (i == 0 ? 11 : (i == 1 ? 12 : 14))
    pts = []
    x = 0
    while x <= w
      wy = ay + Math.sin(x * 0.025 + tick * 0.024 + i) * 14
      pts << [x, wy]
      x += 18
    end
    polyline(pts, col, 5, 0.16)
    i += 1
  end
  blend(:normal)

  # Twinkling stars (parallax)
  s = 0
  while s < 28
    sx = (s * 73 + 19) % w
    sy = ((s * 97 + 11) - (cam_y * 0.15).to_i) % (h - 60)
    tw = ((tick + s * 17) % 60) < 42
    col = (s % 5 == 0 ? 10 : 7)
    rectfill(sx, sy, 1, 1, col, (tw ? 0.85 : 0.25))
    s += 1
  end
end

def draw_giant_tree(cam_y, stage_h, tick, celebration = false)
  cx = $cfg[:w] * 0.5
  top_y = 120.0
  bot_y = stage_h - 40.0

  # Trunk at bottom
  ty = bot_y - cam_y
  if ty < $cfg[:h] + 60 && ty > -80
    rectfill(cx - 18, ty - 16, 36, 70, 4)
    rectfill(cx - 8, ty - 16, 10, 70, 9, 0.35)
  end

  # Layered pine tiers from top to bottom
  tier_h = 84.0
  y = top_y
  idx = 0
  while y < bot_y
    sy = y - cam_y
    if sy > -120 && sy < $cfg[:h] + 100
      hw = tree_half_width(y + tier_h * 0.8, stage_h)
      top_hw = tree_half_width(y, stage_h) * 0.45
      # Main pine bough triangle
      trifill(cx, sy - 14, cx - hw - 10, sy + tier_h, cx + hw + 10, sy + tier_h, 3)
      trifill(cx, sy - 6, cx - hw + 4, sy + tier_h - 6, cx + hw - 4, sy + tier_h - 6, 11, 0.14)
      # Snow trim on lower bough tips
      line(cx - hw - 10, sy + tier_h, cx - hw * 0.45, sy + tier_h - 5, 7, 2, 0.48)
      line(cx + hw + 10, sy + tier_h, cx + hw * 0.45, sy + tier_h - 5, 7, 2, 0.48)
      if celebration
        blend(:add)
        c = (tick / 4 + idx).even? ? 10 : 12
        line(cx - top_hw, sy + 18, cx + hw * 0.7, sy + tier_h - 14, c, 2, 0.42)
        blend(:normal)
      end
    end
    y += 58.0
    idx += 1
  end

  # Snowy ground at very bottom
  gy = (stage_h - 46) - cam_y
  if gy < $cfg[:h] + 20
    rectfill(0, gy, $cfg[:w], 90, 7)
    rectfill(0, gy + 6, $cfg[:w], 84, 6, 0.45)
  end
end

def draw_snowfall(snows, tick)
  snows.each do |sn|
    sx = (sn[:x] + Math.sin(tick * 0.03 + sn[:p]) * 6.0) % $cfg[:w]
    sy = sn[:y]
    rectfill(sx, sy, sn[:s], sn[:s], 7, sn[:a])
  end
end

def init_snowfall(count = 36)
  list = []
  i = 0
  while i < count
    list << {
      x: rand($cfg[:w]).to_f,
      y: rand($cfg[:h]).to_f,
      vy: 0.45 + rand(10) * 0.09,
      s: (i % 5 == 0 ? 2 : 1),
      a: 0.35 + (i % 4) * 0.14,
      p: rand(60) * 0.1
    }
    i += 1
  end
  list
end

def update_snowfall(snows)
  snows.each do |sn|
    sn[:y] += sn[:vy]
    if sn[:y] > $cfg[:h] + 4
      sn[:y] = -4.0
      sn[:x] = rand($cfg[:w]).to_f
    end
  end
end

# ==============================================================================
# Title Scene (Clean Portrait Mobile UI — Large [ PLAY ] Only, No AUTO DEMO UI)
# ==============================================================================

class TitleScene
  def initialize
    @tick = 0
    @snows = init_snowfall(42)
    @best_score = save_get(:best_score, 0).to_i
    @best_medal = save_get(:best_medal, 0).to_i
    @btn_play = { x: 45, y: 278, w: 180, h: 46 }
    music(:bgm_play, 0.55)
  end

  def in_rect?(mx, my, r)
    mx >= r[:x] && mx <= r[:x] + r[:w] && my >= r[:y] && my <= r[:y] + r[:h]
  end

  def update
    @tick += 1
    update_snowfall(@snows)

    start_pressed = btnp(1) || btnp(:up) || btnp(:down)
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if in_rect?(mx, my, @btn_play) || my >= 180
        start_pressed = true
      end
    end

    if start_pressed
      sfx(:ui_ok)
      run GameScene.new(1, 0, $cfg[:bot])
    end
  end

  def draw
    w = $cfg[:w]
    cx = w / 2
    draw_night_sky(@tick, 0)
    draw_giant_tree(56, 620, @tick, true)

    # Decorative glowing tinsel arcs on title tree
    blend(:add)
    pts = [
      [cx - 56, 178], [cx + 42, 206], [cx - 64, 242], [cx + 68, 266]
    ]
    polyline(pts, 10, 2, 0.65)
    pts.each_with_index do |pt, i|
      c = (i.even? ? 10 : 8)
      circfill(pt[0], pt[1], 5, c, 0.45)
    end
    blend(:normal)

    # Top Star & Fairy orbiting
    spr_ext(:star_top, cx - 8, 52, 0, 2.0, 2.0)
    fx = cx + Math.cos(@tick * 0.06) * 48
    fy = 96 + Math.sin(@tick * 0.12) * 12
    spr((@tick / 8).even? ? :fairy_0 : :fairy_1, fx - 8, fy - 8)

    # Title Banner (16px bold pixel font!)
    print_text("TINSEL GLIDE", cx, 124, 10, 16, 1.0, :center, 0)
    print_text("CHRISTMAS AERIAL", cx, 148, 7, 8, 1.0, :center, 0)

    # Simple 3-line how-to-play card
    rectfill(22, 176, w - 44, 72, 0, 0.68)
    rect(22, 176, w - 44, 72, 12, 1, 0.78)
    print_text("TAP ANYWHERE TO DASH", cx, 190, 7, 8, 1.0, :center, 0)
    print_text("HIT ORNAMENTS TO RECHARGE", cx, 208, 10, 8, 1.0, :center, 0)
    print_text("LIGHT THE TOP STAR!", cx, 226, 11, 8, 1.0, :center, 0)

    # Large Portrait-Friendly [ PLAY ] Button
    b = @btn_play
    pulse = ((@tick % 40) < 30)
    rectfill(b[:x], b[:y], b[:w], b[:h], 8, 0.92)
    rectfill(b[:x] + 3, b[:y] + 3, b[:w] - 6, b[:h] - 6, 9, (pulse ? 0.45 : 0.2))
    rect(b[:x], b[:y], b[:w], b[:h], 10, 2, 1.0)
    print_text("PLAY", cx, b[:y] + 15, 7, 16, 1.0, :center, 0)

    # Best Score & Portal Medal Display
    rectfill(30, 344, w - 60, 52, 0, 0.65)
    rect(30, 344, w - 60, 52, 6, 1, 0.65)
    print_text("BEST: #{@best_score}", cx, 354, 7, 8, 1.0, :center, 0)
    mspr = medal_sprite(@best_medal)
    if mspr
      spr(mspr, cx - 54, 370)
      print_text("MEDAL: #{medal_label(@best_medal)}", cx + 10, 375, 10, 8, 1.0, :center, 0)
    else
      print_text("CLEAR ALL 3 FOR MEDAL", cx, 375, 6, 8, 1.0, :center, 0)
    end

    draw_snowfall(@snows, @tick)
  end
end

# ==============================================================================
# Main Gameplay Scene
# ==============================================================================

class GameScene
  def initialize(stage_num = 1, carry_score = 0, bot_mode = :none, carry_hp = nil)
    @stage_num = clamp_val(stage_num, 1, $stages.length)
    @bot_mode = bot_mode
    @score = carry_score
    @hp = carry_hp ? carry_hp : $cfg[:player_hp]
    @tick = 0
    @stage_tick = 0
    @state = :play   # :play | :stage_clear | :all_clear | :gameover
    @state_timer = 0

    layout = build_stage_layout(@stage_num)
    @st = layout[:stage]
    @stage_h = @st[:height]
    @top_star = layout[:top_star]
    @ornaments = layout[:ornaments]
    @hazards = layout[:hazards]
    @wisps = layout[:wisps]

    @px = layout[:start_pos][:x]
    @py = layout[:start_pos][:y]
    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @charges = $cfg[:max_charges]
    @dash_timer = 0
    @dash_cd = 0
    @invuln = 0
    @combo = 0
    @combo_timer = 0
    @max_combo = 0

    @lit_count = 0
    @total_ornaments = @ornaments.length
    @links = []
    @last_lit_pt = nil
    @trail = []

    @frost_y = @stage_h + 36.0
    @cam_y = clamp_val(@py - 260.0, 0.0, (@stage_h - $cfg[:h]).to_f)

    @fx = EffectSystem.new
    @snows = init_snowfall(36)

    # Telemetry & Balance Tracking
    @dashes_used = 0
    @bells_hit = 0
    @wisps_defeated = 0
    @hits_taken = 0
    @total_lit_all = 0
    @earned_medal = 0

    # Bot state
    @bot_cd = 10
    @bot_target = nil

    music(:bgm_play, 0.55)
    trace_event(:stage_start)
  end

  def read_stats
    {
      stage: @stage_num,
      score: @score,
      hp: @hp,
      lit: @lit_count,
      total_orn: @total_ornaments,
      max_combo: @max_combo,
      dashes: @dashes_used,
      bells: @bells_hit,
      wisps: @wisps_defeated,
      hits: @hits_taken,
      state: @state,
      medal: @earned_medal
    }
  end

  def do_dash(dx, dy)
    return false if @dash_cd > 0
    if @charges <= 0
      sfx(:dash_empty)
      @fx.popup(@px, @py - 14, "NO STAR!", 6)
      return false
    end

    len = Math.sqrt(dx * dx + dy * dy)
    if len < 4.0
      nx = 0.0
      ny = -1.0
    else
      nx = dx / len
      ny = dy / len
    end

    @vx = nx * $cfg[:dash_speed]
    @vy = ny * $cfg[:dash_speed]
    @facing = (nx < -0.1 ? -1 : 1)
    @charges -= 1
    @dash_timer = $cfg[:dash_frames]
    @dash_cd = $cfg[:dash_cd]
    @dashes_used += 1

    sfx(:dash)
    @fx.burst(@px, @py, 10, 8, 2.4, 18)
    @fx.ring(@px, @py, 18, 12, 12)
    trace_event(:dash)
    true
  end

  def light_ornament(o, from_bell = false)
    return if o[:lit]
    o[:lit] = true
    o[:lit_anim] = 24
    @lit_count += 1
    @total_lit_all += 1

    # Connect tinsel illumination link
    if @last_lit_pt
      @links << { x1: @last_lit_pt[0], y1: @last_lit_pt[1], x2: o[:x], y2: o[:y], col: (o[:kind] == :gold ? 10 : 12) }
    end
    @last_lit_pt = [o[:x], o[:y]]

    # Combo & Scoring
    if from_bell
      @combo_timer = $cfg[:combo_dur]
      mul = @combo > $cfg[:combo_max] ? $cfg[:combo_max] : (@combo > 0 ? @combo : 1)
      pts = $cfg[:score_bell_chain] * (mul > 3 ? 3 : mul)
    else
      @combo += 1
      @combo_timer = $cfg[:combo_dur]
      @max_combo = @combo if @combo > @max_combo
      mul = @combo > $cfg[:combo_max] ? $cfg[:combo_max] : @combo
      pts = if o[:kind] == :bell
              $cfg[:score_bell] * mul
            elsif o[:kind] == :gold
              $cfg[:score_gold] * mul
            else
              $cfg[:score_orn] * mul
            end
    end
    @score += pts

    # Sound pitch climbs with combo
    pitch = 1.0 + (mul - 1) * 0.08
    if o[:kind] == :bell
      sfx(:bell)
      @bells_hit += 1
      @fx.ring(o[:x], o[:y], $cfg[:bell_radius], 10, 26)
      @fx.burst(o[:x], o[:y], 10, 16, 3.4, 28)
      @fx.popup(o[:x], o[:y] - 12, "BELL! +#{pts}", 10)
      @fx.trigger_shake(6)
      @fx.trigger_hitstop(3)
      trace_event(:bell_ring)
    else
      sfx(:chime, -1, 0.85, pitch) unless from_bell
      col = (o[:kind] == :red ? 8 : (o[:kind] == :gold ? 10 : 12))
      @fx.burst(o[:x], o[:y], col, from_bell ? 6 : 10, 2.5, 22)
      @fx.popup(o[:x], o[:y] - 10, "+#{pts}", col) unless from_bell
      trace_event(:ornament_lit) unless from_bell
    end
  end

  def trigger_bell_wave(bx, by)
    rad = $cfg[:bell_radius]
    @ornaments.each do |other|
      next if other[:lit]
      if dist2d(bx, by, other[:x], other[:y]) <= rad
        light_ornament(other, true)
      end
    end
  end

  def take_damage(reason)
    return if $cfg[:god] || @invuln > 0 || @state != :play
    @hp -= 1
    @hits_taken += 1
    @combo = 0
    @combo_timer = 0
    @invuln = $cfg[:invuln_frames]
    @charges = $cfg[:max_charges]
    sfx(:hurt)
    @fx.trigger_shake(10)
    @fx.trigger_hitstop(4)
    @fx.burst(@px, @py, 8, 14, 3.0, 24)
    @fx.popup(@px, @py - 16, reason, 8)
    trace_event(:hurt)

    if @hp <= 0
      @state = :gameover
      @state_timer = 0
      save_best_score(@score)
      sfx(:gameover)
      trace_event(:dead)
    end
  end

  def update_bot
    return if @bot_mode == :none

    if @bot_mode == :idle
      return
    end

    if @bot_mode == :mash
      if (@tick % 14) == 0
        dx = rand(120) - 60
        dy = -40 - rand(80)
        do_dash(dx, dy)
      end
      return
    end

    # Human-like Bot (:human)
    if @bot_cd > 0
      @bot_cd -= 1
      return
    end

    # Prefer unlit ornament/bell above or near player; if near top, go for top star
    best = nil
    best_score = -99999.0

    # Top star check
    d_star = dist2d(@px, @py, @top_star[:x], @top_star[:y])
    if d_star < 190.0 || @py < @top_star[:y] + 150.0
      best = { x: @top_star[:x], y: @top_star[:y] }
    else
      @ornaments.each do |o|
        next if o[:lit]
        dy = @py - o[:y]
        next if dy < -45.0 || dy > 220.0
        d = dist2d(@px, @py, o[:x], o[:y])
        next if d > 210.0

        # Penalty if frost hazard lies directly near midpoint
        mx = (@px + o[:x]) * 0.5
        my = (@py + o[:y]) * 0.5
        danger = 0.0
        @hazards.each do |hz|
          danger += 120.0 if dist2d(mx, my, hz[:x], hz[:y]) < 24.0
        end

        val = (o[:kind] == :bell ? 90.0 : 0.0) + (o[:kind] == :gold ? 25.0 : 0.0)
        val += dy * 0.55 - d * 0.9 - danger
        if val > best_score
          best_score = val
          best = { x: o[:x], y: o[:y] }
        end
      end
    end

    # Emergency upward dash if frost line is close or falling low
    need_dash = false
    if @py > @frost_y - 85.0
      need_dash = true
    elsif @vy > 0.35 && @charges > 0
      need_dash = true
    elsif best && @charges == $cfg[:max_charges] && @vy > -1.2
      need_dash = true
    end

    if need_dash && @charges > 0
      if best
        err_x = rand($cfg[:bot_aim_err] * 2 + 1) - $cfg[:bot_aim_err]
        err_y = rand($cfg[:bot_aim_err] * 2 + 1) - $cfg[:bot_aim_err]
        do_dash((best[:x] + err_x) - @px, (best[:y] + err_y) - @py)
      else
        do_dash(($cfg[:w] * 0.5) - @px, -110.0)
      end
      @bot_cd = $cfg[:bot_react_min] + rand($cfg[:bot_react_max] - $cfg[:bot_react_min] + 1)
    end
  end

  def handle_player_input
    return if @bot_mode != :none

    # Mobile Portrait Tap / Mouse Click -> Dash toward tapped world point
    if btnp(:mouse_l)
      tx = mouse_x.to_f
      ty = mouse_y.to_f + @cam_y
      do_dash(tx - @px, ty - @py)
    end

    # Keyboard support: arrows steer gently + Z dashes in arrow direction (or up)
    ax = 0.0
    ay = 0.0
    ax -= 1.0 if btn(:left)
    ax += 1.0 if btn(:right)
    ay -= 1.0 if btn(:up)
    ay += 1.0 if btn(:down)
    if ax != 0.0
      @vx += ax * $cfg[:air_steer]
      @facing = (ax < 0 ? -1 : 1)
    end
    if btnp(1)
      dx = ax
      dy = (ax == 0.0 && ay == 0.0) ? -1.0 : ay
      do_dash(dx, dy)
    end
  end

  def update
    @tick += 1
    update_snowfall(@snows)
    @fx.update

    if @state == :stage_clear
      @state_timer += 1
      if (@state_timer % 10) == 0
        @fx.burst(rand($cfg[:w]), @cam_y + 40 + rand(220), [10, 12, 8, 11][@state_timer % 4], 8, 2.8, 24)
      end
      if @state_timer >= 85 || (@state_timer > 24 && (btnp(:mouse_l) || btnp(1)))
        next_hp = @hp < $cfg[:player_hp] ? @hp + 1 : $cfg[:player_hp]
        run GameScene.new(@stage_num + 1, @score, @bot_mode, next_hp)
      end
      return
    elsif @state == :all_clear || @state == :gameover
      @state_timer += 1
      if @state == :all_clear && (@state_timer % 12) == 0
        @fx.burst(rand($cfg[:w]), @cam_y + 30 + rand(260), [10, 12, 14, 11][@state_timer % 4], 10, 3.0, 26)
      end
      if @state_timer > 28 && @bot_mode == :none
        if btnp(:mouse_l)
          if mouse_y > 320
            sfx(:ui_ok)
            run TitleScene.new
          else
            sfx(:ui_ok)
            run GameScene.new(1, 0, :none)
          end
        elsif btnp(1)
          sfx(:ui_ok)
          run GameScene.new(1, 0, :none)
        elsif btnp(2)
          sfx(:ui_ok)
          run TitleScene.new
        end
      end
      return
    end

    return if @fx.hitstop?

    @stage_tick += 1
    @dash_cd -= 1 if @dash_cd > 0
    @dash_timer -= 1 if @dash_timer > 0
    @invuln -= 1 if @invuln > 0
    if @combo_timer > 0
      @combo_timer -= 1
      @combo = 0 if @combo_timer == 0
    end

    # Input / Bot
    handle_player_input
    update_bot

    # Physics Integration
    grav = (@dash_timer > 0 ? $cfg[:gravity] * 0.25 : $cfg[:gravity])
    @vy += grav
    @vy = $cfg[:max_vy] if @vy > $cfg[:max_vy]
    @vx *= $cfg[:drag_x]
    @vy *= $cfg[:drag_y]

    @px += @vx
    @py += @vy

    # Screen side walls (bouncy wrap-feel)
    if @px < 12.0
      @px = 12.0
      @vx = @vx.abs * 0.72 + 0.6
    elsif @px > $cfg[:w] - 12.0
      @px = $cfg[:w] - 12.0
      @vx = -(@vx.abs * 0.72 + 0.6)
    end

    # Top ceiling clamp
    if @py < 24.0
      @py = 24.0
      @vy = 0.6 if @vy < 0.0
    end

    # Bottom snow ground (safe before frost line overtakes)
    ground_y = @stage_h - 54.0
    if @py > ground_y
      @py = ground_y
      @vy = -2.2
      @charges = $cfg[:max_charges]
    end

    # Trail points for glowing ribbon
    @trail << [@px, @py]
    @trail.shift if @trail.length > 14
    @fx.sparkle(@px, @py, @dash_timer > 0 ? 10 : 12) if (@tick % 2) == 0

    # Update ornaments (sway) & check collisions
    @ornaments.each do |o|
      if o[:sway] > 0.0
        o[:x] = clamp_val(o[:base_x] + Math.sin(@stage_tick * 0.032 + o[:phase]) * o[:sway], 20.0, $cfg[:w] - 20.0)
      end
      o[:lit_anim] -= 1 if o[:lit_anim] > 0

      if !o[:lit]
        hit_r = (o[:kind] == :bell ? 18.0 : 16.0)
        if dist2d(@px, @py, o[:x], o[:y]) <= hit_r
          light_ornament(o, false)
          @charges = $cfg[:max_charges]
          if o[:kind] == :bell
            @vy = $cfg[:bell_boost_vy]
            trigger_bell_wave(o[:x], o[:y])
          else
            @vy = $cfg[:bounce_vy] if @vy > $cfg[:bounce_vy]
          end
        end
      end
    end

    # Update & check Snow Wisps (dash-through to defeat, else hurt)
    @wisps.each do |wp|
      next unless wp[:alive]
      wp[:x] += wp[:vx]
      if wp[:x] < wp[:min_x]
        wp[:x] = wp[:min_x]
        wp[:vx] = wp[:vx].abs
      elsif wp[:x] > wp[:max_x]
        wp[:x] = wp[:max_x]
        wp[:vx] = -wp[:vx].abs
      end
      wy = wp[:y] + Math.sin(@stage_tick * 0.08 + wp[:phase]) * 5.0

      if dist2d(@px, @py, wp[:x], wy) <= 15.0
        if @dash_timer > 0
          wp[:alive] = false
          @wisps_defeated += 1
          @charges = $cfg[:max_charges]
          @combo += 1
          @combo_timer = $cfg[:combo_dur]
          @max_combo = @combo if @combo > @max_combo
          mul = @combo > $cfg[:combo_max] ? $cfg[:combo_max] : @combo
          pts = $cfg[:score_wisp] * mul
          @score += pts
          sfx(:wisp_hit)
          @fx.burst(wp[:x], wy, 12, 14, 3.2, 24)
          @fx.popup(wp[:x], wy - 12, "SMASH! +#{pts}", 12)
          @fx.trigger_hitstop(4)
          @fx.trigger_shake(5)
          trace_event(:wisp_smash)
        else
          take_damage("CHILLED!")
          @vy = -3.0
        end
      end
    end

    # Check Frost Thorn Hazards
    @hazards.each do |hz|
      if dist2d(@px, @py, hz[:x], hz[:y]) <= 13.0
        take_damage("FROST!")
        dx = @px - hz[:x]
        @vx = (dx >= 0 ? 2.6 : -2.6)
        @vy = -2.8
      end
    end

    # Rising Frost Line
    if @stage_tick > $cfg[:frost_grace]
      spd = @st[:frost_speed]
      if @frost_y - @py > $cfg[:frost_chase_gap]
        spd *= 1.85
      end
      @frost_y -= spd
      if @py >= @frost_y - 6.0
        take_damage("FREEZE!")
        @vy = $cfg[:frost_boost_vy]
        @frost_y = @py + 68.0
      end
    end

    # Check Top Star (Stage Clear!)
    if dist2d(@px, @py, @top_star[:x], @top_star[:y]) <= 24.0
      @top_star[:lit] = true
      lit_ratio = @total_ornaments > 0 ? (@lit_count.to_f / @total_ornaments) : 1.0
      bonus = $cfg[:score_stage_base] + (lit_ratio * $cfg[:score_lit_bonus]).to_i
      @score += bonus
      @fx.burst(@top_star[:x], @top_star[:y], 10, 26, 4.2, 36)
      @fx.ring(@top_star[:x], @top_star[:y], 95, 10, 30)
      @fx.trigger_shake(8)
      trace_event(:stage_clear)

      if @stage_num >= $stages.length
        @state = :all_clear
        @state_timer = 0
        @earned_medal = evaluate_medal(true, @score)
        save_best_score(@score)
        save_best_medal(@earned_medal)
        sfx(:medal)
        music(:bgm_clear, 0.6)
        trace_event(:clear)
      else
        @state = :stage_clear
        @state_timer = 0
        sfx(:stage_clear)
      end
    end

    # Smooth Camera (keeps upper 60% of portrait screen as look-ahead)
    target_cam = clamp_val(@py - 255.0, 0.0, (@stage_h - $cfg[:h]).to_f)
    @cam_y += (target_cam - @cam_y) * 0.14

    trace(px: @px.to_i, py: @py.to_i, sc: @score, lit: @lit_count, hp: @hp, chg: @charges)
  end

  def draw
    w = $cfg[:w]
    h = $cfg[:h]
    sh = @fx.shake_offset
    cam = @cam_y + sh[1]

    draw_night_sky(@tick, cam)
    draw_giant_tree(cam, @stage_h, @tick, @state == :stage_clear || @state == :all_clear)

    # Tinsel Illumination Links between lit ornaments
    blend(:add)
    @links.each do |lk|
      y1 = lk[:y1] - cam
      y2 = lk[:y2] - cam
      next if (y1 < -40 && y2 < -40) || (y1 > h + 40 && y2 > h + 40)
      line(lk[:x1] + sh[0], y1, lk[:x2] + sh[0], y2, lk[:col], 2, 0.68)
      line(lk[:x1] + sh[0], y1, lk[:x2] + sh[0], y2, 7, 1, 0.38)
    end
    blend(:normal)

    # Ornaments & Golden Bells
    @ornaments.each do |o|
      sy = o[:y] - cam
      next if sy < -24 || sy > h + 24
      ox = o[:x] + sh[0]
      if o[:lit]
        blend(:add)
        glow_c = (o[:kind] == :red ? 8 : (o[:kind] == :blue ? 12 : 10))
        r = 10 + (o[:lit_anim] > 0 ? o[:lit_anim] * 0.35 : Math.sin(@tick * 0.1 + o[:phase]) * 1.5)
        circfill(ox, sy, r, glow_c, 0.35)
        blend(:normal)
        sp = if o[:kind] == :bell
               :bell
             elsif o[:kind] == :red
               :orn_red
             elsif o[:kind] == :gold
               :orn_gold
             else
               :orn_blue
             end
        spr(sp, ox - 8, sy - 8)
      else
        if o[:kind] == :bell
          spr(:bell, ox - 8, sy - 8)
          circ(ox, sy, 10 + Math.sin(@tick * 0.12) * 1.5, 10, 0.50)
        else
          spr(:orn_off, ox - 8, sy - 8)
          # Subtle pulsing ring so unlit targets are instantly readable on mobile
          if ((@tick + o[:y].to_i) % 50) < 28
            circ(ox, sy, 9, 7, 0.28)
          end
        end
      end
    end

    # Frost Thorns
    @hazards.each do |hz|
      sy = hz[:y] - cam
      next if sy < -20 || sy > h + 20
      spr(:frost, hz[:x] + sh[0] - 8, sy - 8)
    end

    # Snow Wisps
    @wisps.each do |wp|
      next unless wp[:alive]
      wy = wp[:y] + Math.sin(@stage_tick * 0.08 + wp[:phase]) * 5.0
      sy = wy - cam
      next if sy < -20 || sy > h + 20
      spr(:wisp, wp[:x] + sh[0] - 8, sy - 8, wp[:vx] < 0)
    end

    # Top Christmas Star
    star_sy = @top_star[:y] - cam
    if star_sy > -48 && star_sy < h + 48
      blend(:add)
      sr = 22 + Math.sin(@tick * 0.1) * 4
      circfill(@top_star[:x] + sh[0], star_sy, sr, 10, (@top_star[:lit] ? 0.65 : 0.32))
      blend(:normal)
      spr_ext(:star_top, @top_star[:x] + sh[0] - 8, star_sy - 8, 0, 2.0, 2.0)
    end

    # Player Glowing Trail
    if @trail.length > 2
      blend(:add)
      pts = []
      @trail.each do |pt|
        pts << [pt[0] + sh[0], pt[1] - cam]
      end
      tcol = (@dash_timer > 0 ? 10 : 12)
      polyline(pts, tcol, (@dash_timer > 0 ? 4 : 2), 0.72)
      blend(:normal)
    end

    # Player Sprite (Twinkle Fairy)
    psy = @py - cam
    blink = (@invuln > 0 && ((@invuln / 4).even?))
    unless blink
      if @dash_timer > 0
        blend(:add)
        circfill(@px + sh[0], psy, 13, 10, 0.42)
        blend(:normal)
      end
      fsp = ((@tick / 6).even? ? :fairy_0 : :fairy_1)
      spr(fsp, @px + sh[0] - 8, psy - 8, @facing < 0)

      # Orbiting Star Charge Pips right around the fairy (eyes stay on character!)
      ci = 0
      while ci < $cfg[:max_charges]
        ang = @tick * 0.1 + ci * 3.14159
        cx_p = @px + sh[0] + Math.cos(ang) * 14.0
        cy_p = psy + Math.sin(ang) * 10.0
        col_p = (ci < @charges ? 10 : 5)
        circfill(cx_p, cy_p, (ci < @charges ? 2 : 1), col_p)
        ci += 1
      end
    end

    # Rising Frost Mist Overlay
    fy_s = @frost_y - cam
    if fy_s < h + 20
      rectfill(0, fy_s, w, h - fy_s + 24, 12, 0.34)
      rectfill(0, fy_s + 12, w, h - fy_s + 24, 7, 0.55)
      line(0, fy_s, w, fy_s, 7, 2, 0.85)
    end

    # Effects & Snowfall
    @fx.draw(cam)
    draw_snowfall(@snows, @tick)

    # Top Compact HUD (Portrait-optimized)
    rectfill(0, 0, w, 34, 0, 0.68)
    print_text("ST#{@stage_num} #{@score}", 8, 6, 7)
    lit_pct = @total_ornaments > 0 ? ((@lit_count * 100) / @total_ornaments) : 0
    print_text("LIT #{lit_pct}%", w - 8, 6, 10, 8, 1.0, :right)

    # HP Hearts & Progress Bar
    hi = 0
    while hi < $cfg[:player_hp]
      col = (hi < @hp ? 8 : 5)
      rectfill(8 + hi * 11, 20, 8, 8, col)
      hi += 1
    end

    # Vertical Progress Meter (Right edge)
    prog = clamp_val(1.0 - ((@py - @top_star[:y]) / (@stage_h - 180.0)), 0.0, 1.0)
    rectfill(w - 10, 44, 4, 110, 0, 0.55)
    bar_h = (prog * 106).to_i
    rectfill(w - 9, 152 - bar_h, 2, bar_h, 10)
    circfill(w - 8, 44, 3, 10)

    # Combo Banner
    if @combo >= 2
      mul = @combo > $cfg[:combo_max] ? $cfg[:combo_max] : @combo
      print_text("#{mul}x CHAIN!", w / 2, 20, 10, 8, 1.0, :center, 0)
    end

    # State Overlays
    if @state == :stage_clear
      rectfill(20, 150, w - 40, 82, 0, 0.84)
      rect(20, 150, w - 40, 82, 10, 2, 1.0)
      print_text("STAGE #{@stage_num} CLEAR!", w / 2, 166, 10, 8, 1.0, :center, 0)
      print_text("LIT: #{lit_pct}%", w / 2, 188, 12, 8, 1.0, :center, 0)
      print_text("NEXT: STAGE #{@stage_num + 1}", w / 2, 208, 7, 8, 1.0, :center, 0)
    elsif @state == :all_clear
      draw_result_overlay(true)
    elsif @state == :gameover
      draw_result_overlay(false)
    end
  end

  def draw_result_overlay(cleared)
    w = $cfg[:w]
    cx = w / 2
    rectfill(16, 82, w - 32, 280, 0, 0.88)
    rect(16, 82, w - 32, 280, cleared ? 10 : 8, 2, 1.0)

    if cleared
      print_text("MERRY CHRISTMAS!", cx, 98, 10, 8, 1.0, :center, 0)
      print_text("ALL 3 STAGES LIT!", cx, 116, 11, 8, 1.0, :center, 0)
    else
      print_text("FROZEN OUT!", cx, 98, 8, 16, 1.0, :center, 0)
      print_text("STAGE #{@stage_num} / 3", cx, 122, 7, 8, 1.0, :center, 0)
    end

    print_text("SCORE: #{@score}", cx, 148, 7, 8, 1.0, :center, 0)
    print_text("MAX CHAIN: #{@max_combo}x", cx, 166, 12, 8, 1.0, :center, 0)

    # Medal Box
    if cleared
      mspr = medal_sprite(@earned_medal)
      if mspr
        blend(:add)
        circfill(cx, 206, 20 + Math.sin(@tick * 0.1) * 2, (@earned_medal >= 3 ? 10 : 12), 0.28)
        blend(:normal)
        spr_ext(mspr, cx - 8, 198, 0, 2.0, 2.0)
      end
      print_text("#{medal_label(@earned_medal)} MEDAL!", cx, 228, 10, 8, 1.0, :center, 0)
      if @earned_medal == 1
        print_text("NEXT SILVER: #{$cfg[:medal_silver_score]}", cx, 246, 6, 8, 1.0, :center, 0)
      elsif @earned_medal == 2
        print_text("NEXT GOLD: #{$cfg[:medal_gold_score]}", cx, 246, 10, 8, 1.0, :center, 0)
      else
        print_text("PERFECT STARLIGHT!", cx, 246, 11, 8, 1.0, :center, 0)
      end
    else
      print_text("CLEAR ALL 3 FOR MEDAL", cx, 210, 6, 8, 1.0, :center, 0)
    end

    # Tap Buttons (Retry / Title)
    rectfill(42, 272, w - 84, 38, 8, 0.92)
    rect(42, 272, w - 84, 38, 10, 2, 1.0)
    print_text("PLAY AGAIN", cx, 287, 7, 8, 1.0, :center, 0)

    rectfill(62, 318, w - 124, 30, 1, 0.92)
    rect(62, 318, w - 124, 30, 6, 1, 1.0)
    print_text("TITLE", cx, 329, 7, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# Invariant Verification & Balance Telemetry Hooks
# ==============================================================================

def uk_verify_once(scene)
  # 1. Verify Portal Medal Evaluation Boundaries
  raise "medal none failed" unless evaluate_medal(false, 20000) == 0
  raise "medal bronze failed" unless evaluate_medal(true, 1000) == 1
  raise "medal silver failed" unless evaluate_medal(true, $cfg[:medal_silver_score]) == 2
  raise "medal gold failed" unless evaluate_medal(true, $cfg[:medal_gold_score]) == 3

  # 2. Verify All 3 Stage Layouts (Vertical Reachability & Hazard Clearance)
  s = 1
  while s <= $stages.length
    lay = build_stage_layout(s)
    orns = lay[:ornaments]
    raise "stage #{s} too few ornaments" if orns.length < 18

    # Check start -> first ornament reachability
    st_pt = lay[:start_pos]
    first_d = 9999.0
    orns.each do |o|
      d = dist2d(st_pt[:x], st_pt[:y], o[:base_x], o[:y])
      first_d = d if d < first_d
    end
    raise "stage #{s} start unreachable (#{first_d})" if first_d > 145.0

    # Check top ornament -> top star reachability
    star = lay[:top_star]
    top_d = 9999.0
    orns.each do |o|
      d = dist2d(star[:x], star[:y], o[:base_x], o[:y])
      top_d = d if d < top_d
    end
    raise "stage #{s} top star unreachable (#{top_d})" if top_d > 155.0

    # Check hazard clearance from ornaments
    lay[:hazards].each do |hz|
      orns.each do |o|
        if dist2d(hz[:x], hz[:y], o[:base_x], o[:y]) < 32.0
          raise "stage #{s} hazard overlaps ornament"
        end
      end
    end

    s += 1
  end
end

def check_balance(scene)
  if scene.respond_to?(:read_stats)
    st = scene.read_stats
    {
      stage: st[:stage],
      score: st[:score],
      hp: st[:hp],
      lit: st[:lit],
      max_combo: st[:max_combo],
      dashes: st[:dashes],
      bells: st[:bells],
      wisps: st[:wisps],
      hits: st[:hits],
      medal: st[:medal]
    }
  else
    {}
  end
end

# ==============================================================================
# Entrypoint
# ==============================================================================

if $cfg[:scene] == :play
  run GameScene.new($cfg[:stage], 0, $cfg[:bot])
else
  run TitleScene.new
end

__END__
# ==============================================================================
# Custom Sprites (@SPRITE 16x16)
# ==============================================================================

@SPRITE :fairy_0 16x16
......0000......
.....0AAAA0.....
....0AA77AA0....
..000A7777A000..
.0CC00FFFF00CC0.
0CCC70F0F07CCC0.
0CC770FFFF077C0.
.0000088880000..
....088AA880....
...0888888880...
...0088888800...
.....07..70.....
.....0A..A0.....
......0..0......
................
................

@SPRITE :fairy_1 16x16
......0000......
.....0AAAA0.....
....0AA77AA0....
....0A7777A0....
....00FFFF00....
..0000F0F00000..
.0CCC0FFFF0CCC0.
0CC7708888077CC0
0CCC088AA880CCC0
.00088888888000.
...0088888800...
.....07..70.....
.....0A..A0.....
......0..0......
................
................

@SPRITE :orn_off 16x16
......0000......
......0550......
.....005500.....
...0055555500...
..055566655550..
.05566655555550.
.05565555555550.
.05555555555550.
.05555555555550.
.05555555555550.
..055555555550..
...0055555500...
.....000000.....
................
................
................

@SPRITE :orn_red 16x16
......0000......
......0AA0......
.....00AA00.....
...0088888800...
..088877E88880..
.08877E88888880.
.08878888A88880.
.0888888AAA8880.
.08888888A88880.
.08888888888880.
..088888888880..
...0088888800...
.....000000.....
................
................
................

@SPRITE :orn_gold 16x16
......0000......
......0990......
.....009900.....
...00AAAAAA00...
..0AAA777AAAA0..
.0AA777AAAAAAA0.
.0AA7AAAA9AAAA0.
.0AAAAAA999AAA0.
.0AAAAAAA9AAAA0.
.0AAA999999AAA0.
..0AA999999AA0..
...0099999900...
.....000000.....
................
................
................

@SPRITE :orn_blue 16x16
......0000......
......0AA0......
.....00AA00.....
...00CCCCCC00...
..0CCC777CCCC0..
.0CC777CCCCCCC0.
.0CC7CCCC7CCCC0.
.0CCCCCC777CCC0.
.0CCCCCCC7CCCC0.
.0CCC111111CCC0.
..0CC111111CC0..
...0011111100...
.....000000.....
................
................
................

@SPRITE :bell 16x16
......0000......
.....0AAAA0.....
....0AA77AA0....
...0AA77AAAA0...
...0AA7AAAAA0...
..0AA7AAAAAAA0..
..0AA7AAAAAAA0..
..0AAAAAAAAAA0..
.0AA99999999AA0.
.0A999AAAA999A0.
0AAA99999999AAA0
000000AAAA000000
......0990......
......0000......
................
................

@SPRITE :frost 16x16
.......00.......
......07C0......
......07C0......
..00..0CC0..00..
..07C00CC00C70..
...07CCCCCCC0...
....0CCCCCC0....
.0000CC77CC0000.
..07CCC77CCC70..
....0CCCCCC0....
...07C0CC0C70...
..00..0CC0..00..
......0C10......
......0110......
.......00.......
................

@SPRITE :wisp 16x16
.....000000.....
...0077777700...
..077777777770..
.0777C7777C7770.
.07770777707770.
.07777788777770.
.07777777777770.
..077CCCCCC770..
..007777777700..
.0777C7777C7770.
.07777777777770.
..077777777770..
...0077007700...
.....00..00.....
................
................

@SPRITE :star_top 16x16
.......00.......
......0AA0......
......07A0......
.....0A7AA0.....
.0000A77AAA0000.
0AAAA777AAAAAAA0
.0AAA7777AAAAA0.
..0AA77777AAA0..
...0AA777AAA0...
...0AA77AAAA0...
..0AAAA00AAAA0..
..0AA90..09AA0..
.0AA90....09AA0.
.0000......0000.
................
................

@SPRITE :medal_bronze 16x16
...0000..0000...
...0880..0880...
....08800880....
.....088880.....
....00444400....
...0449999440...
..049997799940..
..049979999940..
..049999999440..
..049999994440..
..044999944440..
...0444444440...
....00444400....
......0000......
................
................

@SPRITE :medal_silver 16x16
...0000..0000...
...0CC0..0CC0...
....0CC00CC0....
.....0CCCC0.....
....00555500....
...0556666550...
..056677776650..
..056776666650..
..056666666550..
..056666665550..
..055666655550..
...0555555550...
....00555500....
......0000......
................
................

@SPRITE :medal_gold 16x16
...0000..0000...
...0880..0880...
....08800880....
.....088880.....
....00999900....
...099AAAA990...
..09AA7777AA90..
..09A77AAAA990..
..09AAAAAAA990..
..09AAAAAA9990..
..099AAAA99990..
...0999999990...
....00999900....
......0000......
................
................

# ==============================================================================
# Sound Effects (@SFX) & 4ch Christmas Sleigh-Bell Waltz Music (@MUSIC)
# ==============================================================================

@SFX :ui_ok
wave:triangle freq:523->784 dur:0.09 env:decay vol:0.7

@SFX :dash
wave:pulse12 freq:360->820 dur:0.12 env:decay vol:0.65

@SFX :dash_empty
wave:triangle freq:220->140 dur:0.10 env:decay vol:0.55

@SFX :chime
wave=sine speed=2 c6 e6 g6:fade

@SFX :bell
wave=pulse12 speed=2 e6 g6 b6 e7:fade

@SFX :wisp_hit
wave:noise freq:720->240 dur:0.14 env:punch vol:0.65

@SFX :hurt
wave:saw freq:260->95 dur:0.22 env:decay vol:0.7

@SFX :stage_clear
wave=pulse12 speed=2 c5 e5 g5 c6 e6 g6:fade

@SFX :medal
wave=pulse12 speed=2 g5 c6 e6 g6 r e6 g6 c7:fade

@SFX :gameover
wave=triangle speed=4 g4 f4 e4 d4 c4:fade

# 4ch Sparkling 6/8 Christmas Gliding Music (exact 48 steps per channel)
@MUSIC :bgm_play
ch0: wave=pulse12 speed=7 g5 r e5 c5 r g4 a4 b4 c5 d5 r r a5 r f5 d5 r a4 b4 c5 d5 e5 r r g5 r e5 c5 r e5 f5 g5 a5 g5 r r e5 r d5 c5 r b4 c5 d5 e5 c5 r r
ch1: wave=triangle speed=7 c3 r r g3 r r f3 r r g3 r r d3 r r a3 r r g3 r r c4 r r c3 r r g3 r r f3 r r c4 r r g3 r r g2 r r c3 r r c3 r r
ch2: wave=sine speed=7 r r e6 r r c6 r r f6 r r d6 r r f6 r r d6 r r g6 r r e6 r r e6 r r c6 r r a6 r r g6 r r g6 r r f6 r r e6 r r r
ch3: wave=noise speed=7 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6 c6 r c6 r r c6

# 4ch Starlight Clear Fanfare Loop (exact 24 steps per channel)
@MUSIC :bgm_clear
ch0: wave=pulse12 speed=7 c6 r e6 g6 r c7 b6 a6 g6 e6 r r f6 r a6 g6 r e6 d6 c6 d6 c6 r r
ch1: wave=triangle speed=7 c3 r g3 c4 r g3 c3 r g3 c4 r r f3 r c4 e3 r g3 g3 r g2 c3 r r
ch2: wave=sine speed=7 r e6 r r g6 r r a6 r r g6 r r a6 r r g6 r r f6 r e6 r r
ch3: wave=noise speed=7 c6 r r c6 r r c6 r r c6 r r c6 r r c6 r r c6 r c6 c6 r r
