# ==============================================================================
# 79. SEARCH FOR SANTA
# ------------------------------------------------------------------------------
# 吹雪の夜空を食べ物で耐え抜き、一瞬だけ高速飛来するサンタクロースをジャンプで
# 捕まえる我慢＆一撃捕獲アクション
# 320x320 正方形（上空の見晴らし＆スマホ縦最適） / 1ファイル完結 / クラスベースシーン
# 4ch 北欧ワルツBGM / タップ [PLAY]・[AUTO DEMO] 対応 / uk browser --pad 対応
#
# 【操作方法】
#   ← / →           : 左右移動（雪の濃い筋を避け、食べ物を拾い、サンタへ位置取り）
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
  santa_scale: arg(:santa_scale, 1.0), # 1.0 = normal (~35-55s), <1.0 = faster for debug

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
  cold_drain: 0.018,                  # Gentle ambient chill per frame
  snow_dmg: 3.4,                      # Damage per blizzard snowflake hit
  snow_hit_cd: 6,                     # Brief i-frame between flake hits
  snow_target_base: 48,               # Base active hazard snowflakes
  snow_gust_extra: 20,                # Extra flakes during blizzard gusts
  snow_speed_min: 1.40,
  snow_speed_max: 2.45,

  # Warm Food (Survival Drops)
  food_cd_min: 205,
  food_cd_max: 325,
  food_ground_life: 145,              # Frames food stays on snow before burying
  food_heal_cocoa: 16.0,
  food_heal_cookie: 12.0,
  food_heal_chicken: 24.0,

  # Santa Sleigh Spawning & Catching
  santa_first_min: 1200,              # ~20s-30s for 1st sighting (tension builds fast)
  santa_first_max: 1800,
  santa_cd_min: 1800,                 # ~30s-55s for subsequent sightings
  santa_cd_max: 3300,
  santa_warn_frames: 38,              # 0.63s bell & starlight telegraph before entry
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

# Santa trajectory table (all guaranteed reachable by uk_verify_once)
$santa_patterns = [
  { id: :high_dash,   label: "HIGH DASH",   dur: 50 },
  { id: :diving_arc,  label: "DIVING ARC",  dur: 60 },
  { id: :wave_sleigh, label: "WAVE SLEIGH", dur: 68 },
  { id: :feint_climb, label: "FEINT CLIMB", dur: 58 },
  { id: :swoop_drop,  label: "SWOOP DROP",  dur: 62 }
]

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
# NightSkyRenderer: Procedural Aurora, Stars, Moon, Pines, Cozy Cabin & Snowfield
# ==============================================================================
class NightSkyRenderer
  def initialize
    @stars = []
    48.times do
      @stars << {
        x: rand(320),
        y: rand(195),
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
    @trees = [
      [18, 250, 14, 28], [46, 254, 12, 24], [82, 258, 10, 20],
      [234, 256, 11, 22], [268, 250, 14, 28], [298, 252, 13, 26]
    ]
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

    # Deep arctic night sky smooth gradient bands
    cls(0)
    rectfill(0, 0, w, 56, 1, 0.96)
    rectfill(0, 56, w, 56, 1, 0.84)
    rectfill(0, 112, w, 54, 1, 0.70)
    rectfill(0, 166, w, 52, 1, 0.54)
    rectfill(0, 218, w, gy - 218, 13, 0.30)

    # Shimmering Aurora curtains (smooth 20-strip additive ribbons)
    blend(:add)
    20.times do |i|
      ax = i * 17 - 10
      w1 = sin(tick * 0.022 + i * 0.42) * 14.0
      w2 = sin(tick * 0.015 + i * 0.25 + 1.2) * 10.0
      ay = 34 + (w1 + w2 * 0.5).to_i
      h_curtain = 42 + (sin(tick * 0.019 + i * 0.55) * 12).to_i
      col = (i % 3 == 0) ? 11 : 12
      alpha = santa_active ? 0.11 : 0.065
      quadfill(ax, ay, ax + 22, ay - 4, ax + 26, ay + h_curtain, ax + 4, ay + h_curtain + 4, col, alpha)
    end
    blend(:normal)

    # Crescent / Full Winter Moon
    circfill(266, 46, 18, 10, 0.16)
    circfill(266, 46, 13, 7, 0.92)
    circfill(271, 43, 11, 1, 0.85)

    # Twinkling stars
    @stars.each do |st|
      tw = sin((tick + st[:phase]) * 0.08)
      next if tw < -0.55
      col = st[:bright] == 0 ? 7 : (st[:bright] == 1 ? 12 : 10)
      a = 0.45 + (tw + 0.55) * 0.35
      a = 1.0 if a > 1.0
      pset(st[:x], st[:y], col, a)
      if st[:bright] == 2 && tw > 0.65
        pset(st[:x] - 1, st[:y], col, 0.45)
        pset(st[:x] + 1, st[:y], col, 0.45)
      end
    end

    # Distant snow mountains silhouette
    trifill(-10, gy, 72, 198, 165, gy, 1, 0.95)
    trifill(95, gy, 196, 186, 300, gy, 1, 0.90)
    trifill(210, gy, 286, 206, 340, gy, 1, 0.95)
    # Snow caps
    trifill(52, 218, 72, 198, 92, 218, 6, 0.25)
    trifill(176, 206, 196, 186, 216, 206, 6, 0.28)

    # Cozy warm cabin in the distance
    rectfill(142, gy - 16, 24, 16, 4, 0.85)
    trifill(138, gy - 16, 154, gy - 28, 170, gy - 16, 7, 0.85)
    rectfill(160, gy - 26, 4, 10, 5, 0.9)
    # Warm glowing window
    win_a = 0.75 + sin(tick * 0.12) * 0.15
    rectfill(147, gy - 11, 6, 6, 10, win_a)
    blend(:add)
    circfill(150, gy - 8, 12, 9, 0.14)
    blend(:normal)

    # Pine trees
    @trees.each do |tr|
      tx = tr[0]; ty = tr[1]; tw = tr[2]; th = tr[3]
      rectfill(tx - 2, gy - 6, 4, 6, 4)
      trifill(tx - tw, gy - 5, tx, ty, tx + tw, gy - 5, 3, 0.9)
      trifill(tx - (tw * 0.75).to_i, gy - 13, tx, ty - 5, tx + (tw * 0.75).to_i, gy - 13, 3, 0.95)
      trifill(tx - (tw * 0.45).to_i, ty + 4, tx, ty - 5, tx + (tw * 0.45).to_i, ty + 4, 7, 0.65)
    end

    # Ambient background snowfall (non-hazardous)
    @bg_snow.each do |s|
      pset(s[:x].to_i, s[:y].to_i, 6, 0.45)
    end

    # Snowfield ground
    rectfill(0, gy, w, $cfg[:h] - gy, 7)
    rectfill(0, gy, w, 3, 12, 0.35)
    rectfill(0, gy + 8, w, $cfg[:h] - gy - 8, 6, 0.55)
    rectfill(0, gy + 22, w, $cfg[:h] - gy - 22, 13, 0.30)
  end
end

# ==============================================================================
# TitleScene: Tap [ PLAY ] & [ AUTO DEMO ], Best Record, Clear Controls
# ==============================================================================
class TitleScene
  def initialize
    @tick = 0
    @sky = NightSkyRenderer.new
    @cursor = 0 # 0: PLAY, 1: AUTO DEMO
    @best_frames = save_get(:best_frames, 0).to_i
    @best_enc = save_get(:best_enc, 0).to_i
    @best_surv = save_get(:best_surv, 0).to_i
    @total_catches = save_get(:total_catches, 0).to_i
    @demo_santa_x = -36.0
    music(:bgm_night, true, 0.75)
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
    print_text("SEARCH FOR", 160, 26, 12, 16, 1.0, :center, 1, 0)
    print_text("SANTA", 160, 46, 8, 16, 1.0, :center, 7, 0)
    print_text("Survive the blizzard & catch Santa!", 160, 104, 7, 8, 0.95, :center, 1)

    # Best record panel
    rectfill(22, 120, 276, 52, 1, 0.78)
    rect(22, 120, 276, 52, 12, 1, 0.85)
    if @total_catches > 0
      print_text("BEST CATCH: #{fmt_time(@best_frames)} (TRY ##{@best_enc})", 160, 128, 10, 8, 1.0, :center, 0)
      print_text("TOTAL CATCHES: #{@total_catches}", 160, 142, 7, 8, 1.0, :center, 0)
    else
      print_text("NO CATCH YET - WAIT FOR THE BELLS!", 160, 128, 10, 8, 1.0, :center, 0)
      print_text("MAX SURVIVAL: #{fmt_time(@best_surv)}", 160, 142, 7, 8, 1.0, :center, 0)
    end
    print_text("LR: MOVE   Z(BTN1): JUMP (HEAVY LAG!)", 160, 158, 6, 8, 0.95, :center, 0)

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
# GameScene: Core Blizzard Survival & One-Shot Santa Capture
# ==============================================================================
class GameScene
  attr_reader :px, :py, :vy, :hp, :max_hp, :score, :frame
  attr_reader :survived_frames, :snow_hits, :foods_eaten
  attr_reader :santa_spawn_count, :santa_caught, :jump_count, :lag_frames
  attr_reader :snow_spawned, :santa_state, :santa_dir, :santa_t, :state

  def initialize(bot_mode = $cfg[:bot], is_demo = false)
    @is_demo = is_demo
    @bot = BotInput.new(bot_mode)
    @fx = EffectSystem.new
    @sky = NightSkyRenderer.new
    @decal_surf = create_surface($cfg[:w], $cfg[:h], :gpu)
    clear_surface(@decal_surf, nil)

    @state = :play # :play | :clear | :dead
    @frame = 0
    @survived_frames = 0
    @result_t = 0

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
    @hp = @max_hp
    @score = 0

    # Stats / Telemetry
    @snow_hits = 0
    @foods_eaten = 0
    @santa_spawn_count = 0
    @santa_caught = 0
    @jump_count = 0
    @lag_frames = 0
    @snow_spawned = 0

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

    # Santa state
    @santa_state = :wait # :wait | :warn | :fly | :caught
    @santa_cd = next_santa_cd(true)
    @santa_warn_t = 0
    @santa_pat = $santa_patterns[0]
    @santa_dir = 1
    @santa_t = 0.0
    @santa_x = -40.0
    @santa_y = 100.0
    @santa_trail = []
    @miss_banner_t = 0
    @near_miss_shown = false

    # Clear celebration state
    @clear_santa_x = 160.0
    @clear_santa_y = 110.0

    music(:bgm_night, true, 0.72)
  end

  def next_santa_cd(is_first)
    sc = $cfg[:santa_scale].to_f
    sc = 0.1 if sc < 0.1
    if is_first
      lo = ($cfg[:santa_first_min] * sc).to_i
      hi = ($cfg[:santa_first_max] * sc).to_i
    else
      lo = ($cfg[:santa_cd_min] * sc).to_i
      hi = ($cfg[:santa_cd_max] * sc).to_i
    end
    lo = 90 if lo < 90
    hi = lo + 60 if hi <= lo
    lo + rand(hi - lo + 1)
  end

  def make_flake(start_y = -6.0)
    @snow_spawned += 1
    # Occasional concentrated blizzard clusters + wind drift
    x = rand(360).to_f - 20.0
    spd = $cfg[:snow_speed_min] + rand() * ($cfg[:snow_speed_max] - $cfg[:snow_speed_min])
    {
      x: x,
      y: start_y,
      vx: (rand() - 0.5) * 0.45,
      vy: spd,
      r: (rand(100) < 28 ? 3 : 2),
      phase: rand(60)
    }
  end

  def can_jump?
    @on_ground && @lag_timer <= 0
  end

  # Helper for human bot: choose direction to survive snow & grab food
  def choose_human_survival_dir
    # 1. Prioritize reachable food if HP < 85 or food is close
    best_food = nil
    best_dist = 999.0
    @foods.each do |f|
      next if f[:y] < 130
      d = (f[:x] - @px).abs
      if d < best_dist
        best_dist = d
        best_food = f
      end
    end

    if best_food && (@hp < 82.0 || best_dist < 85.0)
      dx = best_food[:x] - @px
      return :none if dx.abs < 5.0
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
      # Gentle pull toward center so bot doesn't camp corners
      scores[i] += ((cx - 160.0).abs) * 0.03
    end

    @flakes.each do |fl|
      next if fl[:y] < @py - 88.0 || fl[:y] > @py + 4.0
      # Predict flake x at player height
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
    dur = @santa_pat[:dur].to_f
    cur_f = (@santa_t * dur).to_i
    gy = $cfg[:ground_y].to_f
    vy0 = $cfg[:jump_vy].to_f
    g = $cfg[:gravity].to_f
    apex_y = player_jump_apex_y

    best_x = 160.0
    best_jump_f = @frame + 12
    best_margin = -999.0

    # Scan future Santa frames for a reachable window
    f = cur_f + 16
    while f < dur.to_i - 4
      t = f.to_f / dur
      pos = santa_pos_at(@santa_pat[:id], t, @santa_dir)
      sx = pos[0]
      sy = pos[1]
      if sx >= 28.0 && sx <= 292.0 && sy >= apex_y - 4.0
        # Solve rising time to reach sy: gy - 8 + vy0*dt + 0.5*g*dt^2 = sy
        rise = (gy - 8.0) - sy
        rise = 0.0 if rise < 0.0
        disc = vy0 * vy0 - 2.0 * g * rise
        dt_jump = disc > 0.0 ? ((-vy0 - sqrt(disc)) / g) : (-vy0 / g)
        jump_f = @frame + (f - cur_f) - dt_jump.round
        # Prefer intercepts we can physically walk to in time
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
      # Deliberate slight misread (too early or too late by 8-14F)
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

    if @state == :clear
      update_clear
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
    update_santa

    # Ambient cold drain
    unless $cfg[:god]
      @hp -= $cfg[:cold_drain]
    end

    # Score grows with survival & actions
    @score = (@survived_frames / 6) + @foods_eaten * 150 + @santa_spawn_count * 250 + @santa_caught * 5000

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
      save_best_survival
      trace_event(:dead, { frame: @frame, survived: @survived_frames, santa_spawns: @santa_spawn_count, foods: @foods_eaten })
    end

    @miss_banner_t -= 1 if @miss_banner_t > 0

    trace({
      frame: @frame,
      px: @px.to_i,
      py: @py.to_i,
      hp: @hp.round(1),
      lag: @lag_timer,
      santa: @santa_state.to_s
    })
  end

  def update_player
    @inv_snow_t -= 1 if @inv_snow_t > 0
    @warm_glow_t -= 1 if @warm_glow_t > 0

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
        # Leave subtle footprints on snow decal surface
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
        # Heavy snow-sink landing lag!
        @lag_timer = $cfg[:landing_lag]
        sfx(:land_thud, -1, 0.85)
        @fx.add_shake(5, 2)
        @fx.spawn_snow_splash(@px, $cfg[:ground_y], 12)
        # Permanent snow crater decal
        render_to(@decal_surf) do
          ovalfill(@px.to_i, $cfg[:ground_y] + 2, 7, 2, 13, 0.55)
        end
      end
    end
  end

  def update_snow
    target_cnt = $cfg[:snow_target_base] + (@gust_power * $cfg[:snow_gust_extra]).to_i
    # Spawn new snowflakes to maintain thick blizzard
    if @flakes.size < target_cnt
      spawn_n = (target_cnt - @flakes.size)
      spawn_n = 3 if spawn_n > 3
      spawn_n.times { @flakes << make_flake(-4.0 - rand(12).to_f) }
    end

    pr = $cfg[:player_r]
    pcx = @px
    pcy = @py - 8.0
    gy = $cfg[:ground_y].to_f

    kept = []
    @flakes.each do |fl|
      fl[:x] += fl[:vx] + @wind + sin((@frame + fl[:phase]) * 0.08) * 0.25
      fl[:y] += fl[:vy]
      fl[:x] -= 340.0 if fl[:x] > 330.0
      fl[:x] += 340.0 if fl[:x] < -10.0

      hit = false
      dx = fl[:x] - pcx
      dy = fl[:y] - pcy
      hit_r = pr + fl[:r]
      if dx * dx + dy * dy <= hit_r * hit_r
        hit = true
        if @inv_snow_t <= 0 && !$cfg[:god]
          @hp -= $cfg[:snow_dmg]
          @hp = 0.0 if @hp < 0.0
          @snow_hits += 1
          @inv_snow_t = $cfg[:snow_hit_cd]
          sfx(:snow_hit, -1, 0.45, 0.9 + rand() * 0.25)
          @fx.spawn_burst(fl[:x], fl[:y], 4, [7, 12], 0.5, 1.4, 8, 14, 0.06)
          trace_event(:hit, { hp: @hp.round(1), lag: @lag_timer > 0 })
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
      # Choose food type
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
      # Drop inside central playable band so corner camping gets no food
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

      # Pickup check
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

  def update_santa
    if @santa_state == :wait
      @santa_cd -= 1
      if @santa_cd <= 0
        @santa_state = :warn
        @santa_warn_t = $cfg[:santa_warn_frames]
        @santa_spawn_count += 1
        @santa_pat = $santa_patterns[rand($santa_patterns.size)]
        @santa_dir = (rand(2) == 0 ? 1 : -1)
        @santa_t = 0.0
        @santa_trail = []
        @near_miss_shown = false
        sfx(:sleigh_bells, -1, 0.95)
        @fx.spawn_popup(@santa_dir > 0 ? 52 : 268, 72, "JINGLE BELLS!", 10, 42)
        trace_event(:santa_spawn, { count: @santa_spawn_count, pattern: @santa_pat[:id].to_s, dir: @santa_dir })
      end
    elsif @santa_state == :warn
      @santa_warn_t -= 1
      if @santa_warn_t == 20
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
      @santa_t += 1.0 / @santa_pat[:dur].to_f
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

      # Catch check! (Player must be airborne or jumping into Santa)
      pcx = @px
      pcy = @py - 8.0
      cdx = (pcx - @santa_x).abs
      cdy = (pcy - @santa_y).abs
      if cdx <= $cfg[:santa_catch_dx] && cdy <= $cfg[:santa_catch_dy]
        @santa_caught = 1
        @santa_state = :caught
        @state = :clear
        @result_t = 0
        @clear_santa_x = @santa_x
        @clear_santa_y = @santa_y
        @score = (@survived_frames / 6) + @foods_eaten * 150 + @santa_spawn_count * 250 + 5000
        sfx(:catch_santa, -1, 1.0)
        stop_music
        @fx.add_hitstop(12)
        @fx.add_shake(16, 4)
        @fx.add_flash(12, 10)
        @fx.spawn_burst(@santa_x, @santa_y, 28, [10, 7, 8, 9, 12], 1.2, 4.2, 24, 48, 0.03)
        @fx.spawn_popup(@santa_x, @santa_y - 16, "CAUGHT SANTA!!", 10, 70)
        save_best_catch
        trace_event(:catch_santa, { frame: @frame, enc: @santa_spawn_count, pattern: @santa_pat[:id].to_s })
        trace_event(:clear, { frame: @frame, enc: @santa_spawn_count, score: @score })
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
        trace_event(:santa_miss, { count: @santa_spawn_count, pattern: @santa_pat[:id].to_s })
      end
    end
  end

  def update_clear
    @result_t += 1
    @sky.update(-0.4)
    # Ride with Santa into the starry sky!
    @clear_santa_x += @santa_dir * 0.9
    @clear_santa_y -= 0.45
    if @result_t % 6 == 0
      @fx.spawn_burst(@clear_santa_x, @clear_santa_y + 4, 4, [10, 7, 9], 0.4, 1.5, 16, 26, 0.02)
    end
    if @is_demo && @result_t > 180
      run GameScene.new(:human, true)
      return
    end
    if !@is_demo && @result_t > 36 && (btnp(1) || btnp(:mouse_l))
      sfx(:ui_ok, -1, 0.8)
      run GameScene.new(:none)
    elsif !@is_demo && btnp(2)
      sfx(:ui_ok, -1, 0.7)
      run TitleScene.new
    end
  end

  def update_dead
    @result_t += 1
    @sky.update(-0.8)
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

  def save_best_survival
    prev = save_get(:best_surv, 0).to_i
    save_set(:best_surv, @survived_frames) if @survived_frames > prev
  end

  def save_best_catch
    save_best_survival
    total = save_get(:total_catches, 0).to_i + 1
    save_set(:total_catches, total)
    prev_f = save_get(:best_frames, 0).to_i
    if prev_f == 0 || @survived_frames < prev_f
      save_set(:best_frames, @survived_frames)
      save_set(:best_enc, @santa_spawn_count)
    end
  end

  def draw
    @fx.apply_camera
    @sky.draw(@frame, @santa_state == :warn || @santa_state == :fly)

    # Snow footprints & landing craters decal layer
    draw_surface(@decal_surf, 0, 0)

    # Foods
    @foods.each do |f|
      # Blink right before burying in snow
      next if f[:ground_t] > 0 && f[:ground_t] < 40 && (@frame / 4) % 2 == 0
      # Warm glow aura
      blend(:add)
      circfill(f[:x].to_i, f[:y].to_i, 11, 9, 0.22)
      blend(:normal)
      # Little parachute while falling
      if f[:y] < $cfg[:ground_y] - 8.0
        line(f[:x].to_i - 5, f[:y].to_i - 9, f[:x].to_i - 2, f[:y].to_i - 2, 7, 1, 0.75)
        line(f[:x].to_i + 5, f[:y].to_i - 9, f[:x].to_i + 2, f[:y].to_i - 2, 7, 1, 0.75)
        ovalfill(f[:x].to_i, f[:y].to_i - 10, 7, 4, 8, 0.9)
        ovalfill(f[:x].to_i, f[:y].to_i - 11, 4, 2, 7, 0.8)
      end
      spr_name = f[:kind] == :chicken ? :food_chicken : (f[:kind] == :cocoa ? :food_cocoa : :food_cookie)
      spr(spr_name, f[:x].to_i - 8, f[:y].to_i - 8)
    end

    # Santa warning telegraph or flying sleigh
    if @santa_state == :warn
      edge_x = @santa_dir > 0 ? 18 : 302
      pulse = 0.55 + sin(@frame * 0.4) * 0.35
      blend(:add)
      circfill(edge_x, 96, 18, 10, pulse * 0.45)
      circfill(edge_x, 96, 10, 7, pulse * 0.65)
      blend(:normal)
      arrow = @santa_dir > 0 ? "SANTA >>" : "<< SANTA"
      ax = @santa_dir > 0 ? 10 : 254
      print_text(arrow, ax, 88, 10, 8, 1.0, :left, 0)
    elsif @santa_state == :fly
      # Golden stardust trail
      blend(:add)
      @santa_trail.each do |tr|
        a = (tr[:life].to_f / 16.0) * 0.65
        circfill(tr[:x].to_i, tr[:y].to_i + 2, 3, 10, a)
        pset(tr[:x].to_i + rand(-4..4), tr[:y].to_i + rand(-4..4), 7, a)
      end
      blend(:normal)
      spr(spr_id(:santa_sleigh, (@frame / 4) % 2), @santa_x.to_i - 16, @santa_y.to_i - 8, @santa_dir < 0)
    elsif @santa_state == :caught
      blend(:add)
      circfill(@clear_santa_x.to_i, @clear_santa_y.to_i, 24, 10, 0.32)
      blend(:normal)
      spr(spr_id(:santa_sleigh, (@frame / 5) % 2), @clear_santa_x.to_i - 16, @clear_santa_y.to_i - 8, @santa_dir < 0)
      spr(:player_jump, @clear_santa_x.to_i - 8, @clear_santa_y.to_i - 14, @santa_dir < 0)
    end

    # Player (hidden when riding Santa on clear)
    unless @state == :clear
      draw_player
    end

    # Hazard blizzard snowflakes (crisp white + cyan halo)
    @flakes.each do |fl|
      fx = fl[:x].to_i
      fy = fl[:y].to_i
      if fl[:r] >= 3
        circfill(fx, fy, 3, 12, 0.45)
        circfill(fx, fy, 2, 7, 0.95)
      else
        circfill(fx, fy, 2, 12, 0.35)
        rectfill(fx - 1, fy - 1, 2, 2, 7, 0.92)
      end
    end

    @fx.draw_particles
    @fx.draw_popups

    # Reset camera before HUD & overlays!
    camera(0, 0)
    @fx.draw_flash
    draw_hud
    draw_result_overlay if @state != :play
  end

  def draw_player
    # Ground shadow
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
      # Stretch slightly during jump rise
      sy = @vy < 0 ? 1.12 : 0.96
      sx = @vy < 0 ? 0.92 : 1.06
      spr_ext(:player_jump, @px.to_i - 8, @py.to_i - 16, 0, sx, sy, flip)
    elsif @lag_timer > 0
      # Buried in snow! Shivering left/right + visible recovery bar
      shiver = ((@frame / 3) % 2 == 0) ? -1 : 1
      spr(:player_lag, @px.to_i - 8 + shiver, @py.to_i - 13, flip)
      # Snow mound over feet
      ovalfill(@px.to_i, $cfg[:ground_y], 8, 3, 7, 0.95)
      # Landing lag recovery bar above head
      bw = 20
      ratio = @lag_timer.to_f / $cfg[:landing_lag].to_f
      rectfill(@px.to_i - 10, @py.to_i - 22, bw, 3, 1)
      rectfill(@px.to_i - 10, @py.to_i - 22, (bw * ratio).to_i, 3, 12)
    else
      # Normal ground idle/walk
      if @inv_snow_t > 0 && (@inv_snow_t % 2 == 0)
        pal(7, 12)
      end
      sp = (@walk_t > 0 && (@bot.down?(:left) || @bot.down?(:right))) ? spr_id(:player_walk, (@walk_t / 6) % 2) : spr_id(:player_idle, (@frame / 22) % 2)
      spr(sp, @px.to_i - 8, @py.to_i - 16, flip)
      pal()
    end
  end

  def draw_hud
    # Top translucent HUD bar
    rectfill(0, 0, $cfg[:w], 26, 0, 0.58)
    line(0, 26, $cfg[:w], 26, 12, 1, 0.45)

    # Warmth / HP bar
    print_text("WARMTH", 6, 4, 10, 8, 1.0, :left, 0)
    bar_x = 6
    bar_y = 14
    bar_w = 112
    rectfill(bar_x, bar_y, bar_w, 8, 1)
    ratio = (@hp / @max_hp).clamp(0.0, 1.0)
    hp_col = ratio > 0.5 ? 9 : (ratio > 0.25 ? 10 : ((@frame % 20) < 14 ? 8 : 2))
    rectfill(bar_x + 1, bar_y + 1, ((bar_w - 2) * ratio).to_i, 6, hp_col)
    rect(bar_x, bar_y, bar_w, 8, 7, 1, 0.75)
    print_text("#{@hp.ceil}", bar_x + bar_w + 4, 14, 7, 8, 1.0, :left, 0)

    # Survival Time & Santa Sightings
    print_text("TIME #{fmt_time(@survived_frames)}", 154, 5, 7, 8, 1.0, :left, 0)
    print_text("SANTA ##{@santa_spawn_count}", 154, 15, 12, 8, 1.0, :left, 0)

    # Gust / Demo indicator on top-right
    if @is_demo
      rectfill(244, 4, 70, 18, 2, 0.85)
      rect(244, 4, 70, 18, 10, 1)
      print_text("AUTO DEMO", 279, 9, 10, 8, 1.0, :center, 0)
    elsif @gust_power > 0.72
      print_text("BLIZZARD!", 314, 9, 12, 8, 1.0, :right, 0)
    end

    # Bottom bar hint
    if @is_demo
      print_text("TAP SCREEN TO EXIT DEMO", 160, 306, 7, 8, 0.85, :center, 1)
    elsif @lag_timer > 0
      print_text("STUCK IN SNOW...", 160, 306, 12, 8, 0.95, :center, 1)
    else
      print_text("EAT FOOD TO SURVIVE  -  JUMP FOR SANTA!", 160, 306, 6, 8, 0.85, :center, 1)
    end
  end

  def draw_result_overlay
    rectfill(28, 76, 264, 156, 1, 0.88)
    if @state == :clear
      rect(28, 76, 264, 156, 10, 2)
      print_text("SANTA CAUGHT!", 160, 90, 10, 16, 1.0, :center, 0)
      print_text("MERRY CHRISTMAS!", 160, 114, 8, 8, 1.0, :center, 7)
      print_text("TIME: #{fmt_time(@survived_frames)}", 160, 134, 7, 8, 1.0, :center, 0)
      print_text("SIGHTINGS: #{@santa_spawn_count}   FOODS: #{@foods_eaten}", 160, 148, 12, 8, 1.0, :center, 0)
      print_text("SCORE: #{@score}", 160, 164, 10, 8, 1.0, :center, 0)
    else
      rect(28, 76, 264, 156, 12, 2)
      print_text("FROZEN...", 160, 90, 12, 16, 1.0, :center, 0)
      print_text("THE BLIZZARD WAS TOO COLD", 160, 114, 6, 8, 1.0, :center, 0)
      print_text("SURVIVED: #{fmt_time(@survived_frames)}", 160, 134, 7, 8, 1.0, :center, 0)
      print_text("SANTA SEEN: #{@santa_spawn_count}   FOODS: #{@foods_eaten}", 160, 148, 10, 8, 1.0, :center, 0)
      print_text("HITS: #{@snow_hits}   JUMPS: #{@jump_count}", 160, 164, 6, 8, 1.0, :center, 0)
    end
    prompt_col = (@frame % 40) < 30 ? 7 : 6
    print_text("Z / TAP: RETRY    X: TITLE", 160, 204, prompt_col, 8, 1.0, :center, 0)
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

  # 2. Verify all 5 Santa trajectory patterns are physically catchable in both directions
  apex_y = player_jump_apex_y
  reach_top = apex_y - $cfg[:santa_catch_dy]
  $santa_patterns.each do |pat|
    [1, -1].each do |dir|
      catchable_frames = 0
      dur = pat[:dur]
      dur.times do |f|
        t = f.to_f / dur.to_f
        pos = santa_pos_at(pat[:id], t, dir)
        sx = pos[0]
        sy = pos[1]
        if sx >= 28.0 && sx <= 292.0 && sy >= reach_top && sy <= $cfg[:ground_y] - 12.0
          catchable_frames += 1
        end
      end
      raise "Santa pattern #{pat[:id]} (dir=#{dir}) unreachable! catchable=#{catchable_frames}" if catchable_frames < 8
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
    jump_count: scene.jump_count,
    lag_frames: scene.lag_frames
  }
end

# Entry point
if $cfg[:scene] == :play
  run GameScene.new($cfg[:bot], false)
else
  run TitleScene.new
end

__END__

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
8: #F0283C
9: #F2A638
A: #FFE85A
4: #7A4426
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
................1111............
...............188881....11.11..
......1111....18878881...19191..
.....188881...17777771....141...
....18788881..11FFFF11...14441..
....17777771..1FF1F1F1..1441481.
....1FFFFFF1...177771..14444441.
...1288888821..177771114444441..
..188888888881188888199444441...
.12888888888888888821..144441...
.1228888888888888221...141.141..
..11222222222222211...141...141.
....191......191......11.....11.
.111999999999999911.............
19999999999999999991............
.111111111111111111.............
---
................1111............
...............188881...11.11...
......1111....18878881..19191...
.....188881...17777771...141....
....18788881..11FFFF11..14441...
....17777771..1FF1F1F1.1441481..
....1FFFFFF1...177771..14444441.
...1288888821..177771114444441..
..188888888881188888199444441...
.12888888888888888821..144441...
.1228888888888888221..141..141..
..11222222222222211..141....141.
....191......191.....11......11.
.111999999999999911.............
19999999999999999991............
.111111111111111111.............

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

@SFX :dead
wave=sine speed=4 a4 g4 f4 d4 c4:fade

# 3/4 Nordic Winter Music Box Waltz (D minor / Dorian, T118, 24 beats = 8 bars x 3 beats exact)
@MUSIC :bgm_night
ch0 wave=pulse12 vol=4 T118 L8 O5 d4. a8 f4 e4 d4 c4 d4 f4 a4 g4. r8 r4 b4 a4 g4 f4 e4 d4 e4 g4 a4 d4. r8 r4
ch1 wave=sine vol=3 T118 L4 O4 r4 f4 a4 r4 e4 g4 r4 f4 a4 r4 g4 b4 r4 g4 b4 r4 f4 a4 r4 e4 g4 r4 f4 a4
ch2 wave=tri vol=5 T118 L4 O3 d4 r2 c4 r2 O2 b4 r2 g4 r2 g4 r2 O3 d4 r2 O2 a4 r2 O3 d4 r2
ch3 wave=noise vol=1 T118 L8 O4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4 r4 c8 r8 r4
