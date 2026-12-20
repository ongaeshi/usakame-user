# ==============================================================================
# 79. SEARCH FOR SANTA
# ------------------------------------------------------------------------------
# 吹雪の夜空を食べ物で耐え抜き、高速飛来するサンタクロースをジャンプで捕まえ続ける
# エンドレス我慢＆一撃捕獲アクション（1:銅 / 2:銀 / 3+:金メダル）
# 320x320 正方形（上空の見晴らし＆スマホ縦最適） / 1ファイル完結 / クラスベースシーン
# 縮小背景@BG+手書きオーロラミックス / レアアイテム「パラソル」 / 4ch 北欧ワルツBGM
#
# 【操作方法】
#   ← / →           : 左右移動（雪の濃い筋を避け、食べ物・パラソルを拾い、サンタへ位置取り）
#   Z (ボタン1)     : 大ジャンプ（※着地時に大きめの雪埋まり硬直あり！連打厳禁）
#   マウス / タップ : タイトル画面の [PLAY] / [AUTO DEMO]、デモ中の隅タップで復帰
# ==============================================================================

config(
  width: 320,
  height: 320,
  scale: 2.0,
  title: "79. SEARCH FOR SANTA",
  save_id: "search_for_santa",
  save_salt: "p7g79sfs"
)

# --- Shallow Config & Balance Table ---
$cfg = {
  w: 320,
  h: 320,
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  bot: arg(:bot, :none),              # :none | :idle | :mash | :human
  god: arg(:god, false),
  santa_scale: arg(:santa_scale, 1.0), # 1.0 = normal, <1.0 = faster for debug
  start_caught: arg(:caught, 0),       # Debug hook: start with N Santas already caught
  start_hp: arg(:hp, 100.0),           # Debug hook: initial warmth HP

  # World & Player physics
  ground_y: 276,
  player_r: 7,
  move_speed: 2.35,
  air_move_speed: 1.55,
  jump_vy: -9.6,
  gravity: 0.26,
  landing_lag: 44,                    # Heavy snow-sink landing lag (forbids jump spam)
  jump_buf_max: 7,                    # Pre-input buffer near end of landing lag

  # Warmth (HP) & Blizzard Snow
  max_hp: 100.0,
  cold_drain: 0.007,                  # Gentle ambient chill per frame
  snow_dmg: 3.4,                      # Damage per standard blizzard snowflake hit
  fine_snow_dmg: 1.5,                 # Small chip damage from dense fine snow (2nd Santa+)
  snow_hit_cd: 6,                     # Brief i-frame between flake hits
  snow_target_base: 48,               # Base active hazard snowflakes
  snow_gust_extra: 20,                # Extra flakes during blizzard gusts
  fine_snow_per_catch: 20,            # Extra small-damage snow flakes per caught Santa
  fine_snow_max: 60,                  # Cap extra fine snow flakes
  snow_speed_min: 1.40,
  snow_speed_max: 2.45,

  # Warm Food (Survival Drops - tuned so HP still grinds down over time)
  food_cd_min: 310,
  food_cd_max: 470,
  food_ground_life: 140,              # Frames food stays on snow before burying
  food_heal_cocoa: 14.0,
  food_heal_cookie: 10.0,
  food_heal_chicken: 20.0,

  # Rare Parasol Item (2nd Santa+, rare chance, fast drop, instant vanish, long joyful shield)
  parasol_cd_min: 1200,               # 20s-35s check interval
  parasol_cd_max: 2100,
  parasol_chance: 55,                 # % chance to actually drop when timer fires (truly rare)
  parasol_fall_vy: 3.10,              # Falls very fast!
  parasol_ground_life: 24,            # Vanishes in ~0.4s after touching snow!
  parasol_dur: 600,                   # Full 10 seconds of complete snow protection!

  # Santa Sleigh Spawning, Endless Scaling & Catching
  santa_first_min: 1140,              # ~19s-28s for 1st sighting
  santa_first_max: 1680,
  santa_cd_min: 1620,                 # ~27s-46s base interval for subsequent sightings
  santa_cd_max: 2760,
  santa_cd_step: 0.24,                # +24% longer wait per caught Santa (harder to encounter)
  santa_cd_max_mul: 2.20,             # Cap interval multiplier
  santa_speed_step: 0.12,             # +12% faster sleigh per caught Santa
  santa_speed_max_mul: 1.48,          # Cap speed multiplier
  santa_warn_frames: 38,              # Base bell & starlight telegraph before entry
  santa_warn_min: 22,                 # Minimum telegraph at high catch counts
  santa_catch_dx: 13,
  santa_catch_dy: 10,

  # Human-like Bot parameters (realistic reaction delay, cadence, and miss rate)
  bot_react_min: 11,
  bot_react_max: 18,
  bot_cadence_min: 6,
  bot_cadence_max: 12,
  bot_miss_rate: 18,                  # % chance to miss a food/dodge decision
  bot_santa_aim_err: 34               # Horizontal/timing error when jumping at Santa
}

# Santa trajectory table (all guaranteed reachable by uk_verify_once across endless tiers)
# Color-coded hints so players can anticipate trajectory style:
#   col 10 (Gold) = High/Flat, col 12 (Cyan) = Dive/Swoop, col 14 (Pink) = Wave/Feint
$santa_patterns = [
  { id: :high_dash,    label: "HIGH",  col: 10, dur: 52, min_caught: 0 },
  { id: :diving_arc,   label: "DIVE",  col: 12, dur: 60, min_caught: 0 },
  { id: :wave_sleigh,  label: "WAVE",  col: 14, dur: 68, min_caught: 0 },
  { id: :feint_climb,  label: "CLIMB", col: 14, dur: 58, min_caught: 0 },
  { id: :swoop_drop,   label: "SWOOP", col: 12, dur: 62, min_caught: 0 },
  { id: :zigzag_dive,  label: "ZIG",   col: 14, dur: 56, min_caught: 1 },
  { id: :late_dip,     label: "DIP",   col: 12, dur: 52, min_caught: 1 },
  { id: :high_skimmer, label: "SKIM",  col: 10, dur: 48, min_caught: 2 }
]

# Pure helper: effective Santa flight duration (shrinks as more Santas are caught)
def santa_effective_dur(pat, caught)
  mul = 1.0 + caught.to_f * $cfg[:santa_speed_step]
  mul = $cfg[:santa_speed_max_mul] if mul > $cfg[:santa_speed_max_mul]
  dur = (pat[:dur].to_f / mul).round
  dur = 30 if dur < 30
  dur
end

# Pure helper: medal tier from catch count (1: bronze, 2: silver, 3+: gold)
def medal_for_catches(catches)
  return :gold if catches >= 3
  return :silver if catches >= 2
  return :bronze if catches >= 1
  :none
end

def medal_rank(medal)
  return 3 if medal == :gold
  return 2 if medal == :silver
  return 1 if medal == :bronze
  0
end

def medal_from_rank(rank)
  return :gold if rank >= 3
  return :silver if rank >= 2
  return :bronze if rank >= 1
  :none
end

def medal_label(medal)
  return "GOLD MEDAL" if medal == :gold
  return "SILVER MEDAL" if medal == :silver
  return "BRONZE MEDAL" if medal == :bronze
  "NO MEDAL"
end

def medal_color(medal)
  return 10 if medal == :gold
  return 6 if medal == :silver
  return 9 if medal == :bronze
  5
end

def medal_spr(medal)
  return :medal_gold if medal == :gold
  return :medal_silver if medal == :silver
  return :medal_bronze if medal == :bronze
  nil
end

# Pure helper: compute Santa (x, y) for pattern, progress t in [0..1], direction (+1/-1)
def santa_pos_at(pattern_id, t, dir)
  w = $cfg[:w]
  x = dir > 0 ? (-24.0 + (w + 48.0) * t) : (w + 24.0 - (w + 48.0) * t)
  y = 100.0
  if pattern_id == :high_dash
    y = 92.0 + sin(t * Math::PI * 2.0) * 4.0
  elsif pattern_id == :diving_arc
    y = 44.0 + 92.0 * sin(t * Math::PI)
  elsif pattern_id == :wave_sleigh
    y = 116.0 - 38.0 * cos(t * Math::PI * 3.0)
  elsif pattern_id == :feint_climb
    y = 154.0 - 76.0 * (t * t)
  elsif pattern_id == :swoop_drop
    u = (t - 0.22) / 0.78
    u = 0.0 if u < 0.0
    u = 1.0 if u > 1.0
    y = 52.0 + 86.0 * sin(u * Math::PI)
  elsif pattern_id == :zigzag_dive
    y = 104.0 - 30.0 * sin(t * Math::PI * 4.0)
  elsif pattern_id == :late_dip
    y = 66.0 + 68.0 * sin((t * t) * Math::PI)
  elsif pattern_id == :high_skimmer
    y = 92.0 + 18.0 * cos(t * Math::PI * 2.0)
  end
  [x, y]
end

# Pure helper: compute player's minimum reachable head-center Y at jump apex
def player_jump_apex_y
  gy = $cfg[:ground_y].to_f
  vy = $cfg[:jump_vy].to_f
  g  = $cfg[:gravity].to_f
  peak_rise = (vy * vy) / (2.0 * g)
  # Player body center is py - 8
  gy - peak_rise - 8.0
end

# Format frames (60FPS) to MM:SS.d
def fmt_time(frames)
  total_ds = ((frames * 10) / 60).to_i
  ds = total_ds % 10
  total_s = total_ds / 10
  sec = total_s % 60
  min = total_s / 60
  sprintf("%02d:%02d.%d", min, sec, ds)
end

# ==============================================================================
# EffectSystem: Hitstop, Screen Shake, Particles, Floating Popups
# ==============================================================================
class EffectSystem
  attr_reader :hitstop, :shake_t

  def initialize
    @hitstop = 0
    @shake_t = 0
    @shake_amt = 0
    @flash_t = 0
    @flash_col = 7
    @particles = []
    @popups = []
  end

  def add_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def add_shake(frames, amt)
    @shake_t = frames if frames > @shake_t
    @shake_amt = amt if amt > @shake_amt
  end

  def add_flash(frames, col = 7)
    @flash_t = frames
    @flash_col = col
  end

  def spawn_burst(x, y, count, cols, spd_min = 0.8, spd_max = 2.6, life_min = 14, life_max = 28, grav = 0.05)
    count.times do
      ang = rand() * Math::PI * 2.0
      spd = spd_min + rand() * (spd_max - spd_min)
      life = life_min + rand(life_max - life_min + 1)
      col = cols[rand(cols.size)]
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * spd, vy: sin(ang) * spd - 0.4,
        life: life, max_life: life,
        col: col, grav: grav, sz: (rand(100) < 35 ? 2 : 1)
      }
    end
  end

  def spawn_snow_splash(x, y, count = 10)
    count.times do
      vx = (rand() - 0.5) * 3.4
      vy = -1.2 - rand() * 2.2
      life = 14 + rand(14)
      @particles << {
        x: x.to_f, y: y.to_f, vx: vx, vy: vy,
        life: life, max_life: life,
        col: (rand(2) == 0 ? 7 : 12), grav: 0.14, sz: 2
      }
    end
  end

  def spawn_popup(x, y, text, col = 10, life = 44)
    @popups << { x: x.to_f, y: y.to_f, text: text, col: col, life: life, max_life: life }
  end

  def update
    @hitstop -= 1 if @hitstop > 0
    if @shake_t > 0
      @shake_t -= 1
      @shake_amt = 0 if @shake_t == 0
    end
    @flash_t -= 1 if @flash_t > 0

    kept_p = []
    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vy] += p[:grav]
      p[:life] -= 1
      kept_p << p if p[:life] > 0
    end
    @particles = kept_p

    kept_pop = []
    @popups.each do |pop|
      pop[:y] -= 0.45
      pop[:life] -= 1
      kept_pop << pop if pop[:life] > 0
    end
    @popups = kept_pop
  end

  def apply_camera
    if @shake_t > 0 && @shake_amt > 0
      ox = rand(-@shake_amt..@shake_amt)
      oy = rand(-@shake_amt..@shake_amt)
      camera(ox, oy)
    else
      camera(0, 0)
    end
  end

  def draw_particles
    @particles.each do |p|
      a = p[:life].to_f / p[:max_life].to_f
      a = 1.0 if a > 1.0
      if p[:sz] > 1
        rectfill(p[:x].to_i, p[:y].to_i, 2, 2, p[:col], a)
      else
        pset(p[:x].to_i, p[:y].to_i, p[:col], a)
      end
    end
  end

  def draw_popups
    @popups.each do |pop|
      a = pop[:life].to_f / pop[:max_life].to_f
      a = a * 1.4
      a = 1.0 if a > 1.0
      print_text(pop[:text], pop[:x].to_i, pop[:y].to_i, pop[:col], 8, a, :center, 0)
    end
  end

  def draw_flash
    if @flash_t > 0
      a = (@flash_t.to_f / 12.0) * 0.45
      a = 0.45 if a > 0.45
      rectfill(0, 0, $cfg[:w], $cfg[:h], @flash_col, a)
    end
  end
end

# ==============================================================================
# BotInput: :none (human), :idle, :mash, :human (realistic human-like heuristic)
# ==============================================================================
class BotInput
  attr_reader :mode

  def initialize(mode)
    @mode = mode
    @dir = :none
    @jump_edge = false
    @prev_jump = false
    @cadence_t = 0
    @santa_react_t = 0
    @santa_seen_id = -1
    @santa_plan_x = 160.0
    @santa_plan_f = -1
    @santa_will_miss = false
  end

  def update(scene)
    @jump_edge = false
    return if @mode == :none

    if @mode == :idle
      @dir = :none
      @prev_jump = false
      return
    end

    if @mode == :mash
      # Constantly paces and mashes jump whenever possible -> suffers heavy landing lag
      @dir = ((scene.frame / 28) % 2 == 0) ? :right : :left
      want_jump = (scene.frame % 3 == 0)
      @jump_edge = want_jump && !@prev_jump
      @prev_jump = want_jump
      return
    end

    # :human bot
    # 1. Track Santa sightings with realistic reaction delay & imperfect intercept aim
    if scene.santa_state == :warn || scene.santa_state == :fly
      if scene.santa_spawn_count != @santa_seen_id
        @santa_seen_id = scene.santa_spawn_count
        @santa_react_t = $cfg[:bot_react_min] + rand($cfg[:bot_react_max] - $cfg[:bot_react_min] + 1)
        @santa_plan_f = -1
        # Even skilled players often take ~3 sightings to catch Santa (~30-35% per pass)
        @santa_will_miss = (rand(100) < 56)
      end

      if @santa_react_t > 0
        @santa_react_t -= 1
      else
        if scene.santa_state == :warn
          # Move toward center-ish side while waiting for Santa to enter
          target_x = scene.santa_dir > 0 ? 128.0 : 192.0
          if (scene.px - target_x).abs > 10
            @dir = scene.px < target_x ? :right : :left
          else
            @dir = :none
          end
        elsif scene.santa_state == :fly
          # Compute intercept point once after seeing trajectory for ~10F
          if @santa_plan_f < 0 && scene.santa_t >= 0.12
            plan = scene.estimate_santa_intercept(@santa_will_miss)
            @santa_plan_x = plan[0]
            @santa_plan_f = plan[1]
          end

          if @santa_plan_f >= 0
            dx = @santa_plan_x - scene.px
            if dx.abs > 6
              @dir = dx > 0 ? :right : :left
            else
              @dir = :none
            end
            # Trigger jump when close to planned jump frame
            if scene.frame >= @santa_plan_f && scene.frame <= @santa_plan_f + 4 && scene.can_jump?
              @jump_edge = true
            end
            return
          end
        end
      end
    end

    # 2. Normal survival cadence: collect food & dodge dense snow pockets
    @cadence_t -= 1
    if @cadence_t <= 0
      @cadence_t = $cfg[:bot_cadence_min] + rand($cfg[:bot_cadence_max] - $cfg[:bot_cadence_min] + 1)
      if rand(100) < $cfg[:bot_miss_rate]
        return
      end
      @dir = scene.choose_human_survival_dir
    end
  end

  def down?(key)
    return btn(key) if @mode == :none
    return @jump_edge if key == 1
    @dir == key
  end

  def pressed?(key)
    return btnp(key) if @mode == :none
    return @jump_edge if key == 1
    false
  end
end

# ==============================================================================
# NightSkyRenderer: Resized @BG Image + Procedural Aurora, Stars & Snowfield Mix
# ==============================================================================
class NightSkyRenderer
  def initialize
    @stars = []
    40.times do
      @stars << {
        x: rand(320),
        y: rand(175),
        phase: rand(120),
        bright: rand(3)
      }
    end
    @bg_snow = []
    56.times do
      @bg_snow << {
        x: rand(320).to_f,
        y: rand(276).to_f,
        spd: 0.45 + rand() * 0.75,
        drift: 0.2 + rand() * 0.4
      }
    end
  end

  def update(wind)
    @bg_snow.each do |s|
      s[:x] += wind * 0.45 + s[:drift] * 0.2
      s[:y] += s[:spd]
      s[:x] -= 320.0 if s[:x] >= 320.0
      s[:x] += 320.0 if s[:x] < 0.0
      if s[:y] >= 276.0
        s[:y] = -2.0
        s[:x] = rand(320).to_f
      end
    end
  end

  def draw(tick, santa_active)
    w = $cfg[:w]
    gy = $cfg[:ground_y]

    # Resized Christmas village night background (@BG :christmas_night)
    cls(0)
    bg(:christmas_night, fit: :cover, dim: santa_active ? 0.16 : 0.28)

    # Shimmering procedural Aurora curtains blended over upper sky
    blend(:add)
    20.times do |i|
      ax = i * 17 - 10
      w1 = sin(tick * 0.022 + i * 0.42) * 12.0
      w2 = sin(tick * 0.015 + i * 0.25 + 1.2) * 9.0
      ay = 26 + (w1 + w2 * 0.5).to_i
      h_curtain = 38 + (sin(tick * 0.019 + i * 0.55) * 10).to_i
      col = (i % 3 == 0) ? 11 : 12
      alpha = santa_active ? 0.095 : 0.055
      quadfill(ax, ay, ax + 22, ay - 4, ax + 26, ay + h_curtain, ax + 4, ay + h_curtain + 4, col, alpha)
    end
    blend(:normal)

    # Twinkling stars mixed into upper night sky
    @stars.each do |st|
      tw = sin((tick + st[:phase]) * 0.08)
      next if tw < -0.50
      col = st[:bright] == 0 ? 7 : (st[:bright] == 1 ? 12 : 10)
      a = 0.40 + (tw + 0.50) * 0.35
      a = 1.0 if a > 1.0
      pset(st[:x], st[:y], col, a)
      if st[:bright] == 2 && tw > 0.65
        pset(st[:x] - 1, st[:y], col, 0.42)
        pset(st[:x] + 1, st[:y], col, 0.42)
      end
    end

    # Ambient background snowfall (non-hazardous)
    @bg_snow.each do |s|
      pset(s[:x].to_i, s[:y].to_i, 6, 0.48)
    end

    # Foreground snowfield ground (blends smoothly over village bottom edge)
    rectfill(0, gy - 3, w, 3, 7, 0.42)
    rectfill(0, gy, w, $cfg[:h] - gy, 7)
    rectfill(0, gy, w, 3, 12, 0.35)
    rectfill(0, gy + 8, w, $cfg[:h] - gy - 8, 6, 0.55)
    rectfill(0, gy + 22, w, $cfg[:h] - gy - 22, 13, 0.30)
  end
end

# ==============================================================================
# TitleScene: Tap [ PLAY ] & [ AUTO DEMO ], Best Record & Medal, Clear Controls
# ==============================================================================
class TitleScene
  def initialize
    @tick = 0
    @sky = NightSkyRenderer.new
    @cursor = 0 # 0: PLAY, 1: AUTO DEMO
    @best_catches = save_get(:best_catches, 0).to_i
    @best_medal = medal_from_rank(save_get(:best_medal, 0).to_i)
    @best_surv = save_get(:best_surv, 0).to_i
    @total_catches = save_get(:total_catches, 0).to_i
    @demo_santa_x = -36.0
    music(:bgm_night, true, 0.58)
  end

  def update
    @tick += 1
    @sky.update(-0.6)

    # Decorative Santa silhouette crossing title sky
    @demo_santa_x += 1.65
    @demo_santa_x = -60.0 if @demo_santa_x > 380.0

    # Keyboard / Pad selection
    if btnp(:up) || btnp(:down)
      @cursor = 1 - @cursor
      sfx(:ui_ok, -1, 0.7)
    end
    if btnp(1) || btnp(:enter) || btnp(:space)
      sfx(:ui_ok, -1, 0.9)
      if @cursor == 0
        run GameScene.new(:none)
      else
        run GameScene.new(:human, true)
      end
      return
    end

    # Mouse / Mobile Tap buttons
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      # [ PLAY ] button rect: x=76..244, y=184..212
      if mx >= 76 && mx <= 244 && my >= 184 && my <= 212
        sfx(:ui_ok, -1, 0.9)
        run GameScene.new(:none)
        return
      end
      # [ AUTO DEMO ] button rect: x=76..244, y=220..246
      if mx >= 76 && mx <= 244 && my >= 220 && my <= 246
        sfx(:ui_ok, -1, 0.9)
        run GameScene.new(:human, true)
        return
      end
    end
  end

  def draw
    @sky.draw(@tick, false)

    # Decorative Santa crossing high sky
    sy = 78 + (sin(@tick * 0.06) * 8).to_i
    spr(spr_id(:santa_sleigh, (@tick / 8) % 2), @demo_santa_x.to_i, sy)
    # Sparkle trail
    blend(:add)
    4.times do |i|
      circfill((@demo_santa_x - 6 - i * 8).to_i, sy + 9 + (i % 2) * 2, 2, 10, 0.45 - i * 0.09)
    end
    blend(:normal)

    # Cute player standing on snow looking up
    spr(spr_id(:player_idle, (@tick / 20) % 2), 152, $cfg[:ground_y] - 16)

    # Title banner
    print_text("SEARCH FOR", 160, 24, 12, 16, 1.0, :center, 1, 0)
    print_text("SANTA", 160, 44, 8, 16, 1.0, :center, 7, 0)
    print_text("Endless Blizzard & Santa Hunt!", 160, 100, 7, 8, 0.95, :center, 1)

    # Best record & medal panel
    rectfill(18, 114, 284, 60, 1, 0.80)
    rect(18, 114, 284, 60, 12, 1, 0.85)
    mspr = medal_spr(@best_medal)
    if @best_catches > 0
      spr(mspr, 28, 122) if mspr
      print_text("BEST: #{@best_catches} CAUGHT (#{medal_label(@best_medal)})", 168, 122, medal_color(@best_medal), 8, 1.0, :center, 0)
      print_text("MAX SURV: #{fmt_time(@best_surv)}  TOTAL: #{@total_catches}", 168, 136, 7, 8, 1.0, :center, 0)
    else
      print_text("MEDALS: 1:BRONZE  2:SILVER  3+:GOLD", 160, 122, 10, 8, 1.0, :center, 0)
      print_text("MAX SURVIVAL: #{fmt_time(@best_surv)}", 160, 136, 7, 8, 1.0, :center, 0)
    end
    print_text("LR: MOVE   Z(BTN1): JUMP (HEAVY LAG!)", 160, 150, 6, 8, 0.95, :center, 0)
    print_text("2ND SANTA+: RARE PARASOL BLOCKS SNOW!", 160, 162, 14, 8, 0.95, :center, 0)

    # [ PLAY ] button (high-duty pulse so capture never misses it)
    play_sel = (@cursor == 0)
    play_col = play_sel ? ((@tick % 40) < 30 ? 8 : 9) : 1
    rectfill(76, 184, 168, 28, play_col, 0.92)
    rect(76, 184, 168, 28, 7, play_sel ? 2 : 1)
    print_text("[ PLAY ]", 160, 190, 7, 16, 1.0, :center, 0)

    # [ AUTO DEMO ] button
    demo_sel = (@cursor == 1)
    demo_col = demo_sel ? 12 : 1
    rectfill(76, 220, 168, 26, demo_col, 0.88)
    rect(76, 220, 168, 26, 12, demo_sel ? 2 : 1)
    print_text("[ AUTO DEMO ]", 160, 229, 7, 8, 1.0, :center, 0)

    # Footer hint (always visible, subtle color shift)
    hint_col = (@tick % 40) < 30 ? 7 : 6
    print_text("TAP BUTTON OR PRESS Z TO START", 160, 294, hint_col, 8, 1.0, :center, 1)
  end
end

# ==============================================================================
# GameScene: Endless Blizzard Survival, Rare Parasol & Progressive Santa Hunt
# ==============================================================================
class GameScene
  attr_reader :px, :py, :vy, :hp, :max_hp, :score, :frame
  attr_reader :survived_frames, :snow_hits, :foods_eaten
  attr_reader :santa_spawn_count, :santa_caught, :jump_count, :lag_frames
  attr_reader :snow_spawned, :santa_state, :santa_dir, :santa_t, :state
  attr_reader :parasols_got, :snow_blocked, :parasol_t

  def initialize(bot_mode = $cfg[:bot], is_demo = false, start_caught_pause = false)
    @is_demo = is_demo
    @bot = BotInput.new(bot_mode)
    @fx = EffectSystem.new
    @sky = NightSkyRenderer.new
    @decal_surf = create_surface($cfg[:w], $cfg[:h], :gpu)
    clear_surface(@decal_surf, nil)

    @state = :play # :play | :caught_pause | :dead (endless until frozen)
    @frame = 0
    @survived_frames = 0
    @result_t = 0
    @catch_pause_t = 0
    @catch_pause_new_medal = false
    @catch_pause_bonus = 0

    # Player state
    @px = 160.0
    @py = $cfg[:ground_y].to_f
    @vy = 0.0
    @facing = 1
    @on_ground = true
    @lag_timer = 0
    @jump_buf = 0
    @inv_snow_t = 0
    @warm_glow_t = 0
    @walk_t = 0

    @max_hp = $cfg[:max_hp].to_f
    @hp = $cfg[:start_hp].to_f.clamp(1.0, @max_hp)
    @score = 0
    @santa_bonus = 0

    # Stats / Telemetry
    @snow_hits = 0
    @foods_eaten = 0
    @santa_spawn_count = 0
    @santa_caught = $cfg[:start_caught].to_i
    @santa_caught = 0 if @santa_caught < 0
    @jump_count = 0
    @lag_frames = 0
    @snow_spawned = 0
    @parasols_got = 0
    @snow_blocked = 0

    # Blizzard wind & flakes
    @wind = -0.5
    @gust_power = 0.0
    @flakes = []
    # Pre-seed upper sky snow so frame 1 already feels like a snowy night (safe above player)
    24.times do
      @flakes << make_flake(rand(150).to_f)
    end

    # Foods
    @foods = []
    @food_cd = 110 + rand(80)

    # Rare Parasol (only spawns from 2nd Santa onward, i.e. @santa_caught >= 1)
    @parasols = []
    @parasol_cd = next_parasol_cd(true)
    @parasol_t = 0

    # Santa state
    @santa_state = :wait # :wait | :warn | :fly | :caught_fx
    @santa_cd = next_santa_cd(true)
    @santa_warn_t = 0
    @santa_pat = $santa_patterns[0]
    @santa_dur = @santa_pat[:dur]
    @santa_dir = 1
    @santa_t = 0.0
    @santa_x = -40.0
    @santa_y = 100.0
    @santa_trail = []
    @miss_banner_t = 0
    @near_miss_shown = false

    # Catch celebration FX & medal banner
    @santa_fx_t = 0
    @caught_fx_x = 160.0
    @caught_fx_y = 110.0
    @medal_banner_t = 0
    @medal_banner_medal = :none

    if start_caught_pause
      @santa_caught = 1 if @santa_caught < 1
      @hp = ($cfg[:start_hp].to_f < 100.0 ? $cfg[:start_hp].to_f : 35.0).clamp(1.0, @max_hp)
      @state = :caught_pause
      @santa_state = :caught_fx
      @catch_pause_t = 0
      @catch_pause_new_medal = true
      @catch_pause_bonus = 5000 * @santa_caught
      @santa_bonus = @catch_pause_bonus
      @medal_banner_medal = medal_for_catches(@santa_caught)
      music(:bgm_celebrate, true, 0.62)
    else
      music(:bgm_night, true, 0.58)
    end
  end

  def next_parasol_cd(is_initial = false)
    lo = $cfg[:parasol_cd_min]
    hi = $cfg[:parasol_cd_max]
    if is_initial
      lo = (lo * 0.80).to_i
      hi = (hi * 0.85).to_i
    end
    lo + rand(hi - lo + 1)
  end

  def next_santa_cd(is_first)
    sc = $cfg[:santa_scale].to_f
    sc = 0.1 if sc < 0.1
    # Harder to encounter as more Santas are caught
    cd_mul = 1.0 + @santa_caught.to_f * $cfg[:santa_cd_step]
    cd_mul = $cfg[:santa_cd_max_mul] if cd_mul > $cfg[:santa_cd_max_mul]

    if is_first && @santa_caught == 0
      lo = ($cfg[:santa_first_min] * sc).to_i
      hi = ($cfg[:santa_first_max] * sc).to_i
    else
      lo = ($cfg[:santa_cd_min] * cd_mul * sc).to_i
      hi = ($cfg[:santa_cd_max] * cd_mul * sc).to_i
    end
    lo = 90 if lo < 90
    hi = lo + 60 if hi <= lo
    lo + rand(hi - lo + 1)
  end

  def choose_santa_pattern
    pool = []
    $santa_patterns.each do |pat|
      if @santa_caught >= pat[:min_caught]
        pool << pat
        # Weight trickier patterns higher as catch count rises
        if pat[:min_caught] > 0 && @santa_caught >= pat[:min_caught]
          pool << pat
        end
      end
    end
    pool = [$santa_patterns[0]] if pool.empty?
    pool[rand(pool.size)]
  end

  def make_flake(start_y = -6.0, fine = false)
    @snow_spawned += 1
    x = rand(360).to_f - 20.0
    if fine
      # Small-damage fast-drifting fine snow (appears from 2nd Santa onward)
      spd = $cfg[:snow_speed_min] * 1.15 + rand() * ($cfg[:snow_speed_max] - $cfg[:snow_speed_min]) * 1.15
      {
        x: x,
        y: start_y,
        vx: (rand() - 0.5) * 0.85,
        vy: spd,
        r: 1,
        dmg: $cfg[:fine_snow_dmg],
        fine: true,
        phase: rand(60)
      }
    else
      spd = $cfg[:snow_speed_min] + rand() * ($cfg[:snow_speed_max] - $cfg[:snow_speed_min])
      {
        x: x,
        y: start_y,
        vx: (rand() - 0.5) * 0.45,
        vy: spd,
        r: (rand(100) < 28 ? 3 : 2),
        dmg: $cfg[:snow_dmg],
        fine: false,
        phase: rand(60)
      }
    end
  end

  def can_jump?
    @on_ground && @lag_timer <= 0
  end

  # Helper for human bot: choose direction to grab parasol/food & survive snow
  def choose_human_survival_dir
    # 0. Rush for rare parasol whenever it appears!
    if !@parasols.empty?
      p_item = @parasols[0]
      dx = p_item[:x] - @px
      return :none if dx.abs < 5.0
      return dx > 0 ? :right : :left
    end

    # 1. Prioritize reachable food (even more aggressively when parasol shield is active!)
    best_food = nil
    best_dist = 999.0
    @foods.each do |f|
      next if f[:y] < 110
      d = (f[:x] - @px).abs
      if d < best_dist
        best_dist = d
        best_food = f
      end
    end

    if best_food && (@parasol_t > 0 || @hp < 82.0 || best_dist < 85.0)
      dx = best_food[:x] - @px
      return :none if dx.abs < 5.0
      return dx > 0 ? :right : :left
    end

    # With parasol shield active, no need to dodge snow - drift toward center
    if @parasol_t > 0
      dx = 160.0 - @px
      return :none if dx.abs < 12.0
      return dx > 0 ? :right : :left
    end

    # 2. Otherwise evaluate snow density left / stay / right in danger zone ahead of player
    scores = [0.0, 0.0, 0.0] # [left, stay, right]
    cand_xs = [@px - 22.0, @px, @px + 22.0]
    3.times do |i|
      cx = cand_xs[i]
      if cx < 24.0 || cx > 296.0
        scores[i] += 25.0 # Avoid screen edges
      end
      scores[i] += ((cx - 160.0).abs) * 0.03
    end

    @flakes.each do |fl|
      next if fl[:y] < @py - 88.0 || fl[:y] > @py + 4.0
      dt = (@py - 10.0 - fl[:y]) / (fl[:vy] > 0.2 ? fl[:vy] : 0.2)
      next if dt < 0.0 || dt > 38.0
      pred_x = fl[:x] + (fl[:vx] + @wind) * dt
      3.times do |i|
        d = (pred_x - cand_xs[i]).abs
        if d < 18.0
          scores[i] += (18.0 - d) * 1.4
        end
      end
    end

    best_i = 1
    best_i = 0 if scores[0] < scores[best_i] - 1.5
    best_i = 2 if scores[2] < scores[best_i] - 1.5
    return :left if best_i == 0
    return :right if best_i == 2
    :none
  end

  # Helper for human bot: estimate intercept point & jump frame for active Santa
  def estimate_santa_intercept(will_miss)
    dur = @santa_dur.to_f
    cur_f = (@santa_t * dur).to_i
    gy = $cfg[:ground_y].to_f
    vy0 = $cfg[:jump_vy].to_f
    g = $cfg[:gravity].to_f
    apex_y = player_jump_apex_y

    best_x = 160.0
    best_jump_f = @frame + 12
    best_margin = -999.0

    # Scan future Santa frames for a reachable window
    f = cur_f + 12
    while f < dur.to_i - 3
      t = f.to_f / dur
      pos = santa_pos_at(@santa_pat[:id], t, @santa_dir)
      sx = pos[0]
      sy = pos[1]
      if sx >= 28.0 && sx <= 292.0 && sy >= apex_y - 4.0
        rise = (gy - 8.0) - sy
        rise = 0.0 if rise < 0.0
        disc = vy0 * vy0 - 2.0 * g * rise
        dt_jump = disc > 0.0 ? ((-vy0 - sqrt(disc)) / g) : (-vy0 / g)
        jump_f = @frame + (f - cur_f) - dt_jump.round
        walk_time = ((sx - @px).abs / $cfg[:move_speed])
        avail_time = (jump_f - @frame).to_f
        if avail_time >= walk_time - 6.0 && avail_time >= 0.0
          margin = (sy - apex_y)
          if margin > best_margin
            best_margin = margin
            best_x = sx
            best_jump_f = jump_f
          end
        end
      end
      f += 2
    end

    # Add human imperfection
    err_x = (rand() - 0.5) * $cfg[:bot_santa_aim_err]
    err_f = rand(-3..3)
    if will_miss
      err_f = (rand(2) == 0 ? -1 : 1) * (8 + rand(7))
    end
    [ (best_x + err_x).clamp(24.0, 296.0), best_jump_f + err_f ]
  end

  def update
    @frame += 1

    # Demo corner tap to return to title
    if @is_demo && (btnp(:mouse_l) || btnp(2))
      sfx(:ui_ok, -1, 0.7)
      run TitleScene.new
      return
    end

    @fx.update

    # Hitstop freezes simulation while keeping shake/particles crisp
    if @fx.hitstop > 0
      return
    end

    if @state == :caught_pause
      update_caught_pause
      return
    elsif @state == :dead
      update_dead
      return
    end

    @survived_frames += 1
    @bot.update(self)

    # Update blizzard wind & gusts
    @gust_power = (sin(@frame * 0.0055) + 1.0) * 0.5 # 0..1 wave
    @wind = sin(@frame * 0.0038) * (0.65 + @gust_power * 0.85)
    @sky.update(@wind)

    update_player
    update_snow
    update_foods
    update_parasols
    update_santa

    # Ambient cold drain (gentle even with parasol, so food remains essential)
    unless $cfg[:god]
      @hp -= $cfg[:cold_drain]
    end

    # Score grows with survival, food, sightings, and progressive Santa catch bonuses
    @score = (@survived_frames / 6) + @foods_eaten * 150 + @santa_spawn_count * 250 + @santa_bonus

    # Check death
    if @hp <= 0.0 && !$cfg[:god]
      @hp = 0.0
      @state = :dead
      @result_t = 0
      sfx(:dead, -1, 0.9)
      stop_music
      @fx.add_shake(14, 4)
      @fx.add_flash(10, 12)
      @fx.spawn_burst(@px, @py - 8, 18, [7, 12, 6], 0.8, 2.5, 20, 36, 0.04)
      save_run_records
      trace_event(:dead, {
        frame: @frame,
        survived: @survived_frames,
        santa_spawns: @santa_spawn_count,
        santa_caught: @santa_caught,
        medal: medal_for_catches(@santa_caught).to_s,
        foods: @foods_eaten,
        parasols: @parasols_got
      })
    end

    @miss_banner_t -= 1 if @miss_banner_t > 0
    @medal_banner_t -= 1 if @medal_banner_t > 0

    trace({
      frame: @frame,
      px: @px.to_i,
      py: @py.to_i,
      hp: @hp.round(1),
      lag: @lag_timer,
      caught: @santa_caught,
      parasol: @parasol_t,
      santa: @santa_state.to_s
    })
  end

  def update_player
    @inv_snow_t -= 1 if @inv_snow_t > 0
    @warm_glow_t -= 1 if @warm_glow_t > 0
    @parasol_t -= 1 if @parasol_t > 0

    # Input reading
    move_l = @bot.down?(:left)
    move_r = @bot.down?(:right)
    jump_p = @bot.pressed?(1)

    # Pre-input buffer (only accepted near end of landing lag or on ground)
    if jump_p && (@on_ground && @lag_timer <= $cfg[:jump_buf_max])
      @jump_buf = $cfg[:jump_buf_max]
    end
    @jump_buf -= 1 if @jump_buf > 0

    if @lag_timer > 0
      @lag_timer -= 1
      @lag_frames += 1
    else
      spd = @on_ground ? $cfg[:move_speed] : $cfg[:air_move_speed]
      moved = false
      if move_l && !move_r
        @px -= spd
        @facing = -1
        moved = true
      elsif move_r && !move_l
        @px += spd
        @facing = 1
        moved = true
      end
      @px = @px.clamp(12.0, $cfg[:w] - 12.0)

      if moved && @on_ground
        @walk_t += 1
        if @walk_t % 10 == 0
          render_to(@decal_surf) do
            rectfill(@px.to_i - 2, $cfg[:ground_y] + 1, 4, 2, 13, 0.35)
          end
        end
      end

      # Execute jump
      if @on_ground && @jump_buf > 0
        @jump_buf = 0
        @on_ground = false
        @vy = $cfg[:jump_vy].to_f
        @jump_count += 1
        sfx(:jump, -1, 0.85)
        @fx.spawn_snow_splash(@px, $cfg[:ground_y], 8)
        trace_event(:jump, { px: @px.to_i, santa: @santa_state.to_s })
      end
    end

    # Vertical physics
    unless @on_ground
      @vy += $cfg[:gravity]
      @py += @vy
      if @py >= $cfg[:ground_y].to_f
        @py = $cfg[:ground_y].to_f
        @vy = 0.0
        @on_ground = true
        @lag_timer = $cfg[:landing_lag]
        sfx(:land_thud, -1, 0.85)
        @fx.add_shake(5, 2)
        @fx.spawn_snow_splash(@px, $cfg[:ground_y], 12)
        render_to(@decal_surf) do
          ovalfill(@px.to_i, $cfg[:ground_y] + 2, 7, 2, 13, 0.55)
        end
      end
    end
  end

  def update_snow
    # Base blizzard snow + dense small-damage fine snow from 2nd Santa onward
    extra_std = @santa_caught * 4
    extra_std = 16 if extra_std > 16
    std_target = $cfg[:snow_target_base] + extra_std + (@gust_power * $cfg[:snow_gust_extra]).to_i

    fine_target = @santa_caught * $cfg[:fine_snow_per_catch]
    fine_target = $cfg[:fine_snow_max] if fine_target > $cfg[:fine_snow_max]

    std_cnt = 0
    fine_cnt = 0
    @flakes.each do |fl|
      if fl[:fine]
        fine_cnt += 1
      else
        std_cnt += 1
      end
    end

    if std_cnt < std_target
      spawn_n = std_target - std_cnt
      spawn_n = 3 if spawn_n > 3
      spawn_n.times { @flakes << make_flake(-4.0 - rand(12).to_f, false) }
    end

    if fine_cnt < fine_target
      spawn_f = fine_target - fine_cnt
      spawn_f = 4 if spawn_f > 4
      spawn_f.times { @flakes << make_flake(-4.0 - rand(14).to_f, true) }
    end

    pr = $cfg[:player_r]
    pcx = @px
    pcy = @py - 8.0
    gy = $cfg[:ground_y].to_f
    shield_on = (@parasol_t > 0)

    kept = []
    @flakes.each do |fl|
      wind_mul = fl[:fine] ? 1.35 : 1.0
      fl[:x] += fl[:vx] + @wind * wind_mul + sin((@frame + fl[:phase]) * 0.08) * 0.25
      fl[:y] += fl[:vy]
      fl[:x] -= 340.0 if fl[:x] > 330.0
      fl[:x] += 340.0 if fl[:x] < -10.0

      hit = false
      if shield_on
        # Parasol dome overhead blocks all snow (standard & fine) completely!
        sdx = fl[:x] - pcx
        sdy = fl[:y] - (pcy - 9.0)
        bdx = fl[:x] - pcx
        bdy = fl[:y] - pcy
        if (sdx * sdx + sdy * sdy <= 18.0 * 18.0) || (bdx * bdx + bdy * bdy <= (pr + fl[:r]) * (pr + fl[:r]))
          hit = true
          @snow_blocked += 1
          @fx.spawn_burst(fl[:x], fl[:y], 2, [7, 14, 12], 0.7, 1.8, 6, 12, 0.05) if (@snow_blocked % 3 == 0)
        end
      else
        dx = fl[:x] - pcx
        dy = fl[:y] - pcy
        hit_r = pr + fl[:r]
        if dx * dx + dy * dy <= hit_r * hit_r
          hit = true
          if @inv_snow_t <= 0 && !$cfg[:god]
            dmg = fl[:dmg] || $cfg[:snow_dmg]
            @hp -= dmg
            @hp = 0.0 if @hp < 0.0
            @snow_hits += 1
            @inv_snow_t = $cfg[:snow_hit_cd]
            sfx(:snow_hit, -1, fl[:fine] ? 0.30 : 0.45, (fl[:fine] ? 1.25 : 0.9) + rand() * 0.25)
            @fx.spawn_burst(fl[:x], fl[:y], fl[:fine] ? 2 : 4, [7, 12], 0.5, 1.4, 8, 14, 0.06)
            trace_event(:hit, { hp: @hp.round(1), fine: fl[:fine] ? 1 : 0, lag: @lag_timer > 0 })
          end
        end
      end

      kept << fl if !hit && fl[:y] < gy + 2.0
    end
    @flakes = kept
  end

  def update_foods
    @food_cd -= 1
    if @food_cd <= 0
      @food_cd = $cfg[:food_cd_min] + rand($cfg[:food_cd_max] - $cfg[:food_cd_min] + 1)
      roll = rand(100)
      if roll < 22
        kind = :chicken
        heal = $cfg[:food_heal_chicken]
        vy = 1.35
      elsif roll < 62
        kind = :cocoa
        heal = $cfg[:food_heal_cocoa]
        vy = 1.10
      else
        kind = :cookie
        heal = $cfg[:food_heal_cookie]
        vy = 1.22
      end
      fx = 36.0 + rand(248).to_f
      @foods << {
        kind: kind, heal: heal,
        x: fx, y: -12.0, vy: vy,
        ground_t: 0, phase: rand(60)
      }
    end

    gy = $cfg[:ground_y].to_f
    pcx = @px
    pcy = @py - 8.0

    kept = []
    @foods.each do |f|
      if f[:y] < gy - 7.0
        f[:y] += f[:vy]
        f[:x] += sin((@frame + f[:phase]) * 0.07) * 0.4 + @wind * 0.15
        f[:x] = f[:x].clamp(24.0, 296.0)
        if f[:y] >= gy - 7.0
          f[:y] = gy - 7.0
          f[:ground_t] = $cfg[:food_ground_life]
        end
      else
        f[:ground_t] -= 1
      end

      dx = f[:x] - pcx
      dy = f[:y] - pcy
      if dx * dx + dy * dy <= 16.0 * 16.0
        @hp += f[:heal]
        @hp = @max_hp if @hp > @max_hp
        @foods_eaten += 1
        @warm_glow_t = 24
        sfx(:food_get, -1, 0.85, 1.0 + (@foods_eaten % 5) * 0.05)
        @fx.spawn_burst(f[:x], f[:y], 10, [9, 10, 7], 0.8, 2.2, 16, 26, -0.03)
        @fx.spawn_popup(f[:x], f[:y] - 10, "+#{f[:heal].to_i}", 10, 40)
        trace_event(:food_get, { kind: f[:kind].to_s, hp: @hp.round(1) })
      elsif f[:y] < gy - 7.0 || f[:ground_t] > 0
        kept << f
      end
    end
    @foods = kept
  end

  def update_parasols
    # Rare Parasol only spawns from 2nd Santa onward (@santa_caught >= 1) with low chance
    if @santa_caught >= 1
      @parasol_cd -= 1
      if @parasol_cd <= 0
        @parasol_cd = next_parasol_cd(false)
        if @parasols.empty? && rand(100) < $cfg[:parasol_chance]
          px_drop = 40.0 + rand(240).to_f
          @parasols << {
            x: px_drop,
            y: -14.0,
            vy: $cfg[:parasol_fall_vy],
            ground_t: 0,
            phase: rand(60)
          }
          sfx(:parasol_spawn, -1, 0.85)
          @fx.spawn_popup(px_drop, 40, "RARE PARASOL!", 14, 46)
          trace_event(:parasol_spawn, { x: px_drop.to_i, caught: @santa_caught })
        end
      end
    end

    gy = $cfg[:ground_y].to_f
    pcx = @px
    pcy = @py - 8.0

    kept = []
    @parasols.each do |p|
      if p[:y] < gy - 8.0
        p[:y] += p[:vy]
        p[:x] += sin((@frame + p[:phase]) * 0.14) * 0.35
        p[:x] = p[:x].clamp(24.0, 296.0)
        if p[:y] >= gy - 8.0
          p[:y] = gy - 8.0
          p[:ground_t] = $cfg[:parasol_ground_life]
        end
      else
        p[:ground_t] -= 1
      end

      dx = p[:x] - pcx
      dy = p[:y] - pcy
      if dx * dx + dy * dy <= 18.0 * 18.0
        @parasol_t = $cfg[:parasol_dur]
        @parasols_got += 1
        sfx(:parasol_get, -1, 1.0)
        @fx.add_hitstop(4)
        @fx.add_flash(6, 14)
        @fx.spawn_burst(p[:x], p[:y], 24, [14, 7, 10, 12], 1.2, 3.4, 20, 36, -0.02)
        @fx.spawn_popup(p[:x], p[:y] - 14, "LUCKY PARASOL! 10s!", 14, 62)
        trace_event(:parasol_get, { frame: @frame, caught: @santa_caught })
      elsif p[:y] < gy - 8.0 || p[:ground_t] > 0
        kept << p
      end
    end
    @parasols = kept
  end

  def update_santa
    if @santa_state == :wait
      @santa_cd -= 1
      if @santa_cd <= 0
        @santa_state = :warn
        warn_f = $cfg[:santa_warn_frames] - @santa_caught * 4
        warn_f = $cfg[:santa_warn_min] if warn_f < $cfg[:santa_warn_min]
        @santa_warn_t = warn_f
        @santa_spawn_count += 1
        @santa_pat = choose_santa_pattern
        @santa_dur = santa_effective_dur(@santa_pat, @santa_caught)
        @santa_dir = (rand(2) == 0 ? 1 : -1)
        @santa_t = 0.0
        @santa_trail = []
        @near_miss_shown = false
        sfx(:sleigh_bells, -1, 0.95)
        @fx.spawn_popup(@santa_dir > 0 ? 52 : 268, 72, "JINGLE BELLS!", @santa_pat[:col], 42)
        trace_event(:santa_spawn, { count: @santa_spawn_count, caught: @santa_caught, pattern: @santa_pat[:id].to_s, dur: @santa_dur, dir: @santa_dir })
      end
    elsif @santa_state == :warn
      @santa_warn_t -= 1
      if @santa_warn_t == 16
        sfx(:sleigh_bells, -1, 0.75, 1.12)
      end
      if @santa_warn_t <= 0
        @santa_state = :fly
        @santa_t = 0.0
        pos = santa_pos_at(@santa_pat[:id], 0.0, @santa_dir)
        @santa_x = pos[0]
        @santa_y = pos[1]
        sfx(:santa_whoosh, -1, 0.85)
      end
    elsif @santa_state == :fly
      @santa_t += 1.0 / @santa_dur.to_f
      pos = santa_pos_at(@santa_pat[:id], @santa_t, @santa_dir)
      @santa_x = pos[0]
      @santa_y = pos[1]

      # Golden stardust trail
      @santa_trail << { x: @santa_x, y: @santa_y, life: 16 }
      kept_tr = []
      @santa_trail.each do |tr|
        tr[:life] -= 1
        kept_tr << tr if tr[:life] > 0
      end
      @santa_trail = kept_tr

      # Catch check!
      pcx = @px
      pcy = @py - 8.0
      cdx = (pcx - @santa_x).abs
      cdy = (pcy - @santa_y).abs
      if cdx <= $cfg[:santa_catch_dx] && cdy <= $cfg[:santa_catch_dy]
        prev_medal = medal_for_catches(@santa_caught)
        @santa_caught += 1
        new_medal = medal_for_catches(@santa_caught)

        @catch_pause_bonus = 5000 * @santa_caught
        @santa_bonus += @catch_pause_bonus
        @score = (@survived_frames / 6) + @foods_eaten * 150 + @santa_spawn_count * 250 + @santa_bonus
        @santa_state = :caught_fx
        @state = :caught_pause
        @catch_pause_t = 0
        @catch_pause_new_medal = (new_medal != prev_medal)
        @caught_fx_x = @santa_x
        @caught_fx_y = @santa_y

        sfx(:catch_santa, -1, 1.0)
        music(:bgm_celebrate, true, 0.62)
        @fx.add_hitstop(10)
        @fx.add_shake(12, 3)
        @fx.add_flash(10, 10)
        @fx.spawn_burst(@santa_x, @santa_y, 28, [10, 7, 8, 9, 12], 1.2, 4.2, 24, 46, 0.03)
        @fx.spawn_popup(@santa_x, @santa_y - 16, "CAUGHT ##{@santa_caught}!", 10, 64)

        if @catch_pause_new_medal
          @medal_banner_medal = new_medal
          sfx(:medal_get, -1, 0.9)
          if @santa_caught == 1
            @parasol_cd = next_parasol_cd(true)
          end
        end

        save_catch_record
        trace_event(:catch_santa, {
          frame: @frame,
          caught: @santa_caught,
          medal: new_medal.to_s,
          enc: @santa_spawn_count,
          pattern: @santa_pat[:id].to_s
        })
        return
      elsif !@on_ground && !@near_miss_shown && cdx <= 32.0 && cdy <= 26.0
        @near_miss_shown = true
        @fx.spawn_popup(@px, @py - 24, "SO CLOSE!", 10, 44)
        @fx.spawn_burst(@santa_x, @santa_y, 6, [10, 7], 0.8, 2.0, 12, 20, 0.02)
      end

      # Missed Santa -> schedule next sighting
      if @santa_t >= 1.0
        @santa_state = :wait
        @santa_cd = next_santa_cd(false)
        @miss_banner_t = 65
        sfx(:santa_miss, -1, 0.75)
        @fx.spawn_popup(160, 88, "HE GOT AWAY! HANG IN THERE!", 14, 60)
        trace_event(:santa_miss, { count: @santa_spawn_count, caught: @santa_caught, pattern: @santa_pat[:id].to_s })
      end
    end
  end

  def update_caught_pause
    @catch_pause_t += 1
    @sky.update(-0.35)
    # Festive stardust while player savors catching Santa
    if @catch_pause_t % 6 == 0
      sx = 160.0 + sin(@catch_pause_t * 0.032) * 44.0
      sy = 72.0 + sin(@catch_pause_t * 0.068) * 6.0
      @fx.spawn_burst(sx, sy + 4, 4, [10, 7, 9, 12], 0.4, 1.5, 16, 28, 0.015)
    end

    # Auto-resume for bot/demo runs; human players press button/tap to continue
    if @bot.mode != :none
      auto_wait = @is_demo ? 75 : 8
      if @catch_pause_t >= auto_wait
        resume_from_catch_pause
      end
      return
    end

    if @catch_pause_t > 24 && (btnp(1) || btnp(:mouse_l) || btnp(:enter) || btnp(:space))
      sfx(:ui_ok, -1, 0.85)
      resume_from_catch_pause
    end
  end

  def resume_from_catch_pause
    @state = :play
    @santa_state = :wait
    @santa_cd = next_santa_cd(false)
    # Restore main BGM
    music(:bgm_night, true, 0.58)
    # Reward +50 warmth visibly right after the player presses continue!
    @hp = (@hp + 50.0).clamp(0.0, @max_hp)
    @warm_glow_t = 38
    sfx(:food_get, -1, 0.95, 1.15)
    @fx.spawn_burst(@px, @py - 10, 18, [10, 9, 7, 11], 1.0, 3.0, 18, 32, -0.04)
    @fx.spawn_popup(@px, @py - 26, "WARMTH +50!", 10, 56)
    # Place player safely on ground with brief snow grace period so resume feels fair
    @py = $cfg[:ground_y].to_f
    @vy = 0.0
    @on_ground = true
    @lag_timer = 0
    @inv_snow_t = 45
    # Push nearby snowflakes upward so player isn't hit on frame 1 of resume
    @flakes.each do |fl|
      fl[:y] -= 110.0 if fl[:y] > 170.0
    end
  end

  def update_dead
    @result_t += 1
    @sky.update(@santa_caught > 0 ? -0.35 : -0.8)
    # Festive stardust from showcase Santas on result screen
    if @santa_caught > 0 && @result_t % 6 == 0
      sx = 160.0 + sin(@result_t * 0.028) * 58.0
      sy = 68.0 + sin(@result_t * 0.062) * 7.0
      @fx.spawn_burst(sx, sy + 4, 3, [10, 7, 9, 12], 0.4, 1.4, 16, 28, 0.015)
    end
    if @is_demo && @result_t > 150
      run GameScene.new(:human, true)
      return
    end
    if !@is_demo && @result_t > 30 && (btnp(1) || btnp(:mouse_l))
      sfx(:ui_ok, -1, 0.8)
      run GameScene.new(:none)
    elsif !@is_demo && btnp(2)
      sfx(:ui_ok, -1, 0.7)
      run TitleScene.new
    end
  end

  def save_catch_record
    total = save_get(:total_catches, 0).to_i + 1
    save_set(:total_catches, total)
    prev_c = save_get(:best_catches, 0).to_i
    save_set(:best_catches, @santa_caught) if @santa_caught > prev_c
    cur_rank = medal_rank(medal_for_catches(@santa_caught))
    prev_rank = save_get(:best_medal, 0).to_i
    save_set(:best_medal, cur_rank) if cur_rank > prev_rank
  end

  def save_run_records
    prev_surv = save_get(:best_surv, 0).to_i
    save_set(:best_surv, @survived_frames) if @survived_frames > prev_surv
    prev_c = save_get(:best_catches, 0).to_i
    save_set(:best_catches, @santa_caught) if @santa_caught > prev_c
    cur_rank = medal_rank(medal_for_catches(@santa_caught))
    prev_rank = save_get(:best_medal, 0).to_i
    save_set(:best_medal, cur_rank) if cur_rank > prev_rank
  end

  def draw
    @fx.apply_camera
    @sky.draw(@frame, @santa_state == :warn || @santa_state == :fly)

    # Snow footprints & landing craters decal layer
    draw_surface(@decal_surf, 0, 0)

    # Foods
    @foods.each do |f|
      next if f[:ground_t] > 0 && f[:ground_t] < 40 && (@frame / 4) % 2 == 0
      blend(:add)
      circfill(f[:x].to_i, f[:y].to_i, 11, 9, 0.22)
      blend(:normal)
      if f[:y] < $cfg[:ground_y] - 8.0
        line(f[:x].to_i - 5, f[:y].to_i - 9, f[:x].to_i - 2, f[:y].to_i - 2, 7, 1, 0.75)
        line(f[:x].to_i + 5, f[:y].to_i - 9, f[:x].to_i + 2, f[:y].to_i - 2, 7, 1, 0.75)
        ovalfill(f[:x].to_i, f[:y].to_i - 10, 7, 4, 8, 0.9)
        ovalfill(f[:x].to_i, f[:y].to_i - 11, 4, 2, 7, 0.8)
      end
      spr_name = f[:kind] == :chicken ? :food_chicken : (f[:kind] == :cocoa ? :food_cocoa : :food_cookie)
      spr(spr_name, f[:x].to_i - 8, f[:y].to_i - 8)
    end

    # Rare Parasols (fast-falling, bright pink/gold aura, rapid blink on ground)
    @parasols.each do |p|
      next if p[:ground_t] > 0 && (@frame / 2) % 2 == 0
      blend(:add)
      circfill(p[:x].to_i, p[:y].to_i, 13, 14, 0.30)
      circfill(p[:x].to_i, p[:y].to_i, 8, 7, 0.25)
      if p[:y] < $cfg[:ground_y] - 8.0
        # Speed trail showing fast descent
        line(p[:x].to_i, p[:y].to_i - 18, p[:x].to_i, p[:y].to_i - 6, 14, 2, 0.45)
      end
      blend(:normal)
      spr(:parasol, p[:x].to_i - 8, p[:y].to_i - 8)
    end

    # Santa warning telegraph (color-coded & entry-height preview) or flying sleigh
    if @santa_state == :warn
      pcol = @santa_pat[:col]
      start_pos = santa_pos_at(@santa_pat[:id], 0.08, @santa_dir)
      entry_y = start_pos[1].clamp(46.0, 176.0).to_i
      edge_x = @santa_dir > 0 ? 18 : 302
      pulse = 0.55 + sin(@frame * 0.4) * 0.35
      blend(:add)
      circfill(edge_x, entry_y, 18, pcol, pulse * 0.48)
      circfill(edge_x, entry_y, 9, 7, pulse * 0.65)
      # Subtle 4-dot trajectory preview along the first ~30% of the path
      4.times do |di|
        dt = 0.08 + di * 0.07
        dp = santa_pos_at(@santa_pat[:id], dt, @santa_dir)
        da = (0.55 - di * 0.11) * pulse
        circfill(dp[0].to_i, dp[1].to_i, 2, pcol, da)
      end
      blend(:normal)
      arrow = @santa_dir > 0 ? "#{@santa_pat[:label]} >>" : "<< #{@santa_pat[:label]}"
      ax = @santa_dir > 0 ? 10 : 310
      align = @santa_dir > 0 ? :left : :right
      print_text(arrow, ax, entry_y - 14, pcol, 8, 1.0, align, 0)
    elsif @santa_state == :fly
      pcol = @santa_pat[:col]
      blend(:add)
      @santa_trail.each do |tr|
        a = (tr[:life].to_f / 16.0) * 0.70
        circfill(tr[:x].to_i, tr[:y].to_i + 2, 3, pcol, a)
        pset(tr[:x].to_i + rand(-4..4), tr[:y].to_i + rand(-4..4), 7, a)
      end
      circfill(@santa_x.to_i, @santa_y.to_i, 15, pcol, 0.22)
      blend(:normal)
      spr(spr_id(:santa_sleigh, (@frame / 4) % 2), @santa_x.to_i - 16, @santa_y.to_i - 8, @santa_dir < 0)
    end

    # Player (hidden on ground during catch celebration or victorious result showcase)
    hide_ground_hero = (@state == :caught_pause) || (@state == :dead && @santa_caught > 0)
    unless hide_ground_hero
      draw_player
    end

    # Hazard blizzard snowflakes (cleared during catch celebration / caught result showcase)
    unless hide_ground_hero
      @flakes.each do |fl|
        fx = fl[:x].to_i
        fy = fl[:y].to_i
        if fl[:fine]
          # Dense small-damage fine snow (crisp 1-2px sleet streaks)
          pset(fx - 1, fy - 1, 12, 0.45)
          rectfill(fx, fy, 2, 1, 7, 0.85)
        elsif fl[:r] >= 3
          circfill(fx, fy, 3, 12, 0.45)
          circfill(fx, fy, 2, 7, 0.95)
        else
          circfill(fx, fy, 2, 12, 0.35)
          rectfill(fx - 1, fy - 1, 2, 2, 7, 0.92)
        end
      end
    end

    @fx.draw_particles
    @fx.draw_popups

    # Reset camera before HUD & overlays!
    camera(0, 0)
    @fx.draw_flash
    draw_hud
    draw_caught_pause_overlay if @state == :caught_pause
    draw_result_overlay if @state == :dead
  end

  def draw_player
    sh_w = @on_ground ? 7 : (7.0 * (1.0 - (($cfg[:ground_y] - @py) / 220.0))).clamp(2.0, 7.0).to_i
    ovalfill(@px.to_i, $cfg[:ground_y] + 1, sh_w, 2, 1, 0.45)

    # Warmth heal glow
    if @warm_glow_t > 0
      blend(:add)
      circfill(@px.to_i, @py.to_i - 8, 13, 9, (@warm_glow_t / 24.0) * 0.45)
      blend(:normal)
    end

    flip = (@facing < 0)
    if @state == :dead
      spr(:player_lag, @px.to_i - 8, @py.to_i - 12, flip)
      return
    end

    if !@on_ground
      sy = @vy < 0 ? 1.12 : 0.96
      sx = @vy < 0 ? 0.92 : 1.06
      spr_ext(:player_jump, @px.to_i - 8, @py.to_i - 16, 0, sx, sy, flip)
    elsif @lag_timer > 0
      shiver = ((@frame / 3) % 2 == 0) ? -1 : 1
      spr(:player_lag, @px.to_i - 8 + shiver, @py.to_i - 13, flip)
      ovalfill(@px.to_i, $cfg[:ground_y], 8, 3, 7, 0.95)
      bw = 20
      ratio = @lag_timer.to_f / $cfg[:landing_lag].to_f
      rectfill(@px.to_i - 10, @py.to_i - 22, bw, 3, 1)
      rectfill(@px.to_i - 10, @py.to_i - 22, (bw * ratio).to_i, 3, 12)
    else
      if @inv_snow_t > 0 && (@inv_snow_t % 2 == 0)
        pal(7, 12)
      end
      sp = (@walk_t > 0 && (@bot.down?(:left) || @bot.down?(:right))) ? spr_id(:player_walk, (@walk_t / 6) % 2) : spr_id(:player_idle, (@frame / 22) % 2)
      spr(sp, @px.to_i - 8, @py.to_i - 16, flip)
      pal()
    end

    # Active Parasol overhead shield
    if @parasol_t > 0
      blink_ok = (@parasol_t > 90) || ((@frame / 4) % 2 == 0)
      if blink_ok
        blend(:add)
        circfill(@px.to_i, @py.to_i - 17, 15, 14, 0.18)
        blend(:normal)
        spr(:parasol, @px.to_i - 8, @py.to_i - 29)
      end
    end
  end

  def draw_medal_banner
    m = @medal_banner_medal
    col = medal_color(m)
    mspr = medal_spr(m)
    rectfill(44, 34, 232, 34, 1, 0.88)
    rect(44, 34, 232, 34, col, 2)
    spr(mspr, 54, 43) if mspr
    print_text("#{medal_label(m)} GET!", 166, 40, col, 8, 1.0, :center, 0)
    if @santa_caught == 1
      print_text("NEXT: HARDER SANTA & RARE PARASOL!", 166, 53, 14, 8, 1.0, :center, 0)
    else
      print_text("ENDLESS HUNT CONTINUES!", 166, 53, 7, 8, 1.0, :center, 0)
    end
  end

  def draw_hud
    # Top translucent HUD bar
    rectfill(0, 0, $cfg[:w], 26, 0, 0.62)
    line(0, 26, $cfg[:w], 26, 12, 1, 0.45)

    # Warmth / HP bar
    print_text("WARMTH", 6, 4, 10, 8, 1.0, :left, 0)
    bar_x = 6
    bar_y = 14
    bar_w = 100
    rectfill(bar_x, bar_y, bar_w, 8, 1)
    ratio = (@hp / @max_hp).clamp(0.0, 1.0)
    hp_col = ratio > 0.5 ? 9 : (ratio > 0.25 ? 10 : ((@frame % 20) < 14 ? 8 : 2))
    rectfill(bar_x + 1, bar_y + 1, ((bar_w - 2) * ratio).to_i, 6, hp_col)
    rect(bar_x, bar_y, bar_w, 8, 7, 1, 0.75)
    print_text("#{@hp.ceil}", bar_x + bar_w + 4, 14, 7, 8, 1.0, :left, 0)

    # Survival Time & Caught Count + Medal icon
    print_text("TIME #{fmt_time(@survived_frames)}", 138, 4, 7, 8, 1.0, :left, 0)
    cur_medal = medal_for_catches(@santa_caught)
    mspr = medal_spr(cur_medal)
    if mspr
      spr(mspr, 136, 11, false, nil, 0, 0.75, 0.75)
      print_text("CAUGHT #{@santa_caught}", 150, 15, medal_color(cur_medal), 8, 1.0, :left, 0)
    else
      print_text("CAUGHT #{@santa_caught}", 138, 15, 12, 8, 1.0, :left, 0)
    end

    # Top-right: Parasol Shield bar / Demo / Blizzard indicator
    if @parasol_t > 0
      print_text("SHIELD", 314, 4, 14, 8, 1.0, :right, 0)
      sb_w = 64
      sb_x = 250
      s_rat = (@parasol_t.to_f / $cfg[:parasol_dur].to_f).clamp(0.0, 1.0)
      rectfill(sb_x, 14, sb_w, 7, 1)
      rectfill(sb_x + 1, 15, ((sb_w - 2) * s_rat).to_i, 5, 14)
      rect(sb_x, 14, sb_w, 7, 7, 1, 0.75)
    elsif @is_demo
      rectfill(244, 4, 70, 18, 2, 0.85)
      rect(244, 4, 70, 18, 10, 1)
      print_text("AUTO DEMO", 279, 9, 10, 8, 1.0, :center, 0)
    elsif @gust_power > 0.72
      print_text("BLIZZARD!", 314, 9, 12, 8, 1.0, :right, 0)
    else
      print_text("TARGET ##{@santa_caught + 1}", 314, 9, 6, 8, 1.0, :right, 0)
    end

    # Bottom bar hint
    if @state == :caught_pause
      print_text("YOU CAUGHT SANTA! PRESS Z TO CONTINUE", 160, 306, 10, 8, 0.95, :center, 1)
    elsif @state == :dead
      if @santa_caught > 0
        print_text("MERRY CHRISTMAS!", 160, 306, 10, 8, 0.95, :center, 1)
      else
        print_text("STAY WARM AND CATCH SANTA!", 160, 306, 12, 8, 0.9, :center, 1)
      end
    elsif @is_demo
      print_text("TAP SCREEN TO EXIT DEMO", 160, 306, 7, 8, 0.85, :center, 1)
    elsif @parasol_t > 0
      print_text("PARASOL ACTIVE! GRAB FOOD TO HEAL!", 160, 306, 14, 8, 0.95, :center, 1)
    elsif @lag_timer > 0
      print_text("STUCK IN SNOW...", 160, 306, 12, 8, 0.95, :center, 1)
    else
      print_text("EAT FOOD TO SURVIVE  -  JUMP FOR SANTA!", 160, 306, 6, 8, 0.85, :center, 1)
    end
  end

  def draw_caught_pause_overlay
    medal = medal_for_catches(@santa_caught)
    mcol = medal_color(medal)
    mspr = medal_spr(medal)

    # Open Upper Sky Celebration: Player riding caught Santa Sleigh (1.5x scale!)
    sx = 160.0 + sin(@catch_pause_t * 0.032) * 44.0
    sy = 72.0 + sin(@catch_pause_t * 0.068) * 6.0
    flip_s = cos(@catch_pause_t * 0.032) < 0.0
    s_frame = (@frame / 5) % 2

    blend(:add)
    circfill(sx.to_i, sy.to_i, 32, 10, 0.32)
    circfill(sx.to_i, sy.to_i, 19, 7, 0.25)
    blend(:normal)
    spr_ext(spr_id(:santa_sleigh, s_frame), sx.to_i - 24, sy.to_i - 12, 0, 1.5, 1.5, flip_s)
    px_off = flip_s ? 2 : -18
    spr_ext(:player_jump, sx.to_i + px_off, sy.to_i - 22, 0, 1.25, 1.25, flip_s)

    # Compact celebration panel below the sky showcase
    rectfill(20, 118, 280, 148, 1, 0.88)
    rect(20, 118, 280, 148, mcol, 2)

    print_text("SANTA CAUGHT!", 160, 128, 10, 16, 1.0, :center, 0)
    print_text("CAUGHT ##{@santa_caught}   BONUS +#{@catch_pause_bonus}", 160, 152, 7, 8, 1.0, :center, 0)

    if mspr
      spr(mspr, 74, 168)
      mlabel = @catch_pause_new_medal ? "#{medal_label(medal)} GET!" : "#{medal_label(medal)}"
      print_text(mlabel, 174, 172, mcol, 8, 1.0, :center, 0)
    end

    if @santa_caught == 1
      print_text("NEXT: THICKER SNOW & RARE PARASOL!", 160, 194, 14, 8, 1.0, :center, 0)
    else
      print_text("NEXT SANTA WILL BE EVEN FASTER!", 160, 194, 12, 8, 1.0, :center, 0)
    end

    if @catch_pause_t > 24 || @bot.mode != :none
      pcol = (@frame % 36) < 26 ? 10 : 7
      print_text("PRESS Z / TAP TO CONTINUE", 160, 224, pcol, 8, 1.0, :center, 0)
      print_text("(WARMTH +50 ON RESUME!)", 160, 238, 11, 8, 0.95, :center, 0)
    end
  end

  def draw_result_overlay
    medal = medal_for_catches(@santa_caught)
    mcol = medal_color(medal)
    mspr = medal_spr(medal)

    if @santa_caught > 0
      # --- Open Upper Sky Showcase: Caught Santa(s) + Riding Player clearly visible! ---
      lead_x = 160.0 + sin(@result_t * 0.028) * 58.0
      lead_y = 68.0 + sin(@result_t * 0.062) * 7.0
      dir_right = cos(@result_t * 0.028) >= 0.0
      flip_s = !dir_right
      s_frame = (@frame / 5) % 2

      # Trailing caught Santas if 2+ caught (up to 4 extra sleighs in spaced formation)
      extra = @santa_caught - 1
      extra = 4 if extra > 4
      extra.times do |idx|
        k = idx + 1
        lag_t = @result_t - k * 24
        tx = 160.0 + sin(lag_t * 0.028) * 76.0
        ty = 66.0 + sin(lag_t * 0.062 + k * 1.1) * 10.0 + (k % 2 == 0 ? -12.0 : 12.0)
        t_flip = cos(lag_t * 0.028) < 0.0
        blend(:add)
        circfill(tx.to_i, ty.to_i, 15, 10, 0.20)
        blend(:normal)
        spr(spr_id(:santa_sleigh, (@frame / 6 + k) % 2), tx.to_i - 16, ty.to_i - 8, t_flip)
      end

      # Lead Santa Sleigh + Player riding proudly on top (1.5x scale for clear visibility!)
      blend(:add)
      circfill(lead_x.to_i, lead_y.to_i, 30, 10, 0.28)
      circfill(lead_x.to_i, lead_y.to_i, 18, 7, 0.22)
      blend(:normal)
      # 32x16 at 1.5x = 48x24
      spr_ext(spr_id(:santa_sleigh, s_frame), lead_x.to_i - 24, lead_y.to_i - 12, 0, 1.5, 1.5, flip_s)
      # Player cheering on the sleigh (16x16 at 1.25x = 20x20)
      px_off = flip_s ? 2 : -18
      spr_ext(:player_jump, lead_x.to_i + px_off, lead_y.to_i - 22, 0, 1.25, 1.25, flip_s)

      # --- Compact Lower Result Panel (y = 116..274) so upper Santa sky stays unobstructed ---
      rectfill(20, 116, 280, 158, 1, 0.88)
      rect(20, 116, 280, 158, mcol, 2)

      title = @santa_caught >= 3 ? "SANTA MASTER!" : "SANTA CAUGHT!"
      print_text(title, 160, 124, mcol, 16, 1.0, :center, 0)

      if mspr
        spr(mspr, 86, 146)
        print_text(medal_label(medal), 174, 150, mcol, 8, 1.0, :center, 0)
      end

      print_text("SANTAS CAUGHT: #{@santa_caught}   SCORE: #{@score}", 160, 170, 10, 8, 1.0, :center, 0)
      print_text("SURVIVED: #{fmt_time(@survived_frames)}   SEEN: #{@santa_spawn_count}", 160, 186, 7, 8, 1.0, :center, 0)
      print_text("FOODS: #{@foods_eaten}   PARASOLS: #{@parasols_got}", 160, 202, 12, 8, 1.0, :center, 0)
      print_text("1:BRONZE   2:SILVER   3+:GOLD", 160, 222, 6, 8, 0.9, :center, 0)

      prompt_col = (@frame % 40) < 30 ? 7 : 6
      print_text("Z / TAP: RETRY    X: TITLE", 160, 250, prompt_col, 8, 1.0, :center, 0)
    else
      # 0 catches: Frozen screen (keeps ground player visible below)
      rectfill(24, 72, 272, 166, 1, 0.90)
      rect(24, 72, 272, 166, 12, 2)
      print_text("FROZEN...", 160, 84, 12, 16, 1.0, :center, 0)
      print_text("NO MEDAL (CATCH 1+ FOR MEDAL)", 160, 110, 6, 8, 1.0, :center, 0)
      print_text("SURVIVED: #{fmt_time(@survived_frames)}", 160, 130, 7, 8, 1.0, :center, 0)
      print_text("SEEN: #{@santa_spawn_count}   FOODS: #{@foods_eaten}", 160, 146, 12, 8, 1.0, :center, 0)
      print_text("SCORE: #{@score}", 160, 164, 10, 8, 1.0, :center, 0)
      print_text("1:BRONZE   2:SILVER   3+:GOLD", 160, 184, 6, 8, 0.9, :center, 0)

      prompt_col = (@frame % 40) < 30 ? 7 : 6
      print_text("Z / TAP: RETRY    X: TITLE", 160, 214, prompt_col, 8, 1.0, :center, 0)
    end
  end
end

# ==============================================================================
# Verification Hooks (Phase 7 Standard: 1-arg scene)
# ==============================================================================
def uk_verify_once(scene)
  # 1. Config invariants
  raise "landing_lag must be >= 30 to prevent jump spam" if $cfg[:landing_lag] < 30
  raise "max_hp must be > 0" if $cfg[:max_hp] <= 0
  raise "snow_dmg must be > 0" if $cfg[:snow_dmg] <= 0
  raise "parasol_fall_vy must be faster than food" if $cfg[:parasol_fall_vy] <= 2.0
  raise "parasol_ground_life must be shorter than food" if $cfg[:parasol_ground_life] >= $cfg[:food_ground_life]

  # 2. Verify all Santa trajectory patterns are physically catchable across endless tiers
  apex_y = player_jump_apex_y
  reach_top = apex_y - $cfg[:santa_catch_dy]
  $santa_patterns.each do |pat|
    [0, 1, 2, 3, 4].each do |tier|
      dur = santa_effective_dur(pat, tier)
      [1, -1].each do |dir|
        catchable_frames = 0
        dur.times do |f|
          t = f.to_f / dur.to_f
          pos = santa_pos_at(pat[:id], t, dir)
          sx = pos[0]
          sy = pos[1]
          if sx >= 28.0 && sx <= 292.0 && sy >= reach_top && sy <= $cfg[:ground_y] - 12.0
            catchable_frames += 1
          end
        end
        raise "Santa pattern #{pat[:id]} (tier=#{tier}, dir=#{dir}) unreachable! catchable=#{catchable_frames}" if catchable_frames < 6
      end
    end
  end
  true
end

def uk_verify(scene)
  if scene.is_a?(GameScene)
    raise "HP out of range: #{scene.hp}" if scene.hp < -0.01 || scene.hp > scene.max_hp + 0.01
    raise "Player X out of screen: #{scene.px}" if scene.px < 0.0 || scene.px > $cfg[:w].to_f
    raise "Player Y below ground: #{scene.py}" if scene.py > $cfg[:ground_y].to_f + 1.0
    raise "No snow spawned after 60F" if scene.frame > 60 && scene.snow_spawned == 0
    raise "Parasol appeared before 2nd Santa!" if scene.santa_caught == 0 && scene.parasols_got > 0
  end
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  {
    score: scene.score,
    survived_frames: scene.survived_frames,
    snow_hits: scene.snow_hits,
    foods_eaten: scene.foods_eaten,
    santa_spawns: scene.santa_spawn_count,
    santa_caught: scene.santa_caught,
    medal_rank: medal_rank(medal_for_catches(scene.santa_caught)),
    parasols_got: scene.parasols_got,
    snow_blocked: scene.snow_blocked,
    jump_count: scene.jump_count,
    lag_frames: scene.lag_frames
  }
end

# Entry point
if $cfg[:scene] == :play
  run GameScene.new($cfg[:bot], false)
elsif $cfg[:scene] == :caught
  run GameScene.new($cfg[:bot], false, true)
else
  run TitleScene.new
end

__END__

@BG :christmas_night assets/search_santa_bg.jpg

# ==============================================================================
# Custom Palettes (@PALETTE 1: Hero Winter Coat, @PALETTE 2: Santa & Sleigh)
# ==============================================================================
@PALETTE 1
1: #161B33
2: #8E1B3A
8: #E62E4D
9: #FF8C32
A: #FFE169
C: #3B8EEA
6: #9BD4FF
7: #FFF8F0
F: #FFD4B8
4: #6B3E26

@PALETTE 2
1: #181428
2: #9B1228
3: #1D7A3F
8: #F0283C
9: #F2A638
A: #FFE85A
B: #3BC466
4: #7A4426
5: #4A2616
F: #FFD2B4
6: #D4DCE8
7: #FFFFFF
C: #58C8FF

# ==============================================================================
# Sprites (@SPRITE)
# ==============================================================================
@SPRITE :player_idle 16x16 pal:1
.....111111.....
....18888881....
...1887888881...
...1777777771...
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
...1128888211...
..1CC888888CC1..
..1CC1CCCC1CC1..
..1F1CCCCCC1F1..
...11CCCCCC11...
....14411441....
....14411441....
....111..111....
................
---
................
.....111111.....
....18888881....
...1887888881...
...1777777771...
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
...1128888211...
..1CC888888CC1..
..1CC1CCCC1CC1..
..1F1CCCCCC1F1..
...11CCCCCC11...
....14411441....
....111..111....
................

@SPRITE :player_walk 16x16 pal:1
.....111111.....
....18888881....
...1887888881...
...1777777771...
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
..1112888821....
.1881CCCCCC11...
..111CCCCCC1F1..
....1CCCCCC11...
...1441..1441...
..1441....1441..
..111......111..
................
................
---
.....111111.....
....18888881....
...1887888881...
...1777777771...
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
...1128888211...
..1F1CCCCCC1881.
...11CCCCCC111..
....1CCCCCC1....
....14411441....
....144..441....
....111..111....
................
................

@SPRITE :player_jump 16x16 pal:1
.....111111.....
....18888881....
..118878888811..
.1F1777777771F1.
..111FFFFFF111..
...1FF1FF1FF1...
....1FFFFFF1....
..18828888211...
.1881CCCCCC1....
..111CCCCCC1....
....1CCCCCC1....
...1441..1441...
...111....111...
................
................
................

@SPRITE :player_lag 16x16 pal:1
................
................
................
.....111111.....
....18888881....
...1887888881...
...1777777771...
...11FFFFFF11...
...1F1FFFF1F1...
....1FFFFFF1....
..111288882111..
.1F1CCCCCCCC1F1.
..11CCCCCCCC11..
..177667766771..
.17777777777771.
..111111111111..

@SPRITE :santa_sleigh 32x16 pal:2
..........1111..................
.........171881..........11.11..
.........1188881.........19191..
....111...1777771.........141...
...1B3B1..11FFFF1........14441..
..1BBB331.1FF1F11.......1441481.
..1BA3331..177771......14444441.
..1333331.18776781.11114444441..
.1111111111888888199991444441...
19AAAAAAAAAAAAAAA91....144441...
.14445555555555441....141..141..
..155554444445551....141....141.
...1111111111111.....11......11.
.....191....191.................
.111999999999999911.............
1AA99999999999999AA1............
---
..........1111..................
.........171881.........11.11...
.........1188881........19191...
....111...1777771........141....
...1B3B1..11FFFF1.......14441...
..1BBB331.1FF1F11......1441481..
..1BA3331..177771......14444441.
..1333331.18776781.11114444441..
.1111111111888888199991444441...
19AAAAAAAAAAAAAAA91....144441...
.14445555555555441.....141141...
..155554444445551......141141...
...1111111111111.......11..11...
.....191....191.................
.111999999999999911.............
1AA99999999999999AA1............

@SPRITE :food_cocoa 16x16
......7..7......
.....7....7.....
......7..7......
................
...000000000....
..044444444400..
..0887888888080.
..08878888880.0.
..0888888888080.
..088888888800..
..08888888880...
..02888888820...
...022222220....
....0000000.....
................
................

@SPRITE :food_cookie 16x16
.....000000.....
....09999990....
...0990990990...
...0999779990...
....09999990....
..000998899000..
.09999999999990.
..00099BB99000..
....09999990....
....09988990....
...0999009990...
...0990..0990...
...000....000...
................
................
................

@SPRITE :food_chicken 16x16
................
................
.....000000.....
...0099999900...
..099AA9999990..
.099A7A9999940..
.09999999994400.
.099999999440770
.049999994407770
..0449944400070.
...0044400..00..
.....000........
................
................
................
................

@SPRITE :parasol 16x16
.......00.......
.....00EE00.....
...00E7EE7E00...
..0EE77EE77EE0..
.0EEE77EE77EEE0.
0888E77EE77E8880
0888877887788880
0000000000000000
.......07.......
.......07.......
.......07.......
.......04.......
.......04.......
.....0004.......
.....0440.......
......00........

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
# Sound Effects (@SFX) & 4ch Nordic Waltz Music (@MUSIC)
# ==============================================================================
@SFX :ui_ok
wave:triangle freq:523->784 dur:0.09 env:decay vol:0.7

@SFX :jump
wave:pulse12 freq:240->620 dur:0.14 env:decay vol:0.75

@SFX :land_thud
wave:noise freq:190->70 dur:0.16 env:punch vol:0.65

@SFX :snow_hit
wave:noise freq:950->420 dur:0.06 env:decay vol:0.4

@SFX :food_get
wave=triangle speed=2 c5 e5 g5 c6:fade

@SFX :sleigh_bells
wave=pulse12 speed=2 e6:fade r g6:fade r b6:fade e6:fade g6:fade b6:fade

@SFX :santa_whoosh
wave:noise freq:320->1100->260 dur:0.28 env:attack vol:0.55

@SFX :santa_miss
wave=triangle speed=3 g5 e5 d5 c5:fade

@SFX :catch_santa
wave=pulse12 speed=2 e5 e5 e5 r e5 e5 e5 r e5 g5 c5 d5 e5:fade

@SFX :parasol_spawn
wave=sine speed=2 b5 d6 g6:fade

@SFX :parasol_get
wave=triangle speed=2 g5 b5 d6 g6:fade

@SFX :medal_get
wave=pulse12 speed=2 c5 e5 g5 c6 r g5 c6:fade

@SFX :dead
wave=sine speed=4 a4 g4 f4 d4 c4:fade

# Cheerful Christmas Jingle Bells BGM (from 76_catch_santa.rb)
@MUSIC :bgm_night
ch0: wave=pulse speed=8 e5 e5 e5 r e5 e5 e5 r e5 g5 c5 d5 e5 r r r f5 f5 f5 f5 f5 e5 e5 e5 e5 d5 d5 e5 d5 r g5 r
ch1: wave=triangle speed=8 c3 r g2 r c3 r g2 r c3 r g2 r c3 r g2 r f2 r c3 r c3 r g2 r d3 r g2 r g2 r g2 r
ch2: wave=noise speed=8 c5 r r c5 r r c5 r c5 r r c5 r r c5 r c5 r r c5 r r c5 r c5 r r c5 c5 r c5 r

# Joyful Santa-Caught Celebration BGM (We Wish You a Merry Christmas style, 3ch exact 48 steps)
@MUSIC :bgm_celebrate
ch0: wave=pulse12 speed=8 c5 r f5 r f5 g5 f5 e5 d5 r d5 r d5 r g5 r g5 a5 g5 f5 e5 r c5 r c5 r a5 r a5 b5 a5 g5 f5 r d5 r c5 c5 d5 r g5 r e5 r f5 r r r
ch1: wave=triangle speed=8 r r f3 r a3 r c4 r b3 r g3 r b3 r g3 r b3 r d4 r c4 r g3 r c4 r f3 r a3 r c4 r d4 r b3 r c4 r g3 r c4 r g3 r f3 r a3 r
ch2: wave=sine speed=8 r r c6 r r r a5 r r r b5 r r r d6 r r r b5 r r r c6 r r r c6 r r r a5 r r r f5 r r r g5 r r r b5 r c6 r r r
