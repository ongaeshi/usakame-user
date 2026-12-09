# ==============================================================================
# 74. STAR DIVER DX
# ------------------------------------------------------------------------------
# 【06進化版】グレイズ近接倍率・3択ビルド勝率均衡・5ゾーン弾幕ボスを20シード統計で
# 磨き上げた縦スクロールSTG
# 256x256 / 1ファイル完結 / 16-bit @PALETTE / GPU加算発光 / 4ch動的BGM切替
#
# 【操作方法】
#   ← / → / ↑ / ↓  : 自機移動 (アップグレード選択時は ↑/↓/←/→)
#   Z / 左クリック : ショット (ホールド連射) / 決定
#   X / 右クリック : ノヴァボム (敵弾全消去＋全体攻撃)
# ==============================================================================

config(
  width: 256,
  height: 256,
  scale: 2.0,
  title: "74. STAR DIVER DX",
  save_id: "star_diver_dx",
  save_salt: "p6g74sdx"
)

# --- CLI Test & Debug Hooks ---
$scene_arg = arg(:scene, :title)
$stage_arg = arg(:stage, 1)
$bot_mode  = arg(:bot, :none)     # :none | :idle | :mash | :human
$god_mode  = arg(:god, false)
$build_arg = arg(:build, :none)   # :none | :spread | :rapid | :drone | :laser | :graze_up

# --- Shallow Config Tables ---
$cfg = {
  w: 256,
  h: 256,
  min_x: 12.0,
  max_x: 244.0,
  min_y: 26.0,
  max_y: 242.0,
  player_spd: 2.8,
  hitbox_r: 3.2,
  graze_r: 17.5,
  hp_start: 4,
  hp_max: 5,
  bombs_start: 2,
  bombs_max: 3,
  inv_frames: 54,
  bomb_inv_frames: 28,
  base_fire_cd: 8,
  min_fire_cd: 4,
  graze_mult_max: 5.0,
  graze_mult_step: 0.22,
  graze_gauge_step: 10.0,
  graze_decay_delay: 110,
  graze_decay_rate: 0.012,
  overdrive_frames: 180,
  wave_goal_base: 10,
  wave_goal_step: 2,
  spawn_cd_base: 22,
  spawn_cd_min: 12,
  hitstop_hurt: 4,
  hitstop_boss: 5,
  hitstop_bomb: 3
}

$zones = [
  { name: "NEON CITY",    bg: :city,     tint: [165, 200, 255], scale: 1.00, boss_hp: 30 },
  { name: "PEAK RIDGE",   bg: :mountain, tint: [255, 185, 140], scale: 1.12, boss_hp: 44 },
  { name: "STRATOSPHERE", bg: :sky,      tint: [205, 238, 255], scale: 1.24, boss_hp: 58 },
  { name: "DEEP SPACE",   bg: :space,    tint: [200, 175, 255], scale: 1.36, boss_hp: 74 },
  { name: "CYBER CORE",   bg: :cyber,    tint: [130, 250, 240], scale: 1.50, boss_hp: 90 }
]

$enemy_specs = {
  scout:   { hp: 1, spd: 1.35, r: 8.0,  score: 80,  shoot_cd: 0 },
  shooter: { hp: 2, spd: 0.92, r: 8.5,  score: 120, shoot_cd: 58, bspd: 2.05 },
  weaver:  { hp: 2, spd: 1.02, r: 8.5,  score: 150, shoot_cd: 68, bspd: 1.80 },
  heavy:   { hp: 4, spd: 0.62, r: 10.5, score: 220, shoot_cd: 72, bspd: 1.90 }
}

$upgrades = [
  { id: :spread,   title: "SPREAD +1",   desc: "左右に拡散ショットを追加",     col: 12 },
  { id: :rapid,    title: "RAPID FIRE",  desc: "ショットの発射間隔を短縮",     col: 10 },
  { id: :drone,    title: "OPT DRONE",   desc: "自動で弾を撃つ子機を追加",     col: 11 },
  { id: :laser,    title: "PIERCE BOLT", desc: "威力+1＆敵を貫通する弾へ",     col: 8 },
  { id: :graze_up, title: "GRAZE CORE",  desc: "かすり範囲拡大＆ゲージ+35%",   col: 14 },
  { id: :repair,   title: "REPAIR+NOVA", desc: "HPを2回復＆ノヴァボム+1",      col: 9 }
]

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$frame = 0
$score = 0
$best_score = save_get("best_score", 0).to_i
$best_graze = save_get("best_graze", 0).to_i
$survived_frames = 0
$hits_taken = 0
$kills = 0
$graze_count = 0
$graze_mult = 1.0
$zone_reached = 1
$bosses_killed = 0
$bombs_used = 0
$total_spawned = 0
$peak_score = 0
$peak_survived = 0

$px = 128.0
$py = 204.0
$hp = $cfg[:hp_start]
$max_hp = $cfg[:hp_max]

# --- Verification & Balance Hooks ---
def uk_verify
  raise "Invalid screen size" if $cfg[:w] != 256 || $cfg[:h] != 256
  raise "Invalid HP: #{$hp}" if $hp < 0 || $hp > $max_hp
  raise "Negative score: #{$score}" if $score < 0
  if $px < 0.0 || $px > 256.0 || $py < 0.0 || $py > 256.0
    raise "Player out of bounds: (#{$px}, #{$py})"
  end
  if $graze_mult < 1.0 || $graze_mult > ($cfg[:graze_mult_max] + 0.01)
    raise "Invalid graze_mult: #{$graze_mult}"
  end
  if $zone_reached < 1 || $zone_reached > $zones.size
    raise "Invalid zone_reached: #{$zone_reached}"
  end
  true
end

def check_balance
  return false if $scene == :play && $frame > 180 && $total_spawned == 0
  best_s = $score > $peak_score ? $score : $peak_score
  best_f = $survived_frames > $peak_survived ? $survived_frames : $peak_survived
  {
    score: best_s,
    survived_frames: best_f,
    hits: $hits_taken,
    kills: $kills,
    graze_count: $graze_count,
    zone_reached: $zone_reached,
    bosses_killed: $bosses_killed,
    bombs_used: $bombs_used
  }
end

# --- Math Helpers ---
def clamp_v(v, lo, hi)
  return lo if v < lo
  return hi if v > hi
  v
end

def dist_sq(x1, y1, x2, y2)
  dx = x2 - x1
  dy = y2 - y1
  dx * dx + dy * dy
end

def point_in_rect?(px, py, rx, ry, rw, rh)
  px >= rx && px <= (rx + rw) && py >= ry && py <= (ry + rh)
end

# --- Effect System ---
class EffectSystem
  attr_accessor :shake_timer, :shake_power, :hitstop, :flash_timer, :flash_col

  def initialize
    @particles = []
    @rings = []
    @popups = []
    @shake_timer = 0
    @shake_max = 1
    @shake_power = 0.0
    @hitstop = 0
    @flash_timer = 0
    @flash_col = 7
  end

  def shake(power, frames)
    if power >= @shake_power || @shake_timer <= 0
      @shake_power = power.to_f
      @shake_max = frames > 0 ? frames : 1
    end
    @shake_timer = frames if frames > @shake_timer
  end

  def stop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def flash(frames, col = 7)
    if frames >= @flash_timer
      @flash_timer = frames
      @flash_col = col
    end
  end

  def burst(x, y, count, col, spd = 2.6, life = 16, glow = true)
    i = 0
    while i < count
      ang = rand() * Math::PI * 2.0
      v = (0.3 + rand() * 0.75) * spd
      ml = life + rand(8)
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * v, vy: sin(ang) * v,
        life: ml, max_life: ml,
        col: (i % 4 == 0 ? 7 : col), size: rand(2) + 1, glow: glow
      }
      i += 1
    end
  end

  def ring(x, y, max_r, col, spd = 3.2)
    @rings << { x: x.to_f, y: y.to_f, r: 2.0, max_r: max_r.to_f, col: col, spd: spd }
  end

  def popup(x, y, text, col = 7)
    @popups << { x: clamp_v(x.to_f, 36.0, 220.0), y: clamp_v(y.to_f, 28.0, 230.0), vy: -0.7, life: 32, text: text, col: col }
  end

  def update
    @shake_timer -= 1 if @shake_timer > 0
    @flash_timer -= 1 if @flash_timer > 0
    i = 0
    while i < @particles.size
      p = @particles[i]
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vx] *= 0.95
      p[:vy] *= 0.95
      p[:life] -= 1
      i += 1
    end
    @particles.reject! { |p| p[:life] <= 0 }

    i = 0
    while i < @rings.size
      @rings[i][:r] += @rings[i][:spd]
      i += 1
    end
    @rings.reject! { |r| r[:r] >= r[:max_r] }

    i = 0
    while i < @popups.size
      pp = @popups[i]
      pp[:y] += pp[:vy]
      pp[:life] -= 1
      i += 1
    end
    @popups.reject! { |pp| pp[:life] <= 0 }
  end

  def shake_offset
    return [0.0, 0.0] if @shake_timer <= 0
    decay = @shake_timer.to_f / @shake_max.to_f
    amp = @shake_power * decay
    [(rand() * 2.0 - 1.0) * amp, (rand() * 2.0 - 1.0) * amp]
  end

  def draw_glow
    i = 0
    while i < @rings.size
      r = @rings[i]
      circ(r[:x].to_i, r[:y].to_i, r[:r].to_i, r[:col])
      i += 1
    end
    i = 0
    while i < @particles.size
      p = @particles[i]
      if p[:glow]
        al = p[:life].to_f / p[:max_life].to_f
        rectfill(p[:x].to_i, p[:y].to_i, p[:size] + 1, p[:size] + 1, p[:col], al * 0.75)
      end
      i += 1
    end
  end

  def draw
    i = 0
    while i < @rings.size
      r = @rings[i]
      circ(r[:x].to_i, r[:y].to_i, r[:r].to_i, r[:col])
      i += 1
    end
    i = 0
    while i < @particles.size
      p = @particles[i]
      if p[:size] <= 1
        pset(p[:x].to_i, p[:y].to_i, p[:col])
      else
        rectfill(p[:x].to_i, p[:y].to_i, p[:size], p[:size], p[:col])
      end
      i += 1
    end
    i = 0
    while i < @popups.size
      pp = @popups[i]
      print_text(pp[:text], pp[:x].to_i, pp[:y].to_i, pp[:col], 8, 1.0, :center, 0)
      i += 1
    end
  end
end

# --- Title Scene ---
class TitleScene
  def initialize
    $scene = :title
    @t = 0
    @stars = []
    i = 0
    while i < 36
      @stars << { x: rand(256), y: rand(256), spd: 0.4 + rand() * 1.6, col: (i % 3 == 0 ? 7 : (i % 2 == 0 ? 12 : 13)) }
      i += 1
    end
    stop_music
  end

  def update
    @t += 1
    i = 0
    while i < @stars.size
      s = @stars[i]
      s[:y] += s[:spd]
      if s[:y] >= 256.0
        s[:y] = 0.0
        s[:x] = rand(256)
      end
      i += 1
    end

    if $scene_arg == :play
      $scene_arg = :none
      run GameScene.new
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if point_in_rect?(mx, my, 36, 174, 86, 26)
        $bot_mode = :none
        sfx(:confirm)
        run GameScene.new
        return
      elsif point_in_rect?(mx, my, 134, 174, 86, 26)
        $bot_mode = :human
        sfx(:select)
        run GameScene.new
        return
      end
    end

    if btnp(1)
      $bot_mode = :none
      sfx(:confirm)
      run GameScene.new
    elsif btnp(2)
      $bot_mode = :human
      sfx(:select)
      run GameScene.new
    end
  end

  def draw
    cls(0)
    z = $zones[(@t / 150) % $zones.size]
    bg(z[:bg], dim: 0.42, tint: z[:tint], scroll_y: -@t * 0.9, mirror_y: true)

    i = 0
    while i < @stars.size
      s = @stars[i]
      pset(s[:x].to_i, s[:y].to_i, s[:col])
      i += 1
    end

    # Ship preview with thruster glow
    sx = 128 + (sin(@t * 0.05) * 14).to_i
    sy = 148 + (cos(@t * 0.07) * 4).to_i
    blend(:add)
    circfill(sx, sy + 10, 4 + (@t % 3), 12, 0.55)
    blend(:normal)
    spr(:ship, sx - 8, sy - 8)

    # Title Header
    rectfill(22, 20, 212, 44, 0, 0.85)
    rect(22, 20, 212, 44, 12)
    print_text("STAR DIVER DX", 128, 27, 10, 16, 1.0, :center, 0)
    print_text("GRAZE & BUILD VERTICAL STG", 128, 49, 12, 8, 1.0, :center, 0)

    # Info Box
    rectfill(22, 72, 212, 58, 0, 0.78)
    rect(22, 72, 212, 58, 5)
    print_text("ARROWS: MOVE  Z/CLICK: FIRE", 128, 80, 7, 8, 1.0, :center, 0)
    print_text("X/R-CLICK: NOVA  SKIM BULLETS!", 128, 94, 14, 8, 1.0, :center, 0)
    if $best_score > 0
      print_text("BEST:#{$best_score}  GRAZE:#{$best_graze}", 128, 110, 11, 8, 1.0, :center, 0)
    else
      print_text("5 ZONES - 3-CHOICE BUILDS", 128, 110, 10, 8, 1.0, :center, 0)
    end

    # Touch / Mouse Buttons: [ PLAY ] and [ AUTO DEMO ]
    mx = mouse_x
    my = mouse_y
    play_hov = point_in_rect?(mx, my, 36, 174, 86, 26)
    demo_hov = point_in_rect?(mx, my, 134, 174, 86, 26)

    rectfill(36, 174, 86, 26, play_hov ? 12 : 1, 0.9)
    rect(36, 174, 86, 26, 10)
    print_text("PLAY", 79, 183, 10, 8, 1.0, :center, 0)

    rectfill(134, 174, 86, 26, demo_hov ? 2 : 1, 0.9)
    rect(134, 174, 86, 26, 14)
    print_text("AUTO DEMO", 177, 183, 14, 8, 1.0, :center, 0)

    print_text("Z:PLAY  X:DEMO  TAP BUTTONS", 128, 216, 6, 8, 1.0, :center, 0)
  end
end

# --- Game Scene ---
class GameScene
  def initialize
    $scene = :play
    $frame = 0
    $score = 0
    $survived_frames = 0
    $hits_taken = 0
    $kills = 0
    $graze_count = 0
    $graze_mult = 1.0
    $bosses_killed = 0
    $bombs_used = 0
    $total_spawned = 0

    @t = 0
    @fx = EffectSystem.new
    @glow_surf = create_surface(256, 256, :gpu)
    clear_surface(@glow_surf, nil)

    @px = 128.0
    @py = 204.0
    $px = @px
    $py = @py
    @hp = $cfg[:hp_start]
    @max_hp = $cfg[:hp_max]
    $hp = @hp
    $max_hp = @max_hp
    @bombs = $cfg[:bombs_start]
    @inv = 0

    @shot_cd = 0
    @spread_lvl = 1
    @rapid_lvl = 0
    @power_lvl = 1
    @drones = 0
    @graze_lvl = 0

    @graze_gauge = 0.0
    @graze_idle_timer = 0
    @overdrive_timer = 0

    @zone_idx = clamp_v($stage_arg - 1, 0, $zones.size - 1)
    $zone_reached = @zone_idx + 1
    @wave_kills = 0
    @wave_goal = $cfg[:wave_goal_base] + @zone_idx * $cfg[:wave_goal_step]
    @boss_active = false
    @boss_phase_t = 0

    @bullets = []
    @ebullets = []
    @enemies = []
    @gems = []
    @spawn_cd = 12

    @choosing = false
    @choices = []
    @choice_idx = 0
    @dead = false
    @dead_timer = 0
    @victory = false

    # Bot state
    @bot_timer = 0
    @bot_vx = 0.0
    @bot_vy = 0.0
    @bot_fire = false
    @bot_bomb = false
    @bot_miss = false

    # Apply forced build archetype if requested via CLI (e.g. build=spread)
    apply_cli_build if $build_arg != :none

    music(:stage_bgm)
  end

  def apply_cli_build
    if $build_arg == :spread
      @spread_lvl = 2
    elsif $build_arg == :rapid
      @rapid_lvl = 2
    elsif $build_arg == :drone
      @drones = 2
    elsif $build_arg == :laser
      @power_lvl = 2
    elsif $build_arg == :graze_up
      @graze_lvl = 2
    end
  end

  def free_surfaces
    free_surface(@glow_surf) if @glow_surf
    @glow_surf = nil
  end

  def return_to_title
    free_surfaces
    stop_music
    $bot_mode = :none
    run TitleScene.new
  end

  # --- Human-like / Idle / Mash Bot Input ---
  def update_bot_input
    return if $bot_mode == :none
    if $bot_mode == :idle
      @bot_vx = 0.0
      @bot_vy = 0.0
      @bot_fire = false
      @bot_bomb = false
      return
    end
    if $bot_mode == :mash
      # Aimless horizontal oscillation + mashing fire & wasting bombs
      @bot_vx = ((@t / 24) % 2 == 0) ? 1.0 : -1.0
      @bot_vy = 0.0
      @bot_fire = (@t % 10 < 3)
      @bot_bomb = (@t % 90 == 15)
      return
    end

    # :human bot: 6-9F decision cadence, 12% miss rate, threat avoidance + graze seeking
    @bot_timer -= 1
    if @bot_timer <= 0
      @bot_timer = 6 + rand(4)
      if rand(100) < 12
        @bot_miss = true
        return
      end
      @bot_miss = false

      # Threat repulsion from nearby bullets & enemies
      rep_x = 0.0
      rep_y = 0.0
      danger_close = 0
      i = 0
      while i < @ebullets.size
        eb = @ebullets[i]
        # Reaction delay: ignore newly spawned bullets (< 10 frames old)
        if eb[:age] >= 10
          dx = @px - eb[:x]
          dy = @py - eb[:y]
          d2 = dx * dx + dy * dy
          if d2 < 26.0 * 26.0
            danger_close += 1
          end
          if d2 < 48.0 * 48.0 && d2 > 0.5
            d = sqrt(d2)
            w = (48.0 - d) / 48.0
            rep_x += (dx / d) * w * 3.0
            rep_y += (dy / d) * w * 2.0
          elsif d2 >= 48.0 * 48.0 && d2 < 78.0 * 78.0 && !eb[:grazed] && @overdrive_timer <= 0
            # Slight graze attraction when safe
            d = sqrt(d2)
            rep_x -= (dx / d) * 0.25
          end
        end
        i += 1
      end

      i = 0
      while i < @enemies.size
        e = @enemies[i]
        dx = @px - e[:x]
        dy = @py - e[:y]
        d2 = dx * dx + dy * dy
        if d2 < 44.0 * 44.0 && d2 > 0.5
          d = sqrt(d2)
          w = (44.0 - d) / 44.0
          rep_x += (dx / d) * w * 2.6
          rep_y += (dy / d) * w * 1.8
        end
        i += 1
      end

      # Target alignment with highest priority enemy/boss in lower-mid dodge band
      tx = 128.0
      ty = 204.0
      if @enemies.size > 0
        best_e = @enemies[0]
        i = 1
        while i < @enemies.size
          if @enemies[i][:y] > best_e[:y] && @enemies[i][:y] < 195.0
            best_e = @enemies[i]
          end
          i += 1
        end
        tx = best_e[:x]
      elsif @gems.size > 0 && @gems[0][:y] > 140.0
        tx = @gems[0][:x]
      end

      goal_x = clamp_v((tx - @px) * 0.055, -1.0, 1.0)
      goal_y = clamp_v((ty - @py) * 0.055, -1.0, 1.0)

      vx = goal_x + rep_x
      vy = goal_y + rep_y
      # Soft arena center pull to avoid corner trap
      vx += (128.0 - @px) * 0.008
      vy += (204.0 - @py) * 0.012

      mag = sqrt(vx * vx + vy * vy)
      if mag > 0.12
        @bot_vx = clamp_v(vx / mag, -1.0, 1.0)
        @bot_vy = clamp_v(vy / mag, -1.0, 1.0)
      else
        @bot_vx = 0.0
        @bot_vy = 0.0
      end

      @bot_fire = true
      @bot_bomb = (@bombs > 0 && danger_close >= 2 && @inv <= 0)
    end
  end

  def open_upgrade_choice
    @choosing = true
    @ebullets.clear
    @gems.each { |g| g[:magnet] = true }
    stop_music
    music(:stage_bgm)

    # Fisher-Yates pick 3 distinct upgrades
    pool = []
    i = 0
    while i < $upgrades.size
      pool << $upgrades[i]
      i += 1
    end
    i = pool.size - 1
    while i > 0
      j = rand(i + 1)
      tmp = pool[i]
      pool[i] = pool[j]
      pool[j] = tmp
      i -= 1
    end
    @choices = [pool[0], pool[1], pool[2]]
    @choice_idx = 0
  end

  def apply_upgrade(u)
    if u[:id] == :spread
      @spread_lvl += 1 if @spread_lvl < 3
    elsif u[:id] == :rapid
      @rapid_lvl += 1 if @rapid_lvl < 3
    elsif u[:id] == :drone
      @drones += 1 if @drones < 2
    elsif u[:id] == :laser
      @power_lvl += 1 if @power_lvl < 3
    elsif u[:id] == :graze_up
      @graze_lvl += 1 if @graze_lvl < 3
    elsif u[:id] == :repair
      @hp = clamp_v(@hp + 2, 0, @max_hp)
      $hp = @hp
      @bombs = clamp_v(@bombs + 1, 0, $cfg[:bombs_max])
    end

    trace_event(:upgrade, { id: u[:id], zone: @zone_idx + 1 })
    sfx(:powerup)
    @choosing = false
    @zone_idx = (@zone_idx + 1) % $zones.size
    $zone_reached = @zone_idx + 1 if (@zone_idx + 1) > $zone_reached
    @wave_kills = 0
    @wave_goal += $cfg[:wave_goal_step]
    @spawn_cd = 10
    @fx.flash(4, 12)
    @fx.popup(128.0, 120.0, $zones[@zone_idx][:name], 10)
  end

  def spawn_enemy
    r = rand(100)
    kind = if r < 38
             :scout
           elsif r < 66
             :shooter
           elsif r < 86
             :weaver
           else
             :heavy
           end
    spec = $enemy_specs[kind]
    sc = $zones[@zone_idx][:scale]
    hp = (spec[:hp] * sc).to_i
    hp = 1 if hp < 1
    sx = 20.0 + rand() * 216.0
    vx = if kind == :scout
           clamp_v((@px - sx) * 0.012, -1.3, 1.3)
         elsif kind == :weaver
           (rand(2) == 0 ? 1.4 : -1.4)
         else
           (rand() - 0.5) * 1.1
         end

    @enemies << {
      x: sx, y: -14.0,
      vx: vx, vy: spec[:spd] * (0.95 + sc * 0.08),
      hp: hp, max_hp: hp, kind: kind,
      cd: 22 + rand(30), boss: false, age: 0, flash: 0
    }
    $total_spawned += 1
  end

  def spawn_boss
    @boss_active = true
    @boss_phase_t = 0
    z = $zones[@zone_idx]
    hp = z[:boss_hp]
    @enemies << {
      x: 128.0, y: -24.0, vx: 1.15, vy: 0.9,
      hp: hp, max_hp: hp, kind: :boss, cd: 28, boss: true, age: 0, flash: 0
    }
    $total_spawned += 1
    trace_event(:boss_spawn, { zone: @zone_idx + 1 })
    @fx.popup(128.0, 96.0, "WARNING: GUARDIAN!", 8)
    sfx(:boss_warn)
    music(:boss_bgm)
  end

  def fire_player
    rate = $cfg[:base_fire_cd] - @rapid_lvl * 2
    rate -= 2 if @overdrive_timer > 0
    rate = $cfg[:min_fire_cd] if rate < $cfg[:min_fire_cd]
    @shot_cd = rate

    pierce = @power_lvl > 1 ? (@power_lvl - 1) : 0
    col = @overdrive_timer > 0 ? 10 : (@power_lvl > 1 ? 14 : 12)
    @bullets << { x: @px, y: @py - 9.0, vx: 0.0, vy: -6.2, dmg: @power_lvl, pierce: pierce, col: col, hit_ids: [] }

    if @spread_lvl >= 2
      @bullets << { x: @px - 6.0, y: @py - 6.0, vx: -1.15, vy: -5.6, dmg: 1, pierce: 0, col: 12, hit_ids: [] }
      @bullets << { x: @px + 6.0, y: @py - 6.0, vx: 1.15, vy: -5.6, dmg: 1, pierce: 0, col: 12, hit_ids: [] }
    end
    if @spread_lvl >= 3
      @bullets << { x: @px - 8.0, y: @py - 4.0, vx: -2.2, vy: -5.2, dmg: 1, pierce: 0, col: 12, hit_ids: [] }
      @bullets << { x: @px + 8.0, y: @py - 4.0, vx: 2.2, vy: -5.2, dmg: 1, pierce: 0, col: 12, hit_ids: [] }
    end
    if @drones >= 1
      @bullets << { x: @px - 17.0, y: @py - 2.0, vx: 0.0, vy: -5.8, dmg: 1, pierce: 0, col: 11, hit_ids: [] }
    end
    if @drones >= 2
      @bullets << { x: @px + 17.0, y: @py - 2.0, vx: 0.0, vy: -5.8, dmg: 1, pierce: 0, col: 11, hit_ids: [] }
    end
    sfx(:shoot, -1, 0.45)
  end

  def trigger_bomb
    return if @bombs <= 0
    @bombs -= 1
    $bombs_used += 1
    @inv = $cfg[:bomb_inv_frames]
    trace_event(:bomb, { zone: @zone_idx + 1, cleared: @ebullets.size })

    # Convert enemy bullets into score gems!
    i = 0
    while i < @ebullets.size
      eb = @ebullets[i]
      if @gems.size < 40
        @gems << { x: eb[:x], y: eb[:y], vx: (rand() - 0.5) * 0.6, vy: -0.8, magnet: true, life: 240 }
      end
      i += 1
    end
    @ebullets.clear

    @fx.flash(6, 7)
    @fx.shake(5.0, 14)
    @fx.stop($cfg[:hitstop_bomb])
    @fx.ring(@px, @py, 150.0, 12, 8.0)
    sfx(:bomb)

    i = 0
    while i < @enemies.size
      e = @enemies[i]
      e[:hp] -= (e[:boss] ? 8 : 14)
      e[:flash] = 6
      @fx.burst(e[:x], e[:y], 8, 10, 2.6, 14)
      i += 1
    end
  end

  def register_graze(eb)
    eb[:grazed] = true
    $graze_count += 1
    @graze_idle_timer = 0
    $graze_mult = clamp_v($graze_mult + $cfg[:graze_mult_step], 1.0, $cfg[:graze_mult_max])

    gauge_gain = $cfg[:graze_gauge_step] * (1.0 + @graze_lvl * 0.35)
    @graze_gauge += gauge_gain
    if @graze_gauge >= 100.0
      @graze_gauge -= 100.0
      if @bombs < $cfg[:bombs_max]
        @bombs += 1
        @fx.popup(@px, @py - 14.0, "NOVA +1!", 10)
      else
        @overdrive_timer = $cfg[:overdrive_frames]
        @fx.popup(@px, @py - 14.0, "OVERDRIVE!", 14)
      end
      sfx(:powerup, -1, 0.75)
    end

    pts = (25 * $graze_mult).to_i
    add_score(pts)
    @fx.burst((@px + eb[:x]) * 0.5, (@py + eb[:y]) * 0.5, 4, 14, 2.2, 10)
    trace_event(:graze, { mult: $graze_mult.round(2) })
    sfx(:graze, -1, 0.55, 0.9 + ($graze_mult - 1.0) * 0.15)
  end

  def add_score(pts)
    $score += pts
    $peak_score = $score if $score > $peak_score
    if $score > $best_score
      $best_score = $score
      save_set("best_score", $best_score)
    end
    if $graze_count > $best_graze
      $best_graze = $graze_count
      save_set("best_graze", $best_graze)
    end
  end

  def damage_player
    return if $god_mode || @inv > 0
    @hp -= 1
    $hp = @hp
    @inv = $cfg[:inv_frames]
    $hits_taken += 1
    $graze_mult = clamp_v($graze_mult * 0.65, 1.0, $cfg[:graze_mult_max])
    trace_event(:hit, { hp: @hp, zone: @zone_idx + 1 })

    @fx.burst(@px, @py, 14, 8, 2.8, 18)
    @fx.shake(4.2, 10)
    @fx.flash(5, 8)
    @fx.stop($cfg[:hitstop_hurt])
    sfx(:player_hit)

    if @hp <= 0
      @dead = true
      @dead_timer = 0
      trace_event(:dead, { frame: @t, score: $score, zone: @zone_idx + 1 })
      sfx(:gameover)
      stop_music
    end
  end

  def update
    @t += 1
    $frame = @t

    # Corner [MENU] / [DEMO] button click check
    if btnp(:mouse_l)
      if point_in_rect?(mouse_x, mouse_y, 204, 2, 50, 15)
        return_to_title
        return
      end
    end

    if @fx.hitstop > 0
      @fx.hitstop -= 1
      @fx.update
      return
    end

    if @dead
      @dead_timer += 1
      @fx.update
      if @dead_timer > 30
        if $bot_mode != :none
          free_surfaces
          run GameScene.new
          return
        elsif btnp(1) || btnp(2) || btnp(:mouse_l)
          free_surfaces
          run GameScene.new
          return
        end
      end
      return
    end

    if @choosing
      if $bot_mode != :none
        if @t % 20 == 0
          apply_upgrade(@choices[rand(3)])
        end
        return
      end
      @choice_idx = (@choice_idx - 1) % 3 if btnp(:left) || btnp(:up)
      @choice_idx = (@choice_idx + 1) % 3 if btnp(:right) || btnp(:down)
      if btnp(:mouse_l)
        my = mouse_y
        i = 0
        while i < 3
          cy = 72 + i * 48
          if my >= cy && my <= cy + 40
            apply_upgrade(@choices[i])
            return
          end
          i += 1
        end
      elsif btnp(1) || btnp(2)
        apply_upgrade(@choices[@choice_idx])
      end
      return
    end

    $survived_frames += 1
    $peak_survived = $survived_frames if $survived_frames > $peak_survived

    update_bot_input if $bot_mode != :none

    @inv -= 1 if @inv > 0
    @shot_cd -= 1 if @shot_cd > 0
    @overdrive_timer -= 1 if @overdrive_timer > 0

    @graze_idle_timer += 1
    if @graze_idle_timer > $cfg[:graze_decay_delay] && $graze_mult > 1.0
      $graze_mult = clamp_v($graze_mult - $cfg[:graze_decay_rate], 1.0, $cfg[:graze_mult_max])
    end

    # Movement
    spd = $cfg[:player_spd]
    if $bot_mode != :none
      @px += @bot_vx * spd
      @py += @bot_vy * spd
    else
      @px -= spd if btn(:left)
      @px += spd if btn(:right)
      @py -= spd if btn(:up)
      @py += spd if btn(:down)
    end
    @px = clamp_v(@px, $cfg[:min_x], $cfg[:max_x])
    @py = clamp_v(@py, $cfg[:min_y], $cfg[:max_y])
    $px = @px
    $py = @py

    # Fire & Bomb
    want_fire = $bot_mode != :none ? @bot_fire : (btn(1) || btn(:mouse_l))
    if want_fire && @shot_cd <= 0
      fire_player
    end

    want_bomb = $bot_mode != :none ? @bot_bomb : (btnp(2) || btnp(:mouse_r))
    if want_bomb && @bombs > 0
      trigger_bomb
      @bot_bomb = false
    end

    # Update player bullets
    i = 0
    while i < @bullets.size
      b = @bullets[i]
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      i += 1
    end
    @bullets.reject! { |b| b[:y] < -12.0 || b[:x] < -12.0 || b[:x] > 268.0 || b[:y] > 270.0 }

    # Enemy spawner (eliminate dead time)
    unless @boss_active
      @spawn_cd = 6 if @enemies.empty? && @spawn_cd > 6
      @spawn_cd -= 1
      if @spawn_cd <= 0
        if @wave_kills >= @wave_goal
          spawn_boss
        else
          spawn_enemy
          cd = $cfg[:spawn_cd_base] - @zone_idx * 3
          cd = $cfg[:spawn_cd_min] if cd < $cfg[:spawn_cd_min]
          @spawn_cd = cd
        end
      end
    end

    # Update enemies & collisions
    graze_r = $cfg[:graze_r] + @graze_lvl * 3.0
    i = 0
    while i < @enemies.size
      e = @enemies[i]
      e[:age] += 1
      e[:flash] -= 1 if e[:flash] > 0

      if e[:boss]
        @boss_phase_t += 1
        e[:y] = lerp_v_step(e[:y], 48.0, 0.8) if e[:y] < 48.0
        e[:x] += e[:vx]
        e[:vx] = -e[:vx] if e[:x] < 32.0 || e[:x] > 224.0
        e[:cd] -= 1
        if e[:cd] <= 0
          sc = $zones[@zone_idx][:scale]
          bspd = 1.9 + @zone_idx * 0.16
          pat = (@boss_phase_t / 150) % 3
          if pat == 0
            # Aimed 3-way fan
            e[:cd] = clamp_v((34 - @zone_idx * 2), 22, 34)
            base_ang = atan2(@py - e[:y], @px - e[:x])
            a = -1
            while a <= 1
              ang = base_ang + a * 0.28
              @ebullets << { x: e[:x], y: e[:y] + 10.0, vx: cos(ang) * bspd, vy: sin(ang) * bspd, grazed: false, age: 0, col: 8 }
              a += 1
            end
          elsif pat == 1
            # Spiral 6-way burst
            e[:cd] = clamp_v((30 - @zone_idx * 2), 20, 30)
            base_ang = @boss_phase_t * 0.12
            k = 0
            while k < 6
              ang = base_ang + k * (Math::PI * 2.0 / 6.0)
              @ebullets << { x: e[:x], y: e[:y] + 6.0, vx: cos(ang) * (bspd * 0.85), vy: sin(ang) * (bspd * 0.85), grazed: false, age: 0, col: 14 }
              k += 1
            end
          else
            # Sweeping curtain
            e[:cd] = 24
            a = -2
            while a <= 2
              ang = Math::PI * 0.5 + a * 0.24 + sin(@boss_phase_t * 0.08) * 0.2
              @ebullets << { x: e[:x], y: e[:y] + 12.0, vx: cos(ang) * (bspd * 0.92), vy: sin(ang) * (bspd * 0.92), grazed: false, age: 0, col: 9 }
              a += 1
            end
          end
        end
      else
        e[:x] += e[:vx]
        e[:y] += e[:vy]
        e[:vx] = -e[:vx] if e[:x] < 14.0 || e[:x] > 242.0
        if e[:kind] == :weaver && e[:age] % 32 == 0
          e[:vx] = -e[:vx]
        end

        spec = $enemy_specs[e[:kind]]
        if spec[:shoot_cd] > 0 && e[:y] > 16.0 && e[:y] < 190.0
          e[:cd] -= 1
          if e[:cd] <= 0
            e[:cd] = spec[:shoot_cd]
            bspd = spec[:bspd] * (0.95 + $zones[@zone_idx][:scale] * 0.08)
            if e[:kind] == :shooter
              dx = @px - e[:x]
              dy = @py - e[:y]
              d = sqrt(dx * dx + dy * dy)
              if d > 1.0
                @ebullets << { x: e[:x], y: e[:y] + 6.0, vx: dx / d * bspd, vy: dy / d * bspd, grazed: false, age: 0, col: 8 }
              end
            elsif e[:kind] == :weaver
              a = -1
              while a <= 1
                ang = Math::PI * 0.5 + a * 0.42
                @ebullets << { x: e[:x], y: e[:y] + 6.0, vx: cos(ang) * bspd, vy: sin(ang) * bspd, grazed: false, age: 0, col: 14 }
                a += 1
              end
            elsif e[:kind] == :heavy
              a = -1
              while a <= 1
                ang = Math::PI * 0.5 + a * 0.3
                @ebullets << { x: e[:x], y: e[:y] + 8.0, vx: cos(ang) * bspd, vy: sin(ang) * bspd, grazed: false, age: 0, col: 9 }
                a += 1
              end
            end
          end
        end
      end

      # Player bullets vs enemy
      hit_r = e[:boss] ? 16.0 : $enemy_specs[e[:kind]][:r]
      hit_r2 = hit_r * hit_r
      j = 0
      while j < @bullets.size
        b = @bullets[j]
        if b[:y] > -100.0 && !b[:hit_ids].index(i)
          if dist_sq(b[:x], b[:y], e[:x], e[:y]) < hit_r2
            e[:hp] -= b[:dmg]
            e[:flash] = 3
            @fx.burst(b[:x], b[:y], 3, 7, 1.5, 8)
            sfx(:hit, -1, 0.35)
            if b[:pierce] > 0
              b[:pierce] -= 1
              b[:hit_ids] << i
            else
              b[:y] = -999.0
            end
          end
        end
        j += 1
      end

      if e[:hp] <= 0
        $kills += 1
        @graze_idle_timer = 0 if @graze_idle_timer > 40
        base_pts = e[:boss] ? 1200 : $enemy_specs[e[:kind]][:score]
        add_score((base_pts * $graze_mult).to_i)
        @fx.burst(e[:x], e[:y], e[:boss] ? 28 : 10, e[:boss] ? 10 : 9, 3.0, 20)
        @fx.ring(e[:x], e[:y], e[:boss] ? 38.0 : 15.0, 10, 2.8)
        @fx.shake(e[:boss] ? 4.8 : 1.4, e[:boss] ? 14 : 4)
        sfx(:kill, -1, e[:boss] ? 0.9 : 0.65)

        # Spawn gem(s)
        gem_cnt = e[:boss] ? 6 : (e[:kind] == :heavy ? 2 : 1)
        g = 0
        while g < gem_cnt
          @gems << { x: e[:x] + (rand() - 0.5) * 10.0, y: e[:y], vx: (rand() - 0.5) * 1.0, vy: -0.9 - rand() * 0.5, magnet: false, life: 260 }
          g += 1
        end

        if e[:boss]
          @boss_active = false
          $bosses_killed += 1
          @fx.stop($cfg[:hitstop_boss])
          trace_event(:boss_kill, { zone: @zone_idx + 1, score: $score })
          open_upgrade_choice
        else
          @wave_kills += 1
          trace_event(:kill, { kind: e[:kind] })
        end
      elsif @inv <= 0
        col_r = hit_r + $cfg[:hitbox_r]
        if dist_sq(e[:x], e[:y], @px, @py) < col_r * col_r
          damage_player
        end
      end
      i += 1
    end
    @enemies.reject! { |e| e[:hp] <= 0 || e[:y] > 274.0 }

    # Update enemy bullets (Hitbox + Graze Ring)
    hb_r = $cfg[:hitbox_r] + 2.2
    hb_r2 = hb_r * hb_r
    gr_r2 = graze_r * graze_r
    i = 0
    while i < @ebullets.size
      eb = @ebullets[i]
      eb[:age] += 1
      eb[:x] += eb[:vx]
      eb[:y] += eb[:vy]
      d2 = dist_sq(eb[:x], eb[:y], @px, @py)
      if @inv <= 0 && d2 < hb_r2
        eb[:y] = 999.0
        damage_player
      elsif !eb[:grazed] && d2 < gr_r2
        register_graze(eb)
      end
      i += 1
    end
    @ebullets.reject! { |eb| eb[:y] > 268.0 || eb[:y] < -16.0 || eb[:x] < -16.0 || eb[:x] > 272.0 }

    # Update gems
    i = 0
    while i < @gems.size
      g = @gems[i]
      g[:life] -= 1
      d2 = dist_sq(g[:x], g[:y], @px, @py)
      if g[:magnet] || @overdrive_timer > 0 || d2 < 44.0 * 44.0
        dx = @px - g[:x]
        dy = @py - g[:y]
        d = sqrt(dx * dx + dy * dy)
        if d > 1.0
          g[:vx] = dx / d * 4.2
          g[:vy] = dy / d * 4.2
        end
      else
        g[:vy] = clamp_v(g[:vy] + 0.04, -2.0, 1.8)
      end
      g[:x] += g[:vx]
      g[:y] += g[:vy]
      if d2 < 12.0 * 12.0
        g[:life] = 0
        add_score((40 * $graze_mult).to_i)
        sfx(:gem, -1, 0.45)
      end
      i += 1
    end
    @gems.reject! { |g| g[:life] <= 0 || g[:y] > 268.0 }

    @fx.update
    trace({ scene: $scene, zone: @zone_idx + 1, px: @px.to_i, py: @py.to_i, hp: @hp, score: $score, graze: $graze_count })
  end

  def lerp_v_step(v, target, step)
    return target if (target - v).abs <= step
    v < target ? v + step : v - step
  end

  def draw
    cls(0)
    shk = @fx.shake_offset
    z = $zones[@zone_idx]
    bg(z[:bg], dim: 0.40, tint: z[:tint], scale: 1.04,
       scroll_y: -@t * 1.15 + shk[1] * 0.3, scroll_x: shk[0] * 0.3, mirror_y: true)

    # Render GPU additive glow layer
    set_target(@glow_surf)
    clear_surface(@glow_surf, nil)
    i = 0
    while i < @bullets.size
      b = @bullets[i]
      rectfill(b[:x].to_i - 2, b[:y].to_i - 5, 5, 9, b[:col], 0.55)
      i += 1
    end
    if !@dead
      circfill(@px.to_i, @py.to_i + 10, 4 + (@t % 3), @overdrive_timer > 0 ? 10 : 12, 0.55)
      if @overdrive_timer > 0 || $graze_mult >= 2.0
        circ(@px.to_i, @py.to_i, ($cfg[:graze_r] + @graze_lvl * 3.0).to_i, 14, 0.35)
      end
    end
    @fx.draw_glow
    set_target(nil)

    camera(shk[0].to_i, shk[1].to_i)

    # Composite additive glow
    blend(:add)
    draw_surface(@glow_surf, 0, 0, 0.85)
    blend(:normal)

    # Gems
    i = 0
    while i < @gems.size
      g = @gems[i]
      spr(:gem, g[:x].to_i - 4, g[:y].to_i - 4)
      i += 1
    end

    # Player bullets
    i = 0
    while i < @bullets.size
      b = @bullets[i]
      rectfill(b[:x].to_i - 1, b[:y].to_i - 4, 3, 7, b[:col])
      pset(b[:x].to_i, b[:y].to_i - 3, 7)
      i += 1
    end

    # Enemies
    i = 0
    while i < @enemies.size
      e = @enemies[i]
      if e[:boss]
        spr(:boss_ship, e[:x].to_i - 16, e[:y].to_i - 16)
        bw = clamp_v((e[:hp] * 32 / e[:max_hp]).to_i, 0, 32)
        rectfill(e[:x].to_i - 16, e[:y].to_i - 21, 32, 3, 0)
        rectfill(e[:x].to_i - 16, e[:y].to_i - 21, bw, 3, 8)
      else
        sp = if e[:kind] == :heavy
               :enemy_heavy
             elsif e[:kind] == :weaver
               :enemy_weaver
             elsif e[:kind] == :shooter
               :enemy_shooter
             else
               :enemy_scout
             end
        spr(sp, e[:x].to_i - 8, e[:y].to_i - 8)
      end
      i += 1
    end

    # Enemy bullets
    i = 0
    while i < @ebullets.size
      eb = @ebullets[i]
      circfill(eb[:x].to_i, eb[:y].to_i, 3, eb[:col])
      pset(eb[:x].to_i, eb[:y].to_i, 7)
      i += 1
    end

    # Drones & Player Ship
    unless @dead
      if @drones >= 1
        spr(:drone_wing, @px.to_i - 21, @py.to_i - 4)
      end
      if @drones >= 2
        spr(:drone_wing, @px.to_i + 13, @py.to_i - 4)
      end
      if @inv <= 0 || (@inv / 3) % 2 == 0
        spr(:ship, @px.to_i - 8, @py.to_i - 8)
      end
      # Visible tight hitbox core
      circfill(@px.to_i, @py.to_i, 2, 7)
      pset(@px.to_i, @py.to_i, 14)
    end

    @fx.draw

    # --- HUD (Reset camera, clip, blend, pal) ---
    camera()
    clip()
    blend(:normal)
    pal()

    if @fx.flash_timer > 0
      rect(0, 0, 256, 256, @fx.flash_col)
      rect(1, 1, 254, 254, @fx.flash_col)
    end

    # Top HUD bar
    rectfill(0, 0, 256, 19, 0, 0.88)
    line(0, 19, 256, 19, 5)
    print_text("SCR:#{$score}", 4, 5, 7, 8, 1.0, :left, 0)
    print_text("x#{$graze_mult.round(1)}", 86, 5, $graze_mult >= 2.5 ? 10 : 14, 8, 1.0, :left, 0)
    print_text("Z#{@zone_idx + 1}", 134, 5, 12, 8, 1.0, :left, 0)

    i = 0
    while i < @hp
      circfill(194 - i * 9, 9, 3, 8)
      i += 1
    end

    # Corner [MENU] / [DEMO] button
    rectfill(204, 2, 50, 15, 1, 0.85)
    rect(204, 2, 50, 15, 6, 1)
    print_text($bot_mode != :none ? "DEMO" : "MENU", 229, 6, 7, 8, 1.0, :center, 0)

    # Bottom HUD: Nova Bombs + Graze Gauge
    i = 0
    while i < @bombs
      rectfill(6 + i * 9, 245, 6, 6, 9)
      i += 1
    end
    rectfill(42, 246, 56, 5, 1)
    gw = clamp_v((@graze_gauge * 0.56).to_i, 0, 56)
    rectfill(42, 246, gw, 5, @overdrive_timer > 0 ? 10 : 14)
    rect(42, 246, 56, 5, 5)
    if @overdrive_timer > 0
      print_text("OVERDRIVE", 104, 245, 10, 8, 1.0, :left, 0)
    else
      print_text("GRAZE:#{$graze_count}", 104, 245, 14, 8, 1.0, :left, 0)
    end

    if @choosing
      rectfill(20, 38, 216, 186, 0, 0.92)
      rect(20, 38, 216, 186, 10)
      print_text("ZONE CLEAR! PICK UPGRADE", 128, 48, 10, 8, 1.0, :center, 0)
      i = 0
      while i < 3
        u = @choices[i]
        cy = 72 + i * 48
        sel = (i == @choice_idx)
        rectfill(32, cy, 192, 40, sel ? 1 : 0)
        rect(32, cy, 192, 40, sel ? 10 : u[:col])
        print_text(u[:title], 128, cy + 8, u[:col], 8, 1.0, :center, 0)
        print_text(u[:desc], 128, cy + 22, 7, 8, 1.0, :center, 0)
        i += 1
      end
    end

    if @dead
      rectfill(30, 84, 196, 84, 0, 0.90)
      rect(30, 84, 196, 84, 8)
      print_text("STARFIGHTER LOST!", 128, 95, 8, 8, 1.0, :center, 0)
      print_text("SCORE:#{$score}  BEST:#{$best_score}", 128, 114, 7, 8, 1.0, :center, 0)
      print_text("GRAZE:#{$graze_count}  ZONE:#{$zone_reached}", 128, 128, 14, 8, 1.0, :center, 0)
      if (@dead_timer / 18) % 2 == 0
        print_text("PRESS Z OR CLICK TO RETRY", 128, 148, 10, 8, 1.0, :center, 0)
      end
    end
  end
end

run TitleScene.new

__END__
@PALETTE 1
0: #080914
1: #1B264F
2: #721C4A
5: #5A5350
6: #C2C3C7
7: #FFF4EC
8: #FF1E56
9: #FF9A1F
A: #FFEC3D
B: #18E460
C: #2EB5FF
D: #8278A8
E: #FF78B4

@SPRITE :ship 16x16 pal:1
.......00.......
......0770......
......0CC0......
.....0CCCC0.....
....0CC77CC0....
...0CC7CC7CC0...
..0CCC7CC7CCC0..
.011CCCCCCCC110.
01180CCCCCC08110
0110.0C88C0.0110
.00..09AA90..00.
......0990......
.......00.......
................
................
................

@SPRITE :drone_wing 8x8 pal:1
...00...
..0BB0..
.0B77B0.
0BBBBBB0
0B1BB1B0
.0B99B0.
..0000..
........

@SPRITE :gem 8x8 pal:1
...00...
..0CC0..
.0C77C0.
0C7AA7C0
0CCEECC0
.0CCCC0.
..0110..
...00...

@SPRITE :enemy_scout 16x16 pal:1
................
....00....00....
...0880..0880...
..088880088880..
..088778877880..
...0888AA8880...
....00888800....
.....008800.....
......0990......
.......00.......
................
................
................
................
................
................

@SPRITE :enemy_shooter 16x16 pal:1
................
.....000000.....
...00DDDDDD00...
..0DD77DD77DD0..
..0DDEEDDEEDD0..
...0DDDDDDDD0...
..011DD88DD110..
..010.0990.010..
......0990......
.......00.......
................
................
................
................
................
................

@SPRITE :enemy_weaver 16x16 pal:1
................
..00........00..
.0EE0..00..0EE0.
.0EE00EEEE00EE0.
..0EEEEEEEEEE0..
..0EE77EE77EE0..
...0EEEEEEEE0...
....022EE220....
.....009900.....
.......00.......
................
................
................
................
................
................

@SPRITE :enemy_heavy 16x16 pal:1
................
...0000000000...
..055666666550..
.05588777788550.
.0588A8888A8850.
.05588888888550.
..055566665550..
...0099009900...
....09900990....
.....00..00.....
................
................
................
................
................
................

@SPRITE :boss_ship 32x32 pal:1
................................
............00000000............
.........00055666655000.........
.......005566777777665500.......
.....0055668888888888665500.....
....05566888AA8888AA88866550....
...05568887788888888778886550...
..0556888777788888877778886550..
..056688887788AAAA887788886650..
.055688888888A7777A888888886550.
.056688888888A7AA7A888888886650.
.0568888888888AAAA8888888888650.
.056885558888888888888855588650.
.056855655888888888888556558650.
..0565666508888888888056665650..
..00555650.0088888800.05655500..
....00000....008800....00000....
...............00...............
................................
................................
................................
................................
................................
................................
................................
................................
................................
................................
................................
................................
................................
................................

@SFX :shoot
wave:pulse12 freq:680->320 dur:0.06 env:decay vol:0.45

@SFX :hit
wave:triangle freq:360->180 dur:0.05 env:drop vol:0.40

@SFX :kill
wave:saw freq:440->120 dur:0.14 env:drop vol:0.65

@SFX :graze
wave:sine freq:980->1480 dur:0.05 env:decay vol:0.50

@SFX :bomb
wave:phaser freq:220->880->110 dur:0.35 env:drop vol:0.80

@SFX :gem
wave:pulse12 freq:780->1180 dur:0.06 env:decay vol:0.45

@SFX :powerup
wave:pulse12 freq:523->659->784->1046 dur:0.22 env:arp vol:0.70

@SFX :boss_warn
wave:saw freq:220->440->220 dur:0.36 env:vibrato vol:0.75

@SFX :player_hit
wave:saw freq:190->70 dur:0.22 env:drop vol:0.80

@SFX :select
wave:pulse12 freq:480->640 dur:0.05 env:decay vol:0.50

@SFX :confirm
wave:pulse12 freq:523->784->1046 dur:0.16 env:arp vol:0.65

@SFX :gameover
wave:saw freq:330->220->110 dur:0.45 env:drop vol:0.75

@MUSIC :stage_bgm
# High-speed Synthwave (A Dorian: A B C D E F# G) - 8 bars @ T160 (32.00 beats)
ch0 wave=saw vol=4 T160 L8 O5 a4. e8 a4 r4 > c4 d4 e4. r8 d4 c4 < b4 a4 g8 a8 b8 a8 e2 > c4. d8 c4 < b4 a4 g4 e4 a4 f#4 g8 a8 b4 a4 g4 e4 a2
ch1 wave=tri vol=3 T160 L8 O3 a4 a8 r8 e4 a4 a4 g8 r8 e4 a4 f#4 d4 g4 d4 e4 r4 e4 g#4 a4 a8 r8 g4 e4 f4 c4 g4 d4 e4 b4 e4 g4 a4 e4 a2
ch2 wave=pulse12 vol=2 T160 L8 O4 r4 c4 r8 d8 e4 r4 e4 r8 g8 a4 a4 r4 f#4 g4 e8 d8 c8 e8 e2 r4 e4 r8 g8 f4 e4 d4 c4 r4 c4 d8 e8 f#4 e4 d4 b4 c2
ch3 wave=noise vol=1 T160 L16 O4 c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r c r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r c r

@MUSIC :boss_bgm
# Boss Battle (E Phrygian: E F G A B C D) - 8 bars @ T174 (32.00 beats)
ch0 wave=pulse12 vol=4 T174 L8 O5 e4. f8 e4 r4 g4 a4 b4. r8 > c4 < b4 a4 g4 f8 e8 d8 f8 e2 b4. > c8 < b4 a4 g4 f4 e4 r4 a4 g8 f8 e4 d4 f4 d4 e2
ch1 wave=saw vol=3 T174 L8 O3 e4 e8 r8 e4 b4 e4 f8 r8 e4 b4 a4 e4 g4 d4 e4 b4 e4 r4 e4 e8 r8 g4 b4 f4 c4 g4 d4 a4 e4 f4 d4 e4 b4 e2
ch2 wave=organ vol=2 T174 L8 O4 r4 g4 r8 a8 b4 r4 b4 r8 > c8 d4 < b4 r4 > c4 < b4 a8 g8 f8 a8 g2 r4 g4 r8 a8 g4 f4 e4 d4 r4 c4 d8 e8 f4 e4 d4 f4 e2
ch3 wave=noise vol=1 T174 L16 O4 c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r c r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r c r
