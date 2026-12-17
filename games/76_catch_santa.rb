# ==============================================================================
# 76. CATCH SANTA!
# ------------------------------------------------------------------------------
# 雪降るクリスマスの屋根の上で、煙突ワープや雪玉で逃げるサンタクロースを
# リボン投げ縄で追い詰めて捕まえる屋上チェイスアクション（全3ステージ）
# 256x256 / 専用背景@BG / カスタム@PALETTE 1&2 / 3ch BGM / タップAUTO DEMO対応
#
# 【操作方法】
#   ← / →          : 移動
#   Z (ボタン1)    : ジャンプ (下キー＋Z で薄い屋根をすり抜け) / 決定
#   X (ボタン2)    : リボン投げ縄 (上キー＋X で斜め上投げ)
#                    ※タイトル画面では X またはタップで AUTO DEMO 観戦
# ==============================================================================

config(
  width: 256,
  height: 256,
  scale: 2.0,
  title: "76. CATCH SANTA!",
  save_id: "catch_santa",
  save_salt: "p7g76csa"
)

# --- CLI Test & Debug Hooks ---
$scene_arg = arg(:scene, :title)
$stage_arg = arg(:stage, 1)
$bot_mode  = arg(:bot, :none)    # :none | :idle | :mash | :human
$god_mode  = arg(:god, false)

# --- Shallow Config Tables ---
$cfg = {
  w: 256,
  h: 256,
  gravity: 0.26,
  player_speed: 2.35,
  boost_speed: 3.05,
  jump_vel: -5.85,
  max_fall_vel: 5.2,
  lasso_reach: 60.0,
  boost_reach: 74.0,
  lasso_active: 13,
  lasso_windup: 3,
  lasso_whiff: 18,
  lasso_cooldown: 9,
  max_hp: 3
}

$stage_configs = {
  1 => {
    target_catches: 3,
    time_limit: 42 * 60,
    santa_speed: 1.35,
    snowball_cd: 96,
    present_cd: 0,
    warp_cd: 240,
    bell_cd: 220
  },
  2 => {
    target_catches: 4,
    time_limit: 46 * 60,
    santa_speed: 1.55,
    snowball_cd: 78,
    present_cd: 165,
    warp_cd: 210,
    bell_cd: 200
  },
  3 => {
    target_catches: 5,
    time_limit: 52 * 60,
    santa_speed: 1.75,
    snowball_cd: 64,
    present_cd: 135,
    warp_cd: 185,
    bell_cd: 190
  }
}

# Rooftop platforms: vertical gaps are <= 48px (player max jump height is ~63px)
$platforms = [
  { x: 0,   y: 228, w: 256, one_way: false },
  { x: 14,  y: 182, w: 84,  one_way: true  },
  { x: 158, y: 182, w: 84,  one_way: true  },
  { x: 68,  y: 138, w: 120, one_way: true  },
  { x: 16,  y: 94,  w: 76,  one_way: true  },
  { x: 164, y: 94,  w: 76,  one_way: true  }
]

# Chimney warp points (top-left of 16x16 chimney sprite sitting on roof)
$chimneys = [
  { x: 22,  y: 212, roof_y: 228 },
  { x: 218, y: 212, roof_y: 228 },
  { x: 34,  y: 78,  roof_y: 94  },
  { x: 206, y: 78,  roof_y: 94  }
]

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$frame = 0
$stage = 1
$px = 120.0
$py = 212.0
$sx = 120.0
$sy = 122.0
$hp = $cfg[:max_hp]
$max_hp = $cfg[:max_hp]
$score = 0
$high_score = save_get(:high_score, 0).to_i
$total_catches = 0
$total_hits = 0
$total_bells = 0
$lasso_whiffs = 0
$survived_frames = 0
$cleared_all = false
$s_moved_dist = 0.0

# --- Verification & Balance Hooks ---
def uk_verify
  ys = $platforms.map { |pl| pl[:y] }.uniq.sort
  i = 0
  while i < ys.size - 1
    gap = ys[i + 1] - ys[i]
    raise "Unreachable platform vertical gap: #{gap}px" if gap > 56
    i += 1
  end

  raise "Invalid HP: #{$hp}" if $hp < 0 || $hp > $max_hp
  raise "Player escaped screen: (#{$px}, #{$py})" if $px < -8 || $px > 264 || $py < -32 || $py > 264
  raise "Santa escaped screen: (#{$sx}, #{$sy})" if $sx < -8 || $sx > 264 || $sy < -32 || $sy > 264
  raise "Negative score: #{$score}" if $score < 0
  true
end

def check_balance
  return false if $scene == :play && $survived_frames > 120 && $s_moved_dist < 10.0
  {
    score: $score,
    catches: $total_catches,
    stage: $stage,
    cleared: $cleared_all ? 1 : 0,
    survived_frames: $survived_frames,
    hits: $total_hits,
    whiffs: $lasso_whiffs,
    bells: $total_bells
  }
end

# --- Math & Physics Helpers ---
def clamp_v(v, lo, hi)
  return lo if v < lo
  return hi if v > hi
  v
end

def dist2d(x1, y1, x2, y2)
  dx = x2 - x1
  dy = y2 - y1
  sqrt(dx * dx + dy * dy)
end

def point_in_rect?(px, py, rx, ry, rw, rh)
  px >= rx && px <= (rx + rw) && py >= ry && py <= (ry + rh)
end

def move_with_platforms(x, y, vx, vy, w, h, drop_through)
  nx = x + vx
  nx = 0.0 if nx < 0.0
  nx = 256.0 - w if nx > 256.0 - w

  prev_bottom = y + h
  ny = y + vy
  on_g = false

  if vy >= 0.0
    i = 0
    while i < $platforms.size
      pl = $platforms[i]
      if !(drop_through && pl[:one_way])
        if nx + w - 2 > pl[:x] && nx + 2 < pl[:x] + pl[:w]
          if prev_bottom <= pl[:y] + 4.0 && ny + h >= pl[:y]
            ny = pl[:y].to_f - h
            vy = 0.0
            on_g = true
            break
          end
        end
      end
      i += 1
    end
  end

  if ny > 228.0 - h
    ny = 228.0 - h
    vy = 0.0
    on_g = true
  end

  [nx, ny, vy, on_g]
end

def draw_rooftops_shared(frame_num, warp_hidden_idx = -1, warp_warn = false)
  i = 0
  while i < $platforms.size
    pl = $platforms[i]
    x = pl[:x]
    y = pl[:y]
    w = pl[:w]
    h = pl[:one_way] ? 10 : 28

    # Roof body (deep festive tile color)
    rectfill(x, y + 3, w, h - 3, 2)
    rectfill(x + 1, y + 4, w - 2, h - 5, 4)

    # Shingle pattern & horizontal eaves line
    sx = x + 4
    while sx < x + w - 4
      line(sx, y + 5, sx, y + h - 2, 2)
      sx += 12
    end
    if !pl[:one_way]
      line(x, y + 14, x + w, y + 14, 2)
      line(x, y + 22, x + w, y + 22, 2)
    end

    # Snow blanket on top
    rectfill(x, y, w, 4, 7)
    rectfill(x + 1, y + 3, w - 2, 1, 6)
    ix = x + 4
    while ix < x + w - 4
      rectfill(ix, y + 4, 3, 2, 7)
      ix += 10
    end

    # Twinkling Christmas string lights under roof eaves
    light_cols = [8, 10, 11, 12]
    lx = x + 6
    li = 0
    while lx < x + w - 6
      c_idx = (li + (frame_num / 18)) % 4
      rectfill(lx, y + h - 1, 2, 2, light_cols[c_idx])
      lx += 16
      li += 1
    end
    i += 1
  end

  # Chimneys
  idx = 0
  while idx < $chimneys.size
    ch = $chimneys[idx]
    spr(:chimney, ch[:x], ch[:y])
    if warp_warn && warp_hidden_idx == idx && (frame_num / 3) % 2 == 0
      print_text("!", ch[:x] + 5, ch[:y] - 11, 10, 8, 1.0, :left, 0)
    end
    idx += 1
  end
end

# --- Effect & Snowfall System ---
class EffectSystem
  attr_accessor :hitstop, :shake_timer, :shake_amt, :flash_timer

  def initialize
    @bg_snow = []
    i = 0
    while i < 36
      @bg_snow << {
        x: rand(256).to_f,
        y: rand(256).to_f,
        vy: 0.35 + rand(10) * 0.06,
        vx: -0.25 + rand(5) * 0.08,
        size: rand(3) == 0 ? 2 : 1,
        phase: rand(60)
      }
      i += 1
    end
    clear_stage_fx
  end

  def clear_stage_fx
    @particles = []
    @popups = []
    @hitstop = 0
    @shake_timer = 0
    @shake_amt = 0
    @flash_timer = 0
  end

  def shake(amt, dur)
    @shake_amt = amt if amt > @shake_amt || @shake_timer <= 0
    @shake_timer = dur if dur > @shake_timer
  end

  def stop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def flash(frames)
    @flash_timer = frames if frames > @flash_timer
  end

  def spawn_particles(x, y, col, count, speed = 2.2, life = 20)
    i = 0
    while i < count
      ang = rand(360) * Math::PI / 180.0
      spd = speed * (0.35 + rand(100) / 100.0)
      @particles << {
        x: x.to_f,
        y: y.to_f,
        vx: cos(ang) * spd,
        vy: sin(ang) * spd - 0.5,
        col: col,
        life: life + rand(8),
        max_life: life + 8,
        size: rand(2) + 1
      }
      i += 1
    end
  end

  def popup(x, y, text, col = 10)
    @popups << { x: x.to_f, y: y.to_f, text: text, col: col, life: 36 }
  end

  def update_snow(frame_num)
    i = 0
    while i < @bg_snow.size
      fl = @bg_snow[i]
      fl[:y] += fl[:vy]
      fl[:x] += fl[:vx] + sin((frame_num + fl[:phase]) * 0.05) * 0.18
      if fl[:y] > 258
        fl[:y] = -2.0
        fl[:x] = rand(256).to_f
      end
      fl[:x] += 256.0 if fl[:x] < -2
      fl[:x] -= 256.0 if fl[:x] > 258
      i += 1
    end
  end

  def update_vfx
    @shake_timer -= 1 if @shake_timer > 0
    @flash_timer -= 1 if @flash_timer > 0

    i = 0
    while i < @particles.size
      pt = @particles[i]
      pt[:x] += pt[:vx]
      pt[:y] += pt[:vy]
      pt[:vy] += 0.08
      pt[:life] -= 1
      i += 1
    end
    @particles.reject! { |pt| pt[:life] <= 0 }

    i = 0
    while i < @popups.size
      pop = @popups[i]
      pop[:y] -= 0.45
      pop[:life] -= 1
      i += 1
    end
    @popups.reject! { |pop| pop[:life] <= 0 }
  end

  def apply_camera
    if @shake_timer > 0 && @shake_amt > 0
      camera(rand(-@shake_amt..@shake_amt), rand(-@shake_amt..@shake_amt))
    else
      camera(0, 0)
    end
  end

  def draw_snow
    i = 0
    while i < @bg_snow.size
      fl = @bg_snow[i]
      rectfill(fl[:x], fl[:y], fl[:size], fl[:size], 7, 0.75)
      i += 1
    end
  end

  def draw_vfx
    i = 0
    while i < @particles.size
      pt = @particles[i]
      al = pt[:life].to_f / pt[:max_life].to_f
      rectfill(pt[:x], pt[:y], pt[:size], pt[:size], pt[:col], al)
      i += 1
    end

    i = 0
    while i < @popups.size
      pop = @popups[i]
      print_text(pop[:text], pop[:x], pop[:y], pop[:col], 8, 1.0, :center, 0)
      i += 1
    end

    if @flash_timer > 0
      rectfill(0, 0, 256, 256, 7, @flash_timer * 0.04)
    end
  end
end

# --- Title Scene ---
class TitleScene
  def initialize
    $scene = :title
    @t = 0
    @fx = EffectSystem.new
    stop_music
  end

  def update
    @t += 1
    $frame += 1
    @fx.update_snow(@t)

    if $scene_arg == :play
      $scene_arg = :none
      run GameScene.new
      return
    end

    if $bot_mode != :none
      if @t % 20 == 5
        sfx(:confirm)
        run GameScene.new
      end
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if point_in_rect?(mx, my, 32, 166, 88, 22)
        $bot_mode = :none
        sfx(:confirm)
        run GameScene.new
        return
      elsif point_in_rect?(mx, my, 136, 166, 88, 22)
        $bot_mode = :human
        sfx(:confirm)
        run GameScene.new
        return
      end
    end

    if btnp(1) || btnp(:enter) || btnp(:space)
      $bot_mode = :none
      sfx(:confirm)
      run GameScene.new
    elsif btnp(2)
      $bot_mode = :human
      sfx(:confirm)
      run GameScene.new
    end
  end

  def draw
    cls(1)
    bg(:christmas_night, fit: :cover, dim: 0.42)
    @fx.draw_snow
    draw_rooftops_shared(@t)

    rectfill(16, 30, 224, 178, 1, 0.88)
    rect(16, 30, 224, 178, 10, 2)
    rect(20, 34, 216, 170, 8, 1)

    print_text("CATCH SANTA!", 128, 44, 8, 16, 1.0, :center, 7)
    print_text("CHRISTMAS ROOFTOP CHASE", 128, 66, 10, 8, 1.0, :center, 0)

    spr(spr_id(:kid_idle, (@t / 18) % 2), 96, 82)
    spr(spr_id(:santa_run, (@t / 10) % 2), 144, 82, true)

    print_text("Z: JUMP  DOWN+Z: DROP", 128, 108, 7, 8, 1.0, :center, 0)
    print_text("X: LASSO (+UP: DIAGONAL)", 128, 120, 14, 8, 1.0, :center, 0)
    print_text("HI-SCORE: #{$high_score}", 128, 138, 10, 8, 1.0, :center, 0)

    mx = mouse_x
    my = mouse_y
    play_hov = point_in_rect?(mx, my, 32, 166, 88, 22)
    demo_hov = point_in_rect?(mx, my, 136, 166, 88, 22)

    rectfill(32, 166, 88, 22, play_hov ? 12 : 2, 0.92)
    rect(32, 166, 88, 22, 10)
    print_text("PLAY", 76, 173, 10, 8, 1.0, :center, 0)

    rectfill(136, 166, 88, 22, demo_hov ? 8 : 2, 0.92)
    rect(136, 166, 88, 22, 14)
    print_text("AUTO DEMO", 180, 173, 14, 8, 1.0, :center, 0)

    print_text("Z:PLAY  X:DEMO  TAP BUTTONS", 128, 194, 7, 8, 1.0, :center, 0)
  end
end

# --- Game Scene ---
class GameScene
  def initialize
    $scene = :play
    $frame = 0
    $score = 0
    $total_catches = 0
    $total_hits = 0
    $total_bells = 0
    $lasso_whiffs = 0
    $survived_frames = 0
    $cleared_all = false
    $s_moved_dist = 0.0

    @t = 0
    @mode = :play # :play | :stage_clear | :all_clear | :gameover
    @gameover_reason = :hp
    @fx = EffectSystem.new

    @hp = $cfg[:max_hp]
    @max_hp = $cfg[:max_hp]
    @score = 0
    @combo = 0
    @combo_timer = 0

    # Bot state
    @bot_timer = 0
    @bot_left = false
    @bot_right = false
    @bot_up = false
    @bot_down = false
    @bot_z = false
    @bot_x = false
    @prev_bot_z = false
    @prev_bot_x = false

    st = clamp_v($stage_arg, 1, 3)
    start_stage(st)
    music(:bgm, true, 0.55)
    sync_stats
  end

  def sync_stats
    $scene = @mode
    $stage = @stage
    $px = @px
    $py = @py
    $sx = @sx
    $sy = @sy
    $hp = @hp
    $max_hp = @max_hp
    $score = @score
  end

  def start_stage(st)
    @stage = clamp_v(st, 1, 3)
    cfg = $stage_configs[@stage]

    @stage_catches = 0
    @stage_time = cfg[:time_limit]
    @stage_clear_timer = 0

    # Player reset
    @px = 120.0
    @py = 212.0
    @pvx = 0.0
    @pvy = 0.0
    @on_ground = true
    @facing_left = false
    @inv_timer = 0
    @coyote_timer = 0
    @jump_buf = 0
    @drop_timer = 0
    @boost_timer = 0
    @walk_anim = 0

    # Lasso reset
    @lasso_state = :ready
    @lasso_timer = 0
    @lasso_dir_x = 1.0
    @lasso_dir_y = 0.0
    @lasso_hit_done = false
    @lasso_buf = 0

    # Santa reset on mid roof
    @sx = 120.0
    @sy = 122.0
    @svx = cfg[:santa_speed] * (rand(2) == 0 ? 1.0 : -1.0)
    @svy = 0.0
    @s_on_ground = true
    @s_facing_left = @svx < 0
    @s_state = :run
    @s_state_timer = 0
    @s_warp_idx = 0
    @s_inv_timer = 0
    @s_snowball_timer = 55
    @s_present_timer = cfg[:present_cd] > 0 ? 95 : 9999
    @s_warp_timer = cfg[:warp_cd]
    @s_jump_cd = 20
    @s_anim = 0
    @s_last_x = @sx
    @s_last_y = @sy

    @snowballs = []
    @presents = []
    @bells = []
    @bell_spawn_timer = 120
    @fx.clear_stage_fx
  end

  def return_to_title
    stop_music
    $bot_mode = :none
    run TitleScene.new
  end

  def add_score(pts)
    @score += pts
    if @score > $high_score
      $high_score = @score
      save_set(:high_score, $high_score)
    end
  end

  # --- Input Wrapper (Human + Bots) ---
  def inp_down?(key)
    return btn(key) if $bot_mode == :none
    case key
    when :left  then @bot_left
    when :right then @bot_right
    when :up    then @bot_up
    when :down  then @bot_down
    when 1      then @bot_z
    when 2      then @bot_x
    else false
    end
  end

  def inp_press?(key)
    return btnp(key) if $bot_mode == :none
    if key == 1
      return @bot_z && !@prev_bot_z
    elsif key == 2
      return @bot_x && !@prev_bot_x
    end
    false
  end

  def update_bot_input
    return if $bot_mode == :none

    @prev_bot_z = @bot_z
    @prev_bot_x = @bot_x

    if $bot_mode == :idle
      @bot_left = false
      @bot_right = false
      @bot_up = false
      @bot_down = false
      @bot_z = false
      @bot_x = false
      return
    end

    if $bot_mode == :mash
      @bot_left  = ((@t / 28) % 2) == 1
      @bot_right = !@bot_left
      @bot_up    = false
      @bot_down  = false
      @bot_z     = (@t % 12) == 0
      @bot_x     = (@t % 5) == 0
      return
    end

    # :human bot with reaction delay (6-10F cadence) and 12% miss rate
    @bot_timer -= 1
    if @bot_timer <= 0
      @bot_timer = 6 + rand(5)
      @bot_z = false
      @bot_x = false
      @bot_up = false
      @bot_down = false

      return if rand(100) < 12

      pcx = @px + 8.0
      pcy = @py + 8.0

      # 1. Dodge imminent snowball or present
      threat_near = false
      i = 0
      while i < @snowballs.size
        b = @snowballs[i]
        if b[:age] >= 10 && dist2d(pcx, pcy, b[:x], b[:y]) < 32.0 && b[:y] <= pcy + 10.0
          threat_near = true
        end
        i += 1
      end
      i = 0
      while i < @presents.size
        pr = @presents[i]
        if pr[:age] >= 10 && dist2d(pcx, pcy, pr[:x] + 8.0, pr[:y] + 8.0) < 30.0 && (pr[:y] - @py).abs < 16.0
          threat_near = true
        end
        i += 1
      end

      @bot_z = true if threat_near && @on_ground

      # 2. Choose target: nearby bell or Santa
      tx = @sx + 8.0
      ty = @sy + 8.0
      if @s_state == :warp_hidden
        ch = $chimneys[@s_warp_idx]
        tx = ch[:x] + 8.0
        ty = ch[:y] + 8.0
      end

      i = 0
      while i < @bells.size
        bl = @bells[i]
        if dist2d(pcx, pcy, bl[:x] + 8.0, bl[:y] + 8.0) < 46.0
          tx = bl[:x] + 8.0
          ty = bl[:y] + 8.0
        end
        i += 1
      end

      dx = tx - pcx
      dy = ty - pcy
      @bot_left  = dx < -10.0
      @bot_right = dx > 10.0

      if dy < -24.0 && @on_ground
        @bot_z = true
      elsif dy > 28.0 && @on_ground && @py < 200.0
        @bot_down = true
        @bot_z = true
      end

      # 3. Throw ribbon lasso when Santa is targetable and inside effective range
      if @s_state != :warp_hidden && @s_inv_timer <= 0 && @lasso_state == :ready
        reach = @boost_timer > 0 ? $cfg[:boost_reach] : $cfg[:lasso_reach]
        sdx = (@sx + 8.0) - pcx
        sdy = (@sy + 8.0) - pcy
        sdist = sqrt(sdx * sdx + sdy * sdy)

        if sdist <= reach - 4.0
          if sdy.abs < 18.0
            @bot_left = sdx < 0
            @bot_right = sdx >= 0
            @bot_up = false
            @bot_x = true
          elsif sdy < -10.0 && sdy > -42.0 && sdx.abs < 44.0
            @bot_left = sdx < 0
            @bot_right = sdx >= 0
            @bot_up = true
            @bot_x = true
          end
        end
      end
    else
      @bot_x = false
      @bot_z = false if @pvy >= -0.8 || @on_ground
    end
  end

  # --- Player & Ribbon Lasso ---
  def damage_player(knock_dir)
    return if @inv_timer > 0 || $god_mode

    @hp -= 1
    $total_hits += 1
    @combo = 0
    @combo_timer = 0
    @inv_timer = 60
    @pvx = knock_dir * 2.8
    @pvy = -3.4
    @fx.stop(4)
    @fx.flash(8)
    @fx.shake(3, 10)
    @fx.spawn_particles(@px + 8, @py + 8, 8, 10, 2.5, 18)
    @fx.popup(@px + 8, @py - 4, "OUCH!", 8)
    sfx(:player_hit)
    trace_event(:hit, { hp: @hp, stage: @stage })

    if @hp <= 0
      @hp = 0
      @gameover_reason = :hp
      @mode = :gameover
      stop_music
      sfx(:gameover)
      trace_event(:dead, { reason: :hp, stage: @stage, score: @score })
    end
  end

  def start_lasso
    @lasso_state = :windup
    @lasso_timer = $cfg[:lasso_windup]
    @lasso_hit_done = false
    dx = @facing_left ? -1.0 : 1.0
    dy = inp_down?(:up) ? -0.78 : 0.0
    len = sqrt(dx * dx + dy * dy)
    @lasso_dir_x = dx / len
    @lasso_dir_y = dy / len
    sfx(:lasso_throw)
  end

  def lasso_extension_ratio
    progress = 1.0 - (@lasso_timer.to_f / $cfg[:lasso_active].to_f)
    if progress < 0.25
      progress / 0.25
    elsif progress < 0.75
      1.0
    else
      (1.0 - progress) / 0.25
    end
  end

  def check_lasso_hit
    return if @lasso_hit_done
    return if @s_state == :warp_hidden || @s_inv_timer > 0

    reach = @boost_timer > 0 ? $cfg[:boost_reach] : $cfg[:lasso_reach]
    ext = lasso_extension_ratio
    cur_len = reach * (0.28 + ext * 0.72)

    ox = @px + 8.0
    oy = @py + 7.0
    scx = @sx + 8.0
    scy = @sy + 8.0

    i = 0
    while i < 4
      t = (i + 1) * 0.25
      lx = ox + @lasso_dir_x * cur_len * t
      ly = oy + @lasso_dir_y * cur_len * t
      if dist2d(lx, ly, scx, scy) < 18.0
        on_catch_santa
        return
      end
      i += 1
    end
  end

  def on_catch_santa
    @lasso_hit_done = true
    @lasso_state = :cooldown
    @lasso_timer = 8
    @stage_catches += 1
    $total_catches += 1
    @combo += 1
    @combo_timer = 240

    bonus = 200 + (@combo - 1) * 100
    add_score(bonus)

    @fx.stop(6)
    @fx.flash(6)
    @fx.shake(3, 10)
    @fx.spawn_particles(@sx + 8, @sy + 8, 10, 14, 3.0, 22)
    @fx.spawn_particles(@sx + 8, @sy + 8, 8, 8, 2.2, 18)
    @fx.popup(@sx + 8, @sy - 6, "CATCH! +#{bonus}", 10)
    sfx(:catch_santa, -1, 0.9, 1.0 + (@combo - 1) * 0.08)
    trace_event(:catch, { stage: @stage, catches: @stage_catches, combo: @combo })

    @s_state = :stunned
    @s_state_timer = 22
    @s_inv_timer = 45
    @svx = (@sx < @px ? -2.6 : 2.6)
    @svy = -3.8

    if @bells.size < 2
      @bells << {
        x: clamp_v(@sx, 36.0, 204.0),
        y: clamp_v(@sy - 6.0, 48.0, 200.0),
        vy: -2.4,
        life: 420
      }
    end

    cfg = $stage_configs[@stage]
    if @stage_catches >= cfg[:target_catches]
      time_bonus = (@stage_time / 60) * 15
      add_score(time_bonus)
      trace_event(:stage_clear, { stage: @stage, score: @score, time_left: @stage_time / 60 })
      if @stage >= 3
        $cleared_all = true
        @mode = :all_clear
        stop_music
        sfx(:clear_fanfare)
        trace_event(:clear, { score: @score })
      else
        @mode = :stage_clear
        @stage_clear_timer = 110
        sfx(:stage_clear)
      end
    end
  end

  def update_player
    @inv_timer -= 1 if @inv_timer > 0
    @boost_timer -= 1 if @boost_timer > 0
    @drop_timer -= 1 if @drop_timer > 0
    @coyote_timer -= 1 if @coyote_timer > 0
    @jump_buf -= 1 if @jump_buf > 0
    @lasso_buf -= 1 if @lasso_buf > 0

    @jump_buf = 7 if inp_press?(1)
    @lasso_buf = 6 if inp_press?(2)

    spd = @boost_timer > 0 ? $cfg[:boost_speed] : $cfg[:player_speed]
    spd *= 0.35 if @lasso_state == :whiff
    spd *= 0.65 if @lasso_state == :active || @lasso_state == :windup

    move_x = 0
    move_x -= 1 if inp_down?(:left)
    move_x += 1 if inp_down?(:right)

    if move_x != 0
      @pvx = move_x * spd
      @facing_left = move_x < 0 if @lasso_state == :ready || @lasso_state == :cooldown
      @walk_anim += 1
    else
      @pvx *= 0.72
      @pvx = 0.0 if @pvx.abs < 0.1
    end

    if @jump_buf > 0
      if inp_down?(:down) && @on_ground && @py < 200.0
        @drop_timer = 10
        @on_ground = false
        @pvy = 1.4
        @jump_buf = 0
        @coyote_timer = 0
        sfx(:step)
      elsif @on_ground || @coyote_timer > 0
        @pvy = $cfg[:jump_vel]
        @on_ground = false
        @coyote_timer = 0
        @jump_buf = 0
        @fx.spawn_particles(@px + 8, @py + 15, 7, 4, 1.2, 10)
        sfx(:jump)
      end
    end

    if !inp_down?(1) && @pvy < -2.2
      @pvy *= 0.72
    end

    @pvy += $cfg[:gravity]
    @pvy = $cfg[:max_fall_vel] if @pvy > $cfg[:max_fall_vel]

    res = move_with_platforms(@px, @py, @pvx, @pvy, 16.0, 16.0, @drop_timer > 0)
    @px = res[0]
    @py = res[1]
    @pvy = res[2]
    was_on_g = @on_ground
    @on_ground = res[3]
    @coyote_timer = 6 if @on_ground
    if !was_on_g && @on_ground
      @fx.spawn_particles(@px + 8, @py + 15, 7, 3, 0.9, 8)
    end

    case @lasso_state
    when :ready
      if @lasso_buf > 0
        @lasso_buf = 0
        start_lasso
      end
    when :windup
      @lasso_timer -= 1
      if @lasso_timer <= 0
        @lasso_state = :active
        @lasso_timer = $cfg[:lasso_active]
      end
    when :active
      if (@t % 2) == 0
        reach = @boost_timer > 0 ? $cfg[:boost_reach] : $cfg[:lasso_reach]
        cur_len = reach * (0.28 + lasso_extension_ratio * 0.72)
        lx = @px + 8.0 + @lasso_dir_x * cur_len
        ly = @py + 7.0 + @lasso_dir_y * cur_len
        col = @boost_timer > 0 ? 10 : 14
        @fx.spawn_particles(lx, ly, col, 1, 0.8, 10)
      end
      check_lasso_hit
      if @lasso_state == :active
        @lasso_timer -= 1
        if @lasso_timer <= 0
          @lasso_state = :whiff
          @lasso_timer = $cfg[:lasso_whiff]
          $lasso_whiffs += 1
          sfx(:lasso_whiff)
        end
      end
    when :whiff
      @lasso_timer -= 1
      if @lasso_timer <= 0
        @lasso_state = :cooldown
        @lasso_timer = $cfg[:lasso_cooldown]
      end
    when :cooldown
      @lasso_timer -= 1
      if @lasso_timer <= 0
        @lasso_state = :ready
      end
    end
  end

  # --- Santa AI & Projectiles ---
  def spawn_snowball
    dx = (@px + 8.0) - (@sx + 8.0)
    dy = (@py + 8.0) - (@sy + 8.0)
    d = sqrt(dx * dx + dy * dy)
    d = 1.0 if d < 1.0
    spd = 2.0 + (@stage - 1) * 0.25
    @snowballs << {
      x: @sx + 8.0,
      y: @sy + 6.0,
      vx: (dx / d) * spd,
      vy: (dy / d) * spd - 0.65,
      age: 0
    }
    sfx(:snowball)
  end

  def spawn_present
    dir = @sx < @px ? 1.0 : -1.0
    @presents << {
      x: @sx,
      y: @sy,
      vx: dir * (1.35 + (@stage - 1) * 0.2),
      vy: -2.0,
      age: 0,
      life: 260
    }
    sfx(:present_drop)
  end

  def update_santa
    cfg = $stage_configs[@stage]
    @s_inv_timer -= 1 if @s_inv_timer > 0
    @s_jump_cd -= 1 if @s_jump_cd > 0
    @s_anim += 1

    case @s_state
    when :stunned
      @s_state_timer -= 1
      @svy += $cfg[:gravity]
      @svy = $cfg[:max_fall_vel] if @svy > $cfg[:max_fall_vel]
      res = move_with_platforms(@sx, @sy, @svx, @svy, 16.0, 16.0, false)
      @sx = res[0]
      @sy = res[1]
      @svy = res[2]
      @s_on_ground = res[3]
      @svx *= 0.92
      if @s_state_timer <= 0
        @s_state = :run
        @svx = (@sx < 128.0 ? 1.0 : -1.0) * cfg[:santa_speed]
      end
      return

    when :warp_in
      @s_state_timer -= 1
      if @s_state_timer <= 0
        @s_state = :warp_hidden
        @s_state_timer = 22
        best_idx = 0
        best_d = -1.0
        idx = 0
        while idx < $chimneys.size
          if idx != @s_warp_idx
            ch = $chimneys[idx]
            d = dist2d(@px, @py, ch[:x], ch[:y])
            if d > best_d
              best_d = d
              best_idx = idx
            end
          end
          idx += 1
        end
        @s_warp_idx = best_idx
        @fx.spawn_particles(@sx + 8, @sy + 8, 7, 6, 1.5, 14)
        sfx(:chimney)
      end
      return

    when :warp_hidden
      @s_state_timer -= 1
      if @s_state_timer <= 0
        ch = $chimneys[@s_warp_idx]
        @sx = ch[:x].to_f
        @sy = ch[:y].to_f - 4.0
        @s_state = :warp_out
        @s_state_timer = 22
        @fx.spawn_particles(@sx + 8, @sy + 6, 10, 6, 1.4, 14)
      end
      return

    when :warp_out
      @s_state_timer -= 1
      if @s_state_timer <= 0
        @s_state = :run
        @svy = -3.8
        @svx = (@sx < 128.0 ? 1.0 : -1.0) * cfg[:santa_speed]
        @s_warp_timer = cfg[:warp_cd]
        sfx(:jump)
      end
      return

    when :throw_windup
      @s_state_timer -= 1
      @svx *= 0.85
      @svy += $cfg[:gravity]
      res = move_with_platforms(@sx, @sy, @svx, @svy, 16.0, 16.0, false)
      @sx = res[0]
      @sy = res[1]
      @svy = res[2]
      @s_on_ground = res[3]
      if @s_state_timer <= 0
        spawn_snowball
        spawn_snowball if @stage == 3 && rand(100) < 45
        @s_state = :run
        @s_snowball_timer = cfg[:snowball_cd] + rand(24)
      end
      return
    end

    # :run state
    spd = cfg[:santa_speed]
    dx = @sx - @px
    dy = @sy - @py
    d = dist2d(@sx, @sy, @px, @py)

    if d < 92.0
      target_dir = dx >= 0 ? 1.0 : -1.0
      if (@sx < 22.0 && target_dir < 0) || (@sx > 218.0 && target_dir > 0)
        target_dir = -target_dir
        if @s_on_ground && @s_jump_cd <= 0
          @svy = -5.6
          @s_on_ground = false
          @s_jump_cd = 32
        end
      end
      @svx = target_dir * spd
    else
      if @sx < 18.0
        @svx = spd
      elsif @sx > 222.0
        @svx = -spd
      elsif @svx.abs < 0.5
        @svx = (@sx < 128.0 ? 1.0 : -1.0) * spd
      end
    end

    @s_facing_left = @svx < 0

    if @s_on_ground && @s_jump_cd <= 0
      want_jump = false
      want_jump = true if d < 64.0 && dy.abs < 24.0
      want_jump = true if rand(100) < 3
      if want_jump
        @svy = -5.5
        @s_on_ground = false
        @s_jump_cd = 38 + rand(22)
      end
    end

    drop_s = (@sy < 120.0 && @py > 170.0 && rand(100) < 2)
    @svy += $cfg[:gravity]
    @svy = $cfg[:max_fall_vel] if @svy > $cfg[:max_fall_vel]
    res = move_with_platforms(@sx, @sy, @svx, @svy, 16.0, 16.0, drop_s)
    @sx = res[0]
    @sy = res[1]
    @svy = res[2]
    @s_on_ground = res[3]

    $s_moved_dist += dist2d(@s_last_x, @s_last_y, @sx, @sy)
    @s_last_x = @sx
    @s_last_y = @sy

    @s_warp_timer -= 1
    if @s_warp_timer <= 0 && @s_on_ground
      idx = 0
      while idx < $chimneys.size
        ch = $chimneys[idx]
        if dist2d(@sx, @sy, ch[:x], ch[:y]) < 28.0
          @s_state = :warp_in
          @s_state_timer = 24
          @s_warp_idx = idx
          @sx = ch[:x].to_f
          @sy = ch[:y].to_f - 4.0
          @svx = 0.0
          @svy = 0.0
          return
        end
        idx += 1
      end
    end

    @s_snowball_timer -= 1
    if @s_snowball_timer <= 0
      @s_state = :throw_windup
      @s_state_timer = 22
      @s_facing_left = @px < @sx
      return
    end

    if cfg[:present_cd] > 0
      @s_present_timer -= 1
      if @s_present_timer <= 0
        spawn_present
        @s_present_timer = cfg[:present_cd] + rand(30)
      end
    end
  end

  def update_entities
    # Snowballs
    next_balls = []
    i = 0
    while i < @snowballs.size
      b = @snowballs[i]
      b[:age] += 1
      b[:vy] += 0.045
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      if !(b[:x] < -8 || b[:x] > 264 || b[:y] > 256 || b[:y] < -16)
        if dist2d(b[:x], b[:y], @px + 8.0, @py + 8.0) < 10.0
          damage_player(b[:vx] >= 0 ? 1.0 : -1.0)
          @fx.spawn_particles(b[:x], b[:y], 7, 5, 1.8, 12)
        else
          next_balls << b
        end
      end
      i += 1
    end
    @snowballs = next_balls

    # Rolling presents
    next_presents = []
    i = 0
    while i < @presents.size
      pr = @presents[i]
      pr[:age] += 1
      pr[:life] -= 1
      if pr[:life] > 0
        pr[:vy] += $cfg[:gravity]
        pr[:vy] = $cfg[:max_fall_vel] if pr[:vy] > $cfg[:max_fall_vel]
        res = move_with_platforms(pr[:x], pr[:y], pr[:vx], pr[:vy], 14.0, 14.0, false)
        pr[:x] = res[0]
        pr[:y] = res[1]
        pr[:vy] = res[2]
        if pr[:x] <= 1.0
          pr[:vx] = pr[:vx].abs
        elsif pr[:x] >= 241.0
          pr[:vx] = -pr[:vx].abs
        end

        if dist2d(pr[:x] + 7.0, pr[:y] + 7.0, @px + 8.0, @py + 8.0) < 12.0
          damage_player(pr[:vx] >= 0 ? 1.0 : -1.0)
          @fx.spawn_particles(pr[:x] + 7, pr[:y] + 7, 9, 8, 2.0, 14)
        else
          next_presents << pr
        end
      end
      i += 1
    end
    @presents = next_presents

    # Bonus Golden Bells
    cfg = $stage_configs[@stage]
    @bell_spawn_timer -= 1
    if @bell_spawn_timer <= 0
      @bell_spawn_timer = cfg[:bell_cd]
      if @bells.size < 2
        @bells << {
          x: (56 + rand(144)).to_f,
          y: 64.0,
          vy: 0.0,
          life: 420
        }
      end
    end

    next_bells = []
    i = 0
    while i < @bells.size
      bl = @bells[i]
      bl[:life] -= 1
      if bl[:life] > 0
        bl[:vy] += $cfg[:gravity] * 0.6
        bl[:vy] = 3.0 if bl[:vy] > 3.0
        res = move_with_platforms(bl[:x], bl[:y], 0.0, bl[:vy], 14.0, 14.0, false)
        bl[:x] = res[0]
        bl[:y] = res[1]
        bl[:vy] = res[2]

        if dist2d(bl[:x] + 7.0, bl[:y] + 7.0, @px + 8.0, @py + 8.0) < 15.0
          @boost_timer = 240
          $total_bells += 1
          add_score(100)
          @fx.spawn_particles(bl[:x] + 8, bl[:y] + 8, 10, 10, 2.2, 18)
          @fx.popup(bl[:x] + 8, bl[:y] - 4, "BOOST!", 10)
          sfx(:bell_get)
          trace_event(:bell, { stage: @stage })
        else
          next_bells << bl
        end
      end
      i += 1
    end
    @bells = next_bells
  end

  def update
    @t += 1
    $frame += 1
    @fx.update_snow(@t)
    @fx.update_vfx

    # Allow exiting AUTO DEMO via tap or ESC
    if $bot_mode != :none && $scene_arg == :title
      if btnp(:mouse_l) || btnp(:esc)
        return_to_title
        return
      end
    end

    case @mode
    when :play
      if @fx.hitstop > 0
        @fx.hitstop -= 1
        sync_stats
        return
      end

      $survived_frames += 1
      @stage_time -= 1
      if @combo_timer > 0
        @combo_timer -= 1
        @combo = 0 if @combo_timer <= 0
      end

      update_bot_input
      update_player
      if @mode != :play
        sync_stats
        return
      end

      update_santa
      update_entities
      if @mode != :play
        sync_stats
        return
      end

      if @stage_time <= 0
        @stage_time = 0
        @gameover_reason = :time
        @mode = :gameover
        stop_music
        sfx(:gameover)
        trace_event(:dead, { reason: :time, stage: @stage, score: @score })
      end

      sync_stats
      trace({
        scene: @mode,
        stage: @stage,
        px: @px.to_i,
        py: @py.to_i,
        sx: @sx.to_i,
        sy: @sy.to_i,
        hp: @hp,
        catches: @stage_catches,
        score: @score
      })

    when :stage_clear
      @stage_clear_timer -= 1
      if @stage_clear_timer <= 0 || ($bot_mode == :none && (btnp(1) || btnp(2)) && @stage_clear_timer < 80)
        @hp = @max_hp if @hp < @max_hp
        start_stage(@stage + 1)
        @mode = :play
      end
      sync_stats

    when :all_clear, :gameover
      if $bot_mode == :none && (btnp(1) || btnp(2) || btnp(:mouse_l))
        sfx(:confirm)
        return_to_title
        return
      end
      sync_stats
    end
  end

  def draw_lasso
    ox = @px + 8.0
    oy = @py + 7.0

    if @fx.hitstop > 0 && @lasso_hit_done
      line(ox, oy, @sx + 8.0, @sy + 8.0, 7, 3)
      line(ox, oy, @sx + 8.0, @sy + 8.0, 10, 1)
      circ(@sx + 8.0, @sy + 8.0, 9, 10)
      return
    end

    return unless @lasso_state == :windup || @lasso_state == :active

    reach = @boost_timer > 0 ? $cfg[:boost_reach] : $cfg[:lasso_reach]

    if @lasso_state == :windup
      circ(ox, oy, 4, 10)
      return
    end

    ext = lasso_extension_ratio
    cur_len = reach * (0.28 + ext * 0.72)

    ex = ox + @lasso_dir_x * cur_len
    ey = oy + @lasso_dir_y * cur_len

    col = @boost_timer > 0 ? 10 : 14
    line(ox, oy, ex, ey, 7, 3)
    line(ox, oy, ex, ey, col, 1)
    circ(ex, ey, 6, 7)
    circ(ex, ey, 5, col)
  end

  def draw_entities
    i = 0
    while i < @bells.size
      bl = @bells[i]
      bob = sin(@t * 0.14) * 2.0
      spr(:bell, bl[:x], bl[:y] + bob)
      i += 1
    end

    i = 0
    while i < @presents.size
      pr = @presents[i]
      rot = ((@t * 6) % 360).to_f * (pr[:vx] >= 0 ? 1.0 : -1.0)
      spr(:present, pr[:x], pr[:y], false, nil, rot)
      i += 1
    end

    i = 0
    while i < @snowballs.size
      b = @snowballs[i]
      spr(:snowball, b[:x] - 4.0, b[:y] - 4.0)
      i += 1
    end

    if @s_state != :warp_hidden
      if @s_inv_timer <= 0 || (@s_inv_timer / 3) % 2 == 0
        s_spr = if @s_state == :stunned
                  :santa_caught
                elsif !@s_on_ground
                  :santa_jump
                else
                  spr_id(:santa_run, (@s_anim / 8) % 2)
                end
        spr(s_spr, @sx, @sy, @s_facing_left)

        if @s_state == :throw_windup || @s_state == :warp_in
          print_text("!", @sx + 5, @sy - 10, 8, 8, 1.0, :left, 7)
        end
      end
    end

    draw_lasso

    if @inv_timer <= 0 || (@inv_timer / 4) % 2 == 0
      p_spr = if !@on_ground
                :kid_jump
              elsif @pvx.abs > 0.3
                spr_id(:kid_run, (@walk_anim / 7) % 2)
              else
                spr_id(:kid_idle, (@t / 20) % 2)
              end
      if @boost_timer > 0 && (@t / 4) % 2 == 0
        circ(@px + 8, @py + 8, 10, 10, 0.55)
      end
      spr(p_spr, @px, @py, @facing_left)

      if @lasso_state == :whiff
        print_text("...", @px + 1, @py - 9, 12, 8, 1.0, :left, 0)
      end
    end
  end

  def draw_hud
    rectfill(0, 0, 256, 22, 0, 0.78)
    line(0, 22, 256, 22, 6, 1, 0.5)

    print_text("ST #{@stage}/3", 4, 3, 10, 8, 1.0, :left, 0)
    i = 0
    while i < @max_hp
      hx = 4 + i * 10
      if i < @hp
        spr(:heart, hx, 12)
      else
        rectfill(hx + 1, 13, 6, 6, 5)
      end
      i += 1
    end

    cfg = $stage_configs[@stage]
    print_text("CATCH #{@stage_catches}/#{cfg[:target_catches]}", 128, 3, 7, 8, 1.0, :center, 0)
    if @boost_timer > 0
      print_text("SPEED UP!", 128, 12, 10, 8, 1.0, :center, 0)
    elsif @combo >= 2
      print_text("#{@combo} COMBO!", 128, 12, 14, 8, 1.0, :center, 0)
    end

    sec = (@stage_time + 59) / 60
    t_col = sec <= 10 && (@t / 8) % 2 == 0 ? 8 : 7
    print_text("TIME #{sec}", 252, 3, t_col, 8, 1.0, :right, 0)
    print_text("SC #{@score}", 252, 12, 10, 8, 1.0, :right, 0)

    if $bot_mode != :none && @mode == :play
      print_text("DEMO (TAP TO EXIT)", 128, 245, 14, 8, 0.85, :center, 0)
    end
  end

  def draw
    cls(1)
    bg(:christmas_night, fit: :cover, dim: 0.42)
    @fx.draw_snow
    @fx.apply_camera

    warp_warn = (@s_state == :warp_hidden && @s_state_timer < 14)
    draw_rooftops_shared(@t, @s_warp_idx, warp_warn)
    draw_entities
    @fx.draw_vfx

    camera(0, 0)
    draw_hud

    case @mode
    when :stage_clear
      rectfill(32, 92, 192, 68, 0, 0.82)
      rect(32, 92, 192, 68, 10, 2)
      print_text("STAGE #{@stage} CLEAR!", 128, 106, 10, 8, 1.0, :center, 0)
      print_text("SANTA ESCAPED TO NEXT ROOF!", 128, 124, 7, 8, 1.0, :center, 0)
      print_text("SCORE: #{@score}", 128, 140, 14, 8, 1.0, :center, 0)

    when :all_clear
      rectfill(24, 76, 208, 104, 0, 0.85)
      rect(24, 76, 208, 104, 10, 2)
      print_text("SANTA CAUGHT!", 128, 90, 10, 16, 1.0, :center, 0)
      print_text("MERRY CHRISTMAS!", 128, 114, 8, 8, 1.0, :center, 7)
      print_text("FINAL SCORE: #{@score}", 128, 132, 7, 8, 1.0, :center, 0)
      print_text("HI-SCORE: #{$high_score}", 128, 144, 10, 8, 1.0, :center, 0)
      print_text("PRESS Z FOR TITLE", 128, 162, 7, 8, 1.0, :center, 0)

    when :gameover
      rectfill(28, 80, 200, 96, 0, 0.85)
      rect(28, 80, 200, 96, 8, 2)
      msg = @gameover_reason == :time ? "TIME UP!" : "GAME OVER"
      print_text(msg, 128, 94, 8, 16, 1.0, :center, 0)
      print_text("SANTA GOT AWAY...", 128, 118, 7, 8, 1.0, :center, 0)
      print_text("SCORE: #{@score}  HI: #{$high_score}", 128, 134, 10, 8, 1.0, :center, 0)
      print_text("PRESS Z FOR TITLE", 128, 154, 7, 8, 1.0, :center, 0)
    end
  end
end

run TitleScene.new

__END__
@BG :christmas_night assets/catch_santa_bg.jpg

# Palette 1: Pajama Kid & Golden Bell
@PALETTE 1
1: #161428  # Deep night outline
C: #3B8BEB  # Pajama blue midtone
6: #88D4FF  # Pajama light highlight
D: #22549C  # Pajama shadow
8: #E8304A  # Nightcap red
2: #9C1830  # Nightcap dark red
F: #FFD4B2  # Warm skin
4: #A86442  # Hair & skin shadow
A: #FFE838  # Gold bell highlight
9: #E89C18  # Gold bell midtone

# Palette 2: Santa Claus, Present & Chimney
@PALETTE 2
1: #181020  # Deep outline
8: #F02838  # Santa crimson red
2: #981024  # Santa deep red shadow
7: #FFF8F0  # Snow white beard / fur trim
6: #CCD4E0  # Beard shadow
F: #FFC8A8  # Santa rosy cheek / skin
A: #FFE040  # Gold buckle / ribbon
9: #D88C18  # Gold shadow
4: #8E4432  # Brick red-brown
5: #582820  # Brick shadow
B: #28C858  # Present green
3: #107834  # Present dark green

@SPRITE :kid_idle 16x16 pal:1
.....11111......
....18888811....
...1888888877...
...1777777777...
...144FFFF441...
...14F1FF1F41...
...14FFFFFF41...
....11FFFF11....
....16CCCCD1....
...16CC6CCCD1...
...16CCCCCC11...
...11CDDDDC1....
....1CC11CC1....
....1CD11CD1....
....111..111....
................
---
................
.....11111......
....18888811....
...1888888877...
...1777777777...
...144FFFF441...
...14F1FF1F41...
...14FFFFFF41...
....11FFFF11....
....16CCCCD1....
...16CC6CCCD1...
...16CCCCCC11...
...11CDDDDC1....
....1CC11CC1....
....111..111....
................

@SPRITE :kid_run 16x16 pal:1
.....11111......
....18888811....
...1888888877...
...1777777777...
...144FFFF441...
...14F1FF1F41...
...14FFFFFF41...
....11FFFF11....
...16CCCCCD1....
..16CCC6CCCD1...
..111CCCCCC1....
....1CDDDDC1....
...1CC1..1CC1...
..111.....111...
................
................
---
.....11111......
....18888811....
...1888888877...
...1777777777...
...144FFFF441...
...14F1FF1F41...
...14FFFFFF41...
....11FFFF11....
....16CCCCD1....
...16CC6CCCD1...
...11CCCCCC11...
....1CDDDDC1....
.....1CC1CC1....
.....111.111....
................
................

@SPRITE :kid_jump 16x16 pal:1
.....11111......
....18888811....
...1888888877...
...1777777777...
...144FFFF441...
...14F1FF1F41...
...14FFFFFF41...
..1111FFFF1111..
.16CC6CCCC6CCD1.
..111CCCCCC111..
....1CDDDDC1....
...1CC1..1CC1...
...111....111...
................
................
................

@SPRITE :santa_run 16x16 pal:2
.....11111......
....18888811....
...1888888877...
...1777777777...
...17FF1F1F71...
...177FFFF771...
...1777777771...
...1877677781...
..188877778821..
..18811AA11821..
..177888888771..
...1122222211...
...1111..1111...
..1111....1111..
................
................
---
.....11111......
....18888811....
...1888888877...
...1777777777...
...17FF1F1F71...
...177FFFF771...
...1777777771...
...1877677781...
..188877778821..
..18811AA11821..
..177888888771..
...1122222211...
....11111111....
....111..111....
................
................

@SPRITE :santa_jump 16x16 pal:2
.....11111......
....18888811....
...1888888877...
...1777777777...
...17FF1F1F71...
...177FFFF771...
...1777777771...
.11187767778111.
.17888777788871.
..11811AA11811..
...1788888871...
...1122222211...
..1111....1111..
................
................
................

@SPRITE :santa_caught 16x16 pal:2
....1111111.....
...1888888811...
..188888888877..
...1777777777...
...17F1FF1F71...
...177F88F771...
...1777777771...
..1A87767778A1..
..1AA877778AA1..
..1881AAAA1821..
..177888888771..
...1122222211...
...111....111...
................
................
................

@SPRITE :snowball 8x8 pal:0
..1111..
.177771.
17777761
17777661
177766C1
17666CC1
.16CCC1.
..1111..

@SPRITE :present 16x16 pal:2
................
....111..111....
...1AA1111AA1...
....11AAAA11....
..11111AA11111..
..1BBBA7A8BBB1..
..1BBBA7A8BBB1..
..1111A7A81111..
..1BBBA7A8BB31..
..1BBBA7A8BB31..
..1BBBA7A8BB31..
..1333A9A83331..
..111111111111..
................
................
................

@SPRITE :bell 16x16 pal:1
................
......1111......
.....1AAAA1.....
....1AA77AA1....
....1AA7AAA1....
...1AA7AAAA91...
...1AAAAAAA91...
...1AAAAAAA91...
..1AAAAAAAA991..
..199999999991..
..11111AA11111..
......1991......
.......11.......
................
................
................

@SPRITE :heart 8x8 pal:0
.11..11.
18811881
18788881
18888881
.188881.
..1881..
...11...
........

@SPRITE :chimney 16x16 pal:2
1111111111111111
1777777777777771
1777667777677771
1111111111111111
.14445444454441.
.14445444454441.
.15555555555551.
.14544445444451.
.14544445444451.
.15555555555551.
.14445444454441.
.14445444454441.
.15555555555551.
.14544445444451.
.14544445444451.
.11111111111111.

@SFX :jump
wave:square freq:260->520 dur:0.09 env:decay vol:0.55

@SFX :step
wave:triangle freq:220->140 dur:0.05 env:decay vol:0.40

@SFX :lasso_throw
wave:triangle freq:360->780 dur:0.09 env:attack vol:0.55

@SFX :lasso_whiff
wave:saw freq:210->120 dur:0.13 env:drop vol:0.48

@SFX :catch_santa
wave:pulse freq:523->1046 dur:0.20 env:arp vol:0.75

@SFX :snowball
wave:noise freq:600->240 dur:0.08 env:decay vol:0.45

@SFX :present_drop
wave:square freq:300->180 dur:0.10 env:punch vol:0.50

@SFX :chimney
wave:triangle freq:420->180 dur:0.16 env:drop vol:0.55

@SFX :bell_get
wave:sine freq:880->1320 dur:0.14 env:arp vol:0.65

@SFX :player_hit
wave:noise freq:280->80 dur:0.22 env:drop vol:0.72

@SFX :confirm
wave:pulse freq:440->880 dur:0.12 env:decay vol:0.60

@SFX :stage_clear
wave:pulse freq:523->1046 dur:0.32 env:arp vol:0.70

@SFX :clear_fanfare
wave:square freq:523->1046 dur:0.50 env:arp vol:0.75

@SFX :gameover
wave:saw freq:330->110 dur:0.45 env:drop vol:0.68

@MUSIC :bgm
ch0: wave=pulse speed=8 e5 e5 e5 r e5 e5 e5 r e5 g5 c5 d5 e5 r r r f5 f5 f5 f5 f5 e5 e5 e5 e5 d5 d5 e5 d5 r g5 r
ch1: wave=triangle speed=8 c3 r g2 r c3 r g2 r c3 r g2 r c3 r g2 r f2 r c3 r c3 r g2 r d3 r g2 r g2 r g2 r
ch2: wave=noise speed=8 c5 r r c5 r r c5 r c5 r r c5 r r c5 r c5 r r c5 r r c5 r c5 r r c5 c5 r c5 r
