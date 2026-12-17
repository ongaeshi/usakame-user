# ==============================================================================
# 75. PARRY KNIGHT
# ------------------------------------------------------------------------------
# ダッシュ斬り＆ジャストパリィで敵弾を貫通反射し、中央寄りのソウルジェムで
# コンボとスタミナを循環させる1画面アリーナ剣戟アクション（全3ステージ）
# 256x256 / 1ファイル完結 / @MAP+@OBJECTS / 3ch BGM / タップAUTO DEMO対応
#
# 【操作方法】
#   ← / → / ↑ / ↓  : 8方向移動
#   Z (ボタン1)    : ダッシュ斬り (スタミナ1消費・短時間無敵) / 決定
#   X (ボタン2)    : ジャストパリィ (敵弾貫通反射・近接スタン・スタミナ全回復)
#                    ※タイトル画面では X またはタップで AUTO DEMO 観戦
# ==============================================================================

config(
  width: 256,
  height: 256,
  scale: 2.0,
  title: "75. PARRY KNIGHT",
  save_id: "parry_knight",
  save_salt: "p7g75pkn"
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
  arena_left: 18.0,
  arena_right: 238.0,
  arena_top: 34.0,
  arena_bottom: 238.0,
  arena_cx: 128.0,
  arena_cy: 136.0,
  max_hp: 5,
  max_stamina: 3.0,
  walk_spd: 2.2,
  parry_walk_spd: 1.0,
  dash_spd: 5.2,
  dash_frames: 8,
  parry_frames: 10,
  parry_whiff_recover: 28,
  parry_whiff_stamina: 0.45,
  combo_duration: 210
}

$stage_configs = {
  1 => { target_kills: 10, max_enemies: 5, spawn_interval: 62, weights: [:slime, :slime, :slime, :mage] },
  2 => { target_kills: 14, max_enemies: 6, spawn_interval: 48, weights: [:slime, :slime, :mage, :mage, :knight] },
  3 => { target_kills: 18, max_enemies: 7, spawn_interval: 38, weights: [:slime, :mage, :mage, :knight, :knight] }
}

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$frame = 0
$stage = 1
$px = $cfg[:arena_cx]
$py = $cfg[:arena_cy]
$hp = $cfg[:max_hp]
$max_hp = $cfg[:max_hp]
$stamina = $cfg[:max_stamina]
$max_stamina = $cfg[:max_stamina]
$score = 0
$best_score = save_get("best_score", 0).to_i
$max_combo = 0
$total_kills = 0
$total_parries = 0
$total_hits = 0
$total_gems = 0
$total_spawned = 0
$survived_frames = 0
$cleared_all = false

# --- Verification & Balance Hooks ---
def uk_verify
  map_use(:arena)
  spawns = map_objects(:player)
  raise "Missing :player spawn in @OBJECTS" if spawns.nil? || spawns.empty?
  raise "Invalid HP: #{$hp}" if $hp < 0 || $hp > $max_hp
  raise "Invalid Stamina: #{$stamina}" if $stamina < -0.01 || $stamina > $max_stamina + 0.01
  raise "Player escaped arena: (#{$px}, #{$py})" if $px < 0 || $px > 256 || $py < 0 || $py > 256
  raise "Invalid stage: #{$stage}" if $stage < 1 || $stage > 3
  true
end

def check_balance
  return false if $scene == :play && $survived_frames > 120 && $total_spawned == 0
  {
    score: $score,
    survived_frames: $survived_frames,
    kills: $total_kills,
    parries: $total_parries,
    hits: $total_hits,
    gems: $total_gems,
    stage: $stage,
    cleared: $cleared_all ? 1 : 0
  }
end

# --- Math Helpers ---
def clamp_v(val, lo, hi)
  return lo if val < lo
  return hi if val > hi
  val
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
  attr_accessor :hitstop, :shake_timer, :shake_amt, :flash_screen

  def initialize
    clear
  end

  def clear
    @particles = []
    @popups = []
    @afterimages = []
    @hitstop = 0
    @shake_timer = 0
    @shake_amt = 0
    @flash_screen = 0
  end

  def shake(frames, amt)
    @shake_timer = frames if frames > @shake_timer
    @shake_amt = amt if amt > @shake_amt
  end

  def stop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def flash(frames)
    @flash_screen = frames if frames > @flash_screen
  end

  def spawn_particles(x, y, count, col, spd = 2.2)
    i = 0
    while i < count
      ang = rand() * 6.283
      v = 0.5 + rand() * spd
      @particles << {
        x: x,
        y: y,
        vx: Math.cos(ang) * v,
        vy: Math.sin(ang) * v,
        life: 12 + rand(12),
        max_life: 24,
        col: col,
        size: (rand(3) == 0 ? 2 : 1)
      }
      i += 1
    end
  end

  def popup(x, y, text, col)
    @popups << { x: x, y: y, text: text, col: col, life: 36 }
  end

  def afterimage(x, y, flip)
    @afterimages << { x: x, y: y, life: 8, flip: flip }
  end

  def tick_screen_fx
    @flash_screen -= 1 if @flash_screen > 0
    if @shake_timer > 0
      @shake_timer -= 1
      @shake_amt = 0 if @shake_timer == 0
    end
  end

  def update_entities
    i = 0
    while i < @particles.size
      pt = @particles[i]
      pt[:x] += pt[:vx]
      pt[:y] += pt[:vy]
      pt[:vx] *= 0.92
      pt[:vy] *= 0.92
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

    i = 0
    while i < @afterimages.size
      @afterimages[i][:life] -= 1
      i += 1
    end
    @afterimages.reject! { |ai| ai[:life] <= 0 }
  end

  def apply_camera
    if @shake_timer > 0 && @shake_amt > 0
      camera(rand(-@shake_amt..@shake_amt), rand(-@shake_amt..@shake_amt))
    else
      camera(0, 0)
    end
  end

  def draw_afterimages
    i = 0
    while i < @afterimages.size
      ai = @afterimages[i]
      a = ai[:life] / 10.0
      spr(:hero, ai[:x] - 8, ai[:y] - 8, ai[:flip], nil, 0.0, 1.0, a * 0.55)
      i += 1
    end
  end

  def draw_overlay_fx
    i = 0
    while i < @particles.size
      pt = @particles[i]
      a = pt[:life].to_f / pt[:max_life]
      if pt[:size] > 1
        rectfill(pt[:x], pt[:y], 2, 2, pt[:col], a)
      else
        pset(pt[:x], pt[:y], pt[:col], a)
      end
      i += 1
    end

    i = 0
    while i < @popups.size
      pop = @popups[i]
      print_text(pop[:text], pop[:x].to_i, pop[:y].to_i, pop[:col], 8, 1.0, :center, 0)
      i += 1
    end

    if @flash_screen > 0
      rectfill(0, 0, 256, 256, 8, 0.22)
    end
  end
end

# --- Title Scene ---
class TitleScene
  def initialize
    $scene = :title
    @t = 0
    stop_music
    map_use(:arena)
  end

  def update
    @t += 1
    $frame += 1

    if $scene_arg == :play
      $scene_arg = :none
      run GameScene.new
      return
    end

    if $bot_mode != :none
      if @t % 20 == 5
        sfx(:select, -1, 0.7)
        run GameScene.new
      end
      return
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if point_in_rect?(mx, my, 34, 212, 88, 24)
        $bot_mode = :none
        sfx(:select, -1, 0.7)
        run GameScene.new
        return
      elsif point_in_rect?(mx, my, 134, 212, 88, 24)
        $bot_mode = :human
        sfx(:select, -1, 0.7)
        run GameScene.new
        return
      end
    end

    if btnp(1) || btnp(:enter) || btnp(:space)
      $bot_mode = :none
      sfx(:select, -1, 0.7)
      run GameScene.new
    elsif btnp(2)
      $bot_mode = :human
      sfx(:select, -1, 0.7)
      run GameScene.new
    end
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.6)
    circ(128, 110, 56, 1, 0.7)
    circ(128, 110, 40, 12, 0.35)

    print_text("PARRY KNIGHT", 128, 22, 10, 16, 1.0, :center, 0)
    print_text("DASH SLASH & JUST REFLECT", 128, 44, 12, 8, 1.0, :center, 0)

    # Showcase sprites
    bob = (Math.sin(@t * 0.08) * 3.0).to_i
    spr(spr_id(:hero, (@t / 16) % 2), 112, 76 + bob, false, nil, 0.0, 2.0)
    spr(spr_id(:slime, (@t / 18) % 2), 54, 88)
    spr(spr_id(:mage, (@t / 18) % 2), 186, 88, true)

    rectfill(22, 132, 212, 70, 0, 0.82)
    rect(22, 132, 212, 70, 6)
    print_text("ARROWS : MOVE", 32, 140, 7)
    print_text("Z      : DASH SLASH (STAMINA)", 32, 152, 12)
    print_text("X      : JUST PARRY (REFLECT!)", 32, 164, 10)
    print_text("COLLECT GEMS FOR COMBO & CHARGE", 32, 176, 11)
    if $best_score > 0
      print_text("BEST SCORE: #{$best_score}", 128, 190, 10, 8, 1.0, :center, 0)
    else
      print_text("3 STAGES - ARENA ACTION", 128, 190, 6, 8, 1.0, :center, 0)
    end

    # Touch / Mouse Buttons: [ PLAY ] and [ AUTO DEMO ]
    mx = mouse_x
    my = mouse_y
    play_hov = point_in_rect?(mx, my, 34, 212, 88, 24)
    demo_hov = point_in_rect?(mx, my, 134, 212, 88, 24)

    rectfill(34, 212, 88, 24, play_hov ? 12 : 1, 0.9)
    rect(34, 212, 88, 24, 10)
    print_text("PLAY", 78, 220, 10, 8, 1.0, :center, 0)

    rectfill(134, 212, 88, 24, demo_hov ? 2 : 1, 0.9)
    rect(134, 212, 88, 24, 14)
    print_text("AUTO DEMO", 178, 220, 14, 8, 1.0, :center, 0)

    print_text("Z:PLAY  X:DEMO  TAP BUTTONS", 128, 243, 6, 8, 1.0, :center, 0)
  end
end

# --- Game Scene ---
class GameScene
  def initialize
    $scene = :play
    $frame = 0
    $score = 0
    $max_combo = 0
    $total_kills = 0
    $total_parries = 0
    $total_hits = 0
    $total_gems = 0
    $total_spawned = 0
    $survived_frames = 0
    $cleared_all = false

    @t = 0
    @mode = :play # :play | :gameover | :clear
    @fx = EffectSystem.new

    @hp = $cfg[:max_hp]
    @max_hp = $cfg[:max_hp]
    @stamina = $cfg[:max_stamina]
    @max_stamina = $cfg[:max_stamina]

    @score = 0
    @combo = 0
    @max_combo = 0
    @combo_timer = 0
    @stage_kills = 0
    @stage_clear_timer = 0

    @px = $cfg[:arena_cx]
    @py = $cfg[:arena_cy]
    @pdx = 1.0
    @pdy = 0.0
    @facing_left = false
    @inv_timer = 0
    @dash_timer = 0
    @dash_vx = 0.0
    @dash_vy = 0.0
    @dash_buf = 0
    @slash_timer = 0
    @slash_x = 0.0
    @slash_y = 0.0
    @parry_timer = 0
    @parry_success = false
    @parry_recover = 0
    @parry_buf = 0
    @parry_flash = 0
    @walk_anim = 0

    @enemies = []
    @bullets = []
    @gems = []
    @spawn_timer = 30

    # Bot state
    @bot_timer = 0
    @bot_move_x = 0
    @bot_move_y = 0
    @bot_z = false
    @bot_x = false
    @prev_bot_z = false
    @prev_bot_x = false

    init_st = clamp_v($stage_arg, 1, 3)
    start_stage(init_st)
    music(:bgm, true, 0.55)
    sync_stats
  end

  def sync_stats
    $scene = @mode
    $stage = @stage
    $px = @px
    $py = @py
    $hp = @hp
    $max_hp = @max_hp
    $stamina = @stamina
    $max_stamina = @max_stamina
    $score = @score
    $max_combo = @max_combo
  end

  def setup_player_from_map
    map_use(:arena)
    spawns = map_objects(:player)
    if spawns && !spawns.empty?
      @px = spawns[0][:x].to_f + 8.0
      @py = spawns[0][:y].to_f + 8.0
    else
      @px = $cfg[:arena_cx]
      @py = $cfg[:arena_cy]
    end
    @pdx = 1.0
    @pdy = 0.0
    @facing_left = false
    @stamina = @max_stamina
    @inv_timer = 30
    @dash_timer = 0
    @dash_buf = 0
    @slash_timer = 0
    @parry_timer = 0
    @parry_success = false
    @parry_recover = 0
    @parry_buf = 0
    @parry_flash = 0
  end

  def start_stage(st)
    @stage = st
    @stage_kills = 0
    @stage_clear_timer = 0
    @enemies = []
    @bullets = []
    @gems = []
    @fx.clear
    @spawn_timer = 20
    setup_player_from_map

    # Spawn initial pair of enemies so action starts immediately (no dead time)
    spawn_enemy(:slime)
    spawn_enemy(st >= 2 ? :mage : :slime)
  end

  def return_to_title
    stop_music
    $bot_mode = :none
    run TitleScene.new
  end

  # --- Input Wrapper (Human + Bots) ---
  def input_down?(key)
    return btn(key) if $bot_mode == :none
    case key
    when :left  then @bot_move_x < 0
    when :right then @bot_move_x > 0
    when :up    then @bot_move_y < 0
    when :down  then @bot_move_y > 0
    when 1      then @bot_z
    when 2      then @bot_x
    else false
    end
  end

  def input_pressed?(key)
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

    if @mode != :play
      @bot_move_x = 0
      @bot_move_y = 0
      @bot_z = false
      @bot_x = false
      return
    end

    if $bot_mode == :idle
      @bot_move_x = 0
      @bot_move_y = 0
      @bot_z = false
      @bot_x = false
      return
    end

    if $bot_mode == :mash
      @bot_move_x = ((@t / 24) % 2 == 0) ? 1 : -1
      @bot_move_y = ((@t / 37) % 2 == 0) ? 1 : -1
      @bot_z = (@t % 6 == 0)
      @bot_x = (@t % 8 == 3)
      return
    end

    # :human bot - reaction delay (12F), decision cadence (6..10F), 15% miss rate
    @bot_z = false
    @bot_x = false

    # Reactive parry check for incoming bullets / charging enemies
    if @parry_timer == 0 && @parry_recover == 0 && rand(100) >= 15
      threat_parry = false
      i = 0
      while i < @bullets.size
        b = @bullets[i]
        if !b[:friendly] && b[:age] >= 12
          if dist_sq(@px, @py, b[:x], b[:y]) < 28.0 * 28.0
            threat_parry = true
            break
          end
        end
        i += 1
      end
      if !threat_parry
        i = 0
        while i < @enemies.size
          e = @enemies[i]
          if e[:age] >= 12 && e[:stun] <= 0
            if dist_sq(@px, @py, e[:x], e[:y]) < 24.0 * 24.0 && (e[:state] == :charge || e[:kind] == :slime)
              threat_parry = true
              break
            end
          end
          i += 1
        end
      end
      if threat_parry
        @bot_x = true
        return
      end
    end

    @bot_timer -= 1
    return if @bot_timer > 0
    @bot_timer = 6 + rand(5)

    # 15% hesitation / miss
    return if rand(100) < 15

    # Find nearest enemy (with reaction delay)
    nearest_e = nil
    nearest_ed = 999999.0
    i = 0
    while i < @enemies.size
      e = @enemies[i]
      if e[:age] >= 12
        d = dist_sq(@px, @py, e[:x], e[:y])
        if d < nearest_ed
          nearest_ed = d
          nearest_e = e
        end
      end
      i += 1
    end

    # Find nearest gem
    nearest_g = nil
    nearest_gd = 999999.0
    i = 0
    while i < @gems.size
      g = @gems[i]
      d = dist_sq(@px, @py, g[:x], g[:y])
      if d < nearest_gd
        nearest_gd = d
        nearest_g = g
      end
      i += 1
    end

    # Dodge nearby bullets if parry is on cooldown
    dodge_b = nil
    i = 0
    while i < @bullets.size
      b = @bullets[i]
      if !b[:friendly] && b[:age] >= 12 && dist_sq(@px, @py, b[:x], b[:y]) < 42.0 * 42.0
        dodge_b = b
        break
      end
      i += 1
    end

    if dodge_b
      @bot_move_x = dodge_b[:vy] >= 0 ? 1 : -1
      @bot_move_y = dodge_b[:vx] >= 0 ? -1 : 1
      return
    end

    # If enemy is in dash-slash range and we have stamina, dash through!
    if nearest_e && nearest_ed < 54.0 * 54.0 && @stamina >= 1.0 && @parry_recover == 0
      dx = nearest_e[:x] - @px
      dy = nearest_e[:y] - @py
      @bot_move_x = dx > 6.0 ? 1 : (dx < -6.0 ? -1 : 0)
      @bot_move_y = dy > 6.0 ? 1 : (dy < -6.0 ? -1 : 0)
      @bot_z = true
      return
    end

    # Collect nearby gem if safe
    if nearest_g && nearest_gd < 70.0 * 70.0
      dx = nearest_g[:x] - @px
      dy = nearest_g[:y] - @py
      @bot_move_x = dx > 4.0 ? 1 : (dx < -4.0 ? -1 : 0)
      @bot_move_y = dy > 4.0 ? 1 : (dy < -4.0 ? -1 : 0)
      return
    end

    # Approach nearest enemy or gravitate toward center
    tx = nearest_e ? nearest_e[:x] : $cfg[:arena_cx]
    ty = nearest_e ? nearest_e[:y] : $cfg[:arena_cy]
    dx = tx - @px
    dy = ty - @py
    @bot_move_x = dx > 8.0 ? 1 : (dx < -8.0 ? -1 : 0)
    @bot_move_y = dy > 8.0 ? 1 : (dy < -8.0 ? -1 : 0)
  end

  def combo_mult
    m = 1 + (@combo / 2)
    m > 8 ? 8 : m
  end

  def add_combo(amount)
    @combo += amount
    @max_combo = @combo if @combo > @max_combo
    @combo_timer = $cfg[:combo_duration]
  end

  def add_score(pts)
    @score += pts
    if @score > $best_score
      $best_score = @score
      save_set("best_score", $best_score)
    end
  end

  # --- Enemy Spawning & AI ---
  def spawn_enemy(kind = nil)
    cfg = $stage_configs[@stage]
    if kind.nil?
      weights = cfg[:weights]
      kind = weights[rand(weights.size)]
    end

    al = $cfg[:arena_left]
    ar = $cfg[:arena_right]
    at = $cfg[:arena_top]
    ab = $cfg[:arena_bottom]

    sx = $cfg[:arena_cx]
    sy = at + 8.0
    tries = 0
    while tries < 8
      side = rand(4)
      if side == 0
        sx = al + 12.0 + rand(200)
        sy = at + 6.0
      elsif side == 1
        sx = al + 12.0 + rand(200)
        sy = ab - 6.0
      elsif side == 2
        sx = al + 6.0
        sy = at + 12.0 + rand(180)
      else
        sx = ar - 6.0
        sy = at + 12.0 + rand(180)
      end
      break if dist_sq(sx, sy, @px, @py) > 64.0 * 64.0
      tries += 1
    end

    hp = (kind == :knight ? 2 : 1)
    @enemies << {
      kind: kind,
      x: sx,
      y: sy,
      vx: 0.0,
      vy: 0.0,
      hp: hp,
      max_hp: hp,
      state: :move,
      timer: 35 + rand(30),
      stun: 0,
      flash: 0,
      age: 0,
      tx: 0.0,
      ty: 0.0
    }
    $total_spawned += 1
    @fx.spawn_particles(sx, sy, 6, 14, 1.5)
  end

  def fire_enemy_bullet(x, y, dx, dy)
    spd = 2.35 + (@stage - 1) * 0.30
    @bullets << {
      x: x,
      y: y,
      vx: dx * spd,
      vy: dy * spd,
      friendly: false,
      life: 200,
      age: 0
    }
  end

  def damage_enemy(e, dmg, from_parry = false)
    actual = (e[:stun] > 0) ? dmg * 2 : dmg
    e[:hp] -= actual
    e[:flash] = 8
    if e[:hp] <= 0
      @stage_kills += 1
      $total_kills += 1
      add_combo(from_parry ? 2 : 1)
      pts = (e[:kind] == :knight ? 250 : (e[:kind] == :mage ? 150 : 100)) * combo_mult
      add_score(pts)
      @stamina = clamp_v(@stamina + 0.65, 0.0, @max_stamina)
      @fx.spawn_particles(e[:x], e[:y], 10, from_parry ? 10 : 8, 2.8)
      @fx.popup(e[:x], e[:y] - 8, "+#{pts}", from_parry ? 10 : 7)
      sfx(:enemy_die, -1, 0.7, 0.9 + (combo_mult * 0.06))
      trace_event(:kill, { kind: e[:kind], stage: @stage, combo: @combo })

      # Drop Soul Gem pulled slightly toward arena center
      gx = e[:x] + ($cfg[:arena_cx] - e[:x]) * 0.25
      gy = e[:y] + ($cfg[:arena_cy] - e[:y]) * 0.25
      @gems << { x: gx, y: gy, life: 260, bob: rand(60) }
    else
      @fx.spawn_particles(e[:x], e[:y], 5, 7, 1.8)
      sfx(:slash_hit, -1, 0.6)
    end
  end

  def on_parry_success(tx, ty)
    @parry_success = true
    @parry_flash = 10
    $total_parries += 1
    @stamina = @max_stamina
    @inv_timer = 16 if @inv_timer < 16
    add_combo(2)
    @fx.stop(4)
    @fx.shake(6, 3)
    @fx.spawn_particles(tx, ty, 12, 12, 3.2)
    @fx.popup(@px, @py - 14, "PARRY!", 12)
    sfx(:parry_ok, -1, 0.85, 1.0 + (combo_mult * 0.05))
    trace_event(:parry, { combo: @combo, stage: @stage })
  end

  def hurt_player(src_x, src_y)
    return if @inv_timer > 0 || @dash_timer > 0 || $god_mode
    @hp -= 1
    $total_hits += 1
    @inv_timer = 55
    @combo = 0
    @combo_timer = 0
    @fx.stop(5)
    @fx.flash(6)
    @fx.shake(10, 4)
    @fx.spawn_particles(@px, @py, 12, 8, 3.0)
    @fx.popup(@px, @py - 12, "HIT!", 8)
    sfx(:player_hit, -1, 0.85)
    trace_event(:hit, { hp: @hp, stage: @stage })

    dx = @px - src_x
    dy = @py - src_y
    d = Math.sqrt(dx * dx + dy * dy)
    d = 0.001 if d < 0.001
    @px = clamp_v(@px + (dx / d) * 14.0, $cfg[:arena_left], $cfg[:arena_right])
    @py = clamp_v(@py + (dy / d) * 14.0, $cfg[:arena_top], $cfg[:arena_bottom])

    if @hp <= 0
      @hp = 0
      @mode = :gameover
      stop_music
      sfx(:gameover, -1, 0.8)
      trace_event(:dead, { frame: $frame, score: @score, stage: @stage })
    end
  end

  def update_player
    @inv_timer -= 1 if @inv_timer > 0
    @parry_flash -= 1 if @parry_flash > 0
    @slash_timer -= 1 if @slash_timer > 0
    @dash_buf -= 1 if @dash_buf > 0
    @parry_buf -= 1 if @parry_buf > 0

    if @stamina < @max_stamina
      @stamina += 1.0 / 75.0
      @stamina = @max_stamina if @stamina > @max_stamina
    end

    @dash_buf = 7 if input_pressed?(1)
    @parry_buf = 6 if input_pressed?(2)

    mx = 0.0
    my = 0.0
    mx -= 1.0 if input_down?(:left)
    mx += 1.0 if input_down?(:right)
    my -= 1.0 if input_down?(:up)
    my += 1.0 if input_down?(:down)

    if mx != 0.0 || my != 0.0
      len = Math.sqrt(mx * mx + my * my)
      mx /= len
      my /= len
      @pdx = mx
      @pdy = my
      @facing_left = true if mx < -0.1
      @facing_left = false if mx > 0.1
      @walk_anim += 1
    end

    if @parry_timer > 0
      @parry_timer -= 1
      if @parry_timer == 0 && !@parry_success
        @parry_recover = $cfg[:parry_whiff_recover]
        @stamina = clamp_v(@stamina - $cfg[:parry_whiff_stamina], 0.0, @max_stamina)
        @fx.popup(@px, @py - 12, "WHIFF", 5)
        sfx(:parry_whiff, -1, 0.5)
      end
    elsif @parry_recover > 0
      @parry_recover -= 1
    end

    if @parry_buf > 0 && @parry_timer == 0 && @parry_recover == 0 && @dash_timer == 0
      @parry_buf = 0
      @parry_timer = $cfg[:parry_frames]
      @parry_success = false
      sfx(:parry_cast, -1, 0.55)
    end

    if @dash_buf > 0 && @dash_timer == 0 && @parry_recover == 0 && @stamina >= 1.0
      @dash_buf = 0
      @stamina -= 1.0
      @dash_timer = $cfg[:dash_frames]
      @dash_vx = @pdx * $cfg[:dash_spd]
      @dash_vy = @pdy * $cfg[:dash_spd]
      @parry_timer = 0
      sfx(:dash_slash, -1, 0.65)
    end

    if @dash_timer > 0
      @dash_timer -= 1
      @fx.afterimage(@px, @py, @facing_left)
      @px = clamp_v(@px + @dash_vx, $cfg[:arena_left], $cfg[:arena_right])
      @py = clamp_v(@py + @dash_vy, $cfg[:arena_top], $cfg[:arena_bottom])

      @slash_timer = 4
      @slash_x = @px + @pdx * 8.0
      @slash_y = @py + @pdy * 8.0
      hit_any = false
      i = 0
      while i < @enemies.size
        e = @enemies[i]
        if e[:hp] > 0 && e[:flash] <= 4
          if dist_sq(@slash_x, @slash_y, e[:x], e[:y]) < 19.0 * 19.0
            damage_enemy(e, 1, false)
            hit_any = true
          end
        end
        i += 1
      end
      if hit_any
        @fx.stop(3)
        @fx.shake(4, 2)
      end
    else
      spd = (@parry_timer > 0 || @parry_recover > 0) ? $cfg[:parry_walk_spd] : $cfg[:walk_spd]
      @px = clamp_v(@px + mx * spd, $cfg[:arena_left], $cfg[:arena_right])
      @py = clamp_v(@py + my * spd, $cfg[:arena_top], $cfg[:arena_bottom])
    end
  end

  def update_enemies
    cfg = $stage_configs[@stage]
    if @enemies.empty? && @stage_kills < cfg[:target_kills]
      @spawn_timer = 15 if @spawn_timer > 15
    end

    @spawn_timer -= 1
    if @spawn_timer <= 0 && @enemies.size < cfg[:max_enemies] && (@stage_kills + @enemies.size) < cfg[:target_kills] + 2
      spawn_enemy
      @spawn_timer = cfg[:spawn_interval] - rand(15)
    end

    al = $cfg[:arena_left]
    ar = $cfg[:arena_right]
    at = $cfg[:arena_top]
    ab = $cfg[:arena_bottom]

    i = 0
    while i < @enemies.size
      e = @enemies[i]
      e[:age] += 1
      e[:flash] -= 1 if e[:flash] > 0

      if e[:stun] > 0
        e[:stun] -= 1
        e[:x] += e[:vx]
        e[:y] += e[:vy]
        e[:vx] *= 0.85
        e[:vy] *= 0.85
        e[:x] = clamp_v(e[:x], al, ar)
        e[:y] = clamp_v(e[:y], at, ab)
        i += 1
        next
      end

      dx = @px - e[:x]
      dy = @py - e[:y]
      dist = Math.sqrt(dx * dx + dy * dy)
      dist = 0.001 if dist < 0.001
      nx = dx / dist
      ny = dy / dist

      if e[:kind] == :slime
        spd = 1.08 + (@stage - 1) * 0.16
        e[:vx] = nx * spd
        e[:vy] = ny * spd
        e[:x] += e[:vx]
        e[:y] += e[:vy]
      elsif e[:kind] == :mage
        if e[:state] == :move
          if dist < 60.0
            e[:vx] = -nx * 0.8
            e[:vy] = -ny * 0.8
          elsif dist > 105.0
            e[:vx] = nx * 0.85
            e[:vy] = ny * 0.85
          else
            e[:vx] = -ny * 0.55
            e[:vy] = nx * 0.55
          end
          e[:x] += e[:vx]
          e[:y] += e[:vy]
          e[:timer] -= 1
          if e[:timer] <= 0
            e[:state] = :telegraph
            e[:timer] = 26
            e[:tx] = nx
            e[:ty] = ny
          end
        elsif e[:state] == :telegraph
          e[:timer] -= 1
          if e[:timer] <= 0
            fire_enemy_bullet(e[:x], e[:y], e[:tx], e[:ty])
            if @stage >= 3
              ang = Math.atan2(e[:ty], e[:tx])
              fire_enemy_bullet(e[:x], e[:y], Math.cos(ang + 0.22), Math.sin(ang + 0.22))
              fire_enemy_bullet(e[:x], e[:y], Math.cos(ang - 0.22), Math.sin(ang - 0.22))
            end
            sfx(:enemy_shoot, -1, 0.55)
            e[:state] = :move
            e[:timer] = 85 - (@stage - 1) * 10 + rand(25)
          end
        end
      elsif e[:kind] == :knight
        if e[:state] == :move
          spd = 1.2 + (@stage - 1) * 0.15
          e[:vx] = nx * spd
          e[:vy] = ny * spd
          e[:x] += e[:vx]
          e[:y] += e[:vy]
          e[:timer] -= 1
          if e[:timer] <= 0 && dist < 120.0
            e[:state] = :telegraph
            e[:timer] = 20
            e[:tx] = nx
            e[:ty] = ny
          end
        elsif e[:state] == :telegraph
          e[:timer] -= 1
          if e[:timer] <= 0
            e[:state] = :charge
            e[:timer] = 20
            e[:vx] = e[:tx] * 4.2
            e[:vy] = e[:ty] * 4.2
            sfx(:knight_charge, -1, 0.6)
          end
        elsif e[:state] == :charge
          e[:x] += e[:vx]
          e[:y] += e[:vy]
          e[:timer] -= 1
          if e[:timer] <= 0
            e[:state] = :move
            e[:timer] = 55 + rand(25)
          end
        end
      end

      e[:x] = clamp_v(e[:x], al, ar)
      e[:y] = clamp_v(e[:y], at, ab)

      c_dist = dist_sq(@px, @py, e[:x], e[:y])
      if @parry_timer > 0 && c_dist < 18.0 * 18.0
        on_parry_success(e[:x], e[:y])
        e[:stun] = 95
        e[:state] = :move
        e[:vx] = -nx * 4.5
        e[:vy] = -ny * 4.5
        e[:flash] = 12
        @fx.popup(e[:x], e[:y] - 10, "STUN!", 10)
      elsif c_dist < 11.5 * 11.5
        hurt_player(e[:x], e[:y])
      end
      i += 1
    end

    @enemies.reject! { |e| e[:hp] <= 0 }
  end

  def update_bullets
    al = $cfg[:arena_left]
    ar = $cfg[:arena_right]
    at = $cfg[:arena_top]
    ab = $cfg[:arena_bottom]

    i = 0
    while i < @bullets.size
      b = @bullets[i]
      b[:age] += 1
      b[:life] -= 1
      b[:x] += b[:vx]
      b[:y] += b[:vy]

      if b[:x] < al - 6 || b[:x] > ar + 6 || b[:y] < at - 6 || b[:y] > ab + 6
        b[:life] = 0
        i += 1
        next
      end

      if b[:friendly]
        j = 0
        while j < @enemies.size
          e = @enemies[j]
          if e[:hp] > 0 && dist_sq(b[:x], b[:y], e[:x], e[:y]) < 14.0 * 14.0
            damage_enemy(e, 2, true)
            @fx.stop(3)
            @fx.shake(5, 2)
          end
          j += 1
        end
      else
        d2 = dist_sq(@px, @py, b[:x], b[:y])
        if @parry_timer > 0 && d2 < 21.0 * 21.0
          b[:friendly] = true
          b[:life] = 120
          target = nil
          best_d = 999999.0
          j = 0
          while j < @enemies.size
            e = @enemies[j]
            if e[:hp] > 0
              ed = dist_sq(b[:x], b[:y], e[:x], e[:y])
              if ed < best_d
                best_d = ed
                target = e
              end
            end
            j += 1
          end
          if target
            dx = target[:x] - b[:x]
            dy = target[:y] - b[:y]
            d = Math.sqrt(dx * dx + dy * dy)
            d = 0.001 if d < 0.001
            b[:vx] = (dx / d) * 5.2
            b[:vy] = (dy / d) * 5.2
          else
            b[:vx] = -b[:vx] * 2.2
            b[:vy] = -b[:vy] * 2.2
          end
          on_parry_success(b[:x], b[:y])
        elsif d2 < 9.0 * 9.0
          b[:life] = 0
          hurt_player(b[:x], b[:y])
        end
      end
      i += 1
    end

    @bullets.reject! { |b| b[:life] <= 0 }
  end

  def update_gems
    i = 0
    while i < @gems.size
      g = @gems[i]
      g[:life] -= 1
      g[:bob] += 1
      d2 = dist_sq(@px, @py, g[:x], g[:y])
      if d2 < 36.0 * 36.0
        g[:x] += (@px - g[:x]) * 0.16
        g[:y] += (@py - g[:y]) * 0.16
      end
      if d2 < 12.0 * 12.0
        g[:life] = 0
        $total_gems += 1
        pts = 50 * combo_mult
        add_score(pts)
        @stamina = clamp_v(@stamina + 0.6, 0.0, @max_stamina)
        @combo_timer = $cfg[:combo_duration] if @combo > 0
        @fx.spawn_particles(g[:x], g[:y], 5, 10, 1.8)
        sfx(:gem, -1, 0.6, 1.0 + (combo_mult * 0.05))
        trace_event(:gem, { score: @score })
      end
      i += 1
    end
    @gems.reject! { |g| g[:life] <= 0 }
  end

  def update
    @t += 1
    $frame += 1

    # Allow exiting AUTO DEMO via tap or ESC/X
    if $bot_mode != :none && $scene_arg == :title
      if btnp(:mouse_l) || btnp(:esc)
        return_to_title
        return
      end
    end

    update_bot_input

    if @mode == :play
      $survived_frames += 1
      @fx.tick_screen_fx

      if @fx.hitstop > 0
        @fx.hitstop -= 1
        sync_stats
        trace({ scene: @mode, stage: @stage, px: @px.to_i, py: @py.to_i, hp: @hp, score: @score })
        return
      end

      if @stage_clear_timer > 0
        @stage_clear_timer -= 1
        update_gems
        @fx.update_entities
        if @stage_clear_timer == 0
          if @stage < 3
            @hp = clamp_v(@hp + 1, 1, @max_hp)
            start_stage(@stage + 1)
          else
            $cleared_all = true
            @mode = :clear
            stop_music
            sfx(:clear_fanfare, -1, 0.85)
            trace_event(:clear, { score: @score, stage: @stage })
          end
        end
        sync_stats
        trace({ scene: @mode, stage: @stage, px: @px.to_i, py: @py.to_i, hp: @hp, score: @score })
        return
      end

      if @combo_timer > 0
        @combo_timer -= 1
        @combo = 0 if @combo_timer == 0
      end

      update_player
      update_enemies
      update_bullets
      update_gems
      @fx.update_entities

      cfg = $stage_configs[@stage]
      if @stage_kills >= cfg[:target_kills] && @mode == :play
        @stage_clear_timer = 75
        @bullets.clear
        @enemies.clear
        sfx(:stage_clear, -1, 0.8)
        trace_event(:stage_clear, { stage: @stage, score: @score })
      end
    elsif @mode == :gameover || @mode == :clear
      if $bot_mode == :none && (btnp(1) || btnp(:enter) || btnp(:space) || btnp(:mouse_l))
        sfx(:select, -1, 0.7)
        return_to_title
        return
      end
    end

    sync_stats
    trace({ scene: @mode, stage: @stage, px: @px.to_i, py: @py.to_i, hp: @hp, score: @score })
  end

  def draw_player
    if @parry_timer > 0
      circ(@px, @py, 15, 12, 0.95)
      circ(@px, @py, 13, 7, 0.85)
    elsif @parry_flash > 0
      r = 24 - @parry_flash
      circ(@px, @py, r, 10, 0.95)
      circ(@px, @py, r - 3, 7, 0.75) if r > 4
      if @parry_flash > 5
        line(@px - 18, @py, @px + 18, @py, 7, 2, 0.85)
        line(@px, @py - 18, @px, @py + 18, 7, 2, 0.85)
      end
    elsif @parry_recover > 0
      circ(@px, @py, 10, 5, 0.55)
    end

    return if @inv_timer > 0 && (@inv_timer / 4) % 2 == 0
    p_frame = (@walk_anim / 10) % 2
    sid = spr_id(:hero, p_frame)
    spr(sid, @px - 8, @py - 8, @facing_left)
  end

  def draw_play_world
    bg(:cave, dim: 0.72)
    map(:arena, 0, 0, 0, 0)

    cx = $cfg[:arena_cx]
    cy = $cfg[:arena_cy]
    circ(cx, cy, 34, 1, 0.75)
    circ(cx, cy, 20, 1, 0.65)
    if @combo >= 4
      circ(cx, cy, 36 + ((@t / 6) % 3), 12, 0.4)
    end

    i = 0
    while i < @gems.size
      g = @gems[i]
      if !(g[:life] < 60 && (g[:life] / 4) % 2 == 0)
        by = Math.sin(g[:bob] * 0.14) * 2.0
        spr(:gem, g[:x] - 4, g[:y] - 4 + by)
      end
      i += 1
    end

    @fx.draw_afterimages

    i = 0
    while i < @enemies.size
      e = @enemies[i]
      ex = e[:x] - 8
      ey = e[:y] - 8
      anim_f = (e[:age] / 14) % 2
      if e[:state] == :telegraph
        line(e[:x], e[:y], e[:x] + e[:tx] * 44.0, e[:y] + e[:ty] * 44.0, 8, 1, 0.65)
        circ(e[:x], e[:y], 10 + (e[:timer] % 4), 8, 0.85)
      end
      if e[:flash] > 0 && (e[:flash] % 2 == 0)
        circfill(e[:x], e[:y], 7, 7, 0.85)
      else
        sid = spr_id(e[:kind], anim_f)
        spr(sid, ex, ey, e[:vx] < -0.1)
      end
      if e[:stun] > 0
        sx = e[:x] + Math.cos(@t * 0.25) * 6.0
        sy = e[:y] - 11
        circfill(sx, sy, 2, 10)
        circfill(e[:x] - Math.cos(@t * 0.25) * 6.0, sy, 2, 7)
      end
      i += 1
    end

    if @slash_timer > 0
      circ(@slash_x, @slash_y, 18, 7, 0.9)
      circ(@slash_x, @slash_y, 14, 12, 0.8)
    end

    draw_player

    i = 0
    while i < @bullets.size
      b = @bullets[i]
      if b[:friendly]
        circfill(b[:x], b[:y], 5, 12, 0.5)
        spr(:bolt_good, b[:x] - 4, b[:y] - 4)
      else
        circfill(b[:x], b[:y], 5, 8, 0.35)
        spr(:bolt_bad, b[:x] - 4, b[:y] - 4)
      end
      i += 1
    end

    @fx.draw_overlay_fx
  end

  def draw_hud
    rectfill(0, 0, 256, 18, 0, 0.92)
    line(0, 18, 256, 18, 5)

    i = 0
    while i < @max_hp
      spr(i < @hp ? :heart : :heart_empty, 4 + i * 9, 2)
      i += 1
    end

    s = 0
    while s < 3
      bx = 4 + s * 15
      rectfill(bx, 12, 13, 4, 1)
      fill = clamp_v(@stamina - s, 0.0, 1.0)
      w = (fill * 11.0).to_i
      rectfill(bx + 1, 13, w, 2, fill >= 1.0 ? 12 : 6) if w > 0
      rect(bx, 12, 13, 4, 5)
      s += 1
    end

    cfg = $stage_configs[@stage]
    print_text("STG #{@stage} #{@stage_kills}/#{cfg[:target_kills]}", 64, 5, 10)

    if @combo > 0
      ccol = combo_mult >= 4 ? 10 : 12
      print_text("x#{combo_mult}", 150, 3, ccol, 8, 1.0, :left, 0)
      cw = ((@combo_timer / $cfg[:combo_duration].to_f) * 28.0).to_i
      rectfill(150, 13, 28, 3, 1)
      rectfill(150, 13, cw, 3, ccol) if cw > 0
    end

    print_text("SC:#{@score}", 252, 5, 7, 8, 1.0, :right)

    if $bot_mode != :none && @mode == :play
      print_text("DEMO (TAP TO EXIT)", 128, 245, 14, 8, 0.85, :center, 0)
    end
  end

  def draw_modal(title, sub, col)
    rectfill(32, 74, 192, 108, 0, 0.92)
    rect(32, 74, 192, 108, col)
    print_text(title, 128, 84, col, 16, 1.0, :center, 0)
    print_text(sub, 128, 106, 7, 8, 1.0, :center)
    print_text("SCORE  : #{@score}", 128, 122, 10, 8, 1.0, :center)
    print_text("KILLS  : #{$total_kills}   PARRIES: #{$total_parries}", 128, 134, 12, 8, 1.0, :center)
    print_text("MAX COMBO: #{@max_combo}", 128, 146, 11, 8, 1.0, :center)
    if (@t / 28) % 2 == 0
      print_text("PRESS [Z] FOR TITLE", 128, 164, 7, 8, 1.0, :center)
    end
  end

  def draw
    cls(0)
    if @mode == :gameover
      camera(0, 0)
      draw_play_world
      camera(0, 0)
      draw_hud
      draw_modal("GAME OVER", "SLAIN IN STAGE #{@stage}", 8)
      return
    elsif @mode == :clear
      camera(0, 0)
      draw_play_world
      camera(0, 0)
      draw_hud
      draw_modal("VICTORY!", "ALL 3 STAGES CLEARED!", 10)
      return
    end

    @fx.apply_camera
    draw_play_world

    camera(0, 0)
    draw_hud

    if @stage_clear_timer > 0
      rectfill(44, 108, 168, 36, 0, 0.88)
      rect(44, 108, 168, 36, 10)
      print_text("STAGE #{@stage} CLEAR!", 128, 115, 10, 8, 1.0, :center, 0)
      sub = @stage < 3 ? "HP +1  NEXT STAGE..." : "CHAMPION OF THE ARENA!"
      print_text(sub, 128, 129, 7, 8, 1.0, :center)
    end
  end
end

run TitleScene.new

__END__
# ============================================================
# Sprites (Standard PICO-8 Palette 0)
# ============================================================
@SPRITE :wall 16x16
5555555555555555
5666666556666665
5655555556555555
5655555556555555
5555555555555555
5111111111111115
5555555555555555
5555666666655555
5555655555555555
5555655555555555
5555555555555555
5111111111111115
5555555555555555
5666666556666665
5655555556555555
1111111111111111

@SPRITE :floor 16x16
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111511111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
1111111111111110
0000000000000000

@SPRITE :hero 16x16
......0080......
....00CCCC00....
...0CC77CCCC0...
...00FFFFFF00...
...0FF0FF0FF0..0
....0FFFFFF0..07
..000CCCCCC00070
.0A70CC77CC0670.
.0AC0CC77CC060..
.0AA0CCCCCC00...
..000CC00CC0....
....01100110....
....000..000....
................
................
................
---
................
......0080......
....00CCCC00....
...0CC77CCCC0...
...00FFFFFF00..0
...0FF0FF0FF0.07
....0FFFFFF0.070
..000CCCCCC0070.
.0A70CC77CC060..
.0AC0CC77CC00...
.0AA0CCCCCC0....
..000CC0.0CC0...
...0110...0110..
...000.....000..
................
................

@SPRITE :slime 16x16
................
.....000000.....
...00BBBBBB00...
..0BB77BBBBBB0..
.0BBB7BBBBBBBB0.
.0BBB0BBBB0BBB0.
.0BBB0BBBB0BBB0.
.0BBBBBBBBBBBB0.
..033BBBBBB330..
...0000000000...
................
................
................
................
................
................
---
................
................
....00000000....
..00BBBBBBBB00..
.0BB77BBBBBBBB0.
0BBBB0BBBB0BBBB0
0BBBB0BBBB0BBBB0
0BBBBBBBBBBBBBB0
.033BBBBBBBB330.
..000000000000..
................
................
................
................
................
................

@SPRITE :mage 16x16
......0000......
.....022220.....
....02DDDD20....
...02DDDDDD20...
..000222222000..
....00000000....
....00A00A00....
....00000000....
...02DDDDDD20...
..022DAAAA2220..
..020DDDDDD020..
....02DDDD20....
....02200220....
....000..000....
................
................
---
......0000......
.....022220.....
....02DDDD20....
...02DDDDDD20...
..000222222000..
....00000000....
....00800800....
....00000000....
..002DDDDDD200..
.0222DAAAA22220.
.020.DDDDDD.020.
....02DDDD20....
...0220..0220...
...000....000...
................
................

@SPRITE :knight 16x16
....00....00....
...0800000080...
...0555555550...
..055665566550..
..055085580550..
...0555555550...
..005888888500..
.067588AA885760.
.06658888885660.
..005555555500..
...0550000550...
...0550..0550...
...000....000...
................
................
................
---
................
....00....00....
...0800000080...
...0555555550...
..055665566550..
..0550A55A0550..
...0555555550...
..005888888500..
.067588AA885760.
.06658888885660.
..005555555500..
..0550....0550..
..0550....0550..
..000......000..
................
................

@SPRITE :bolt_bad 8x8
..0000..
.088E80.
08E77E80
08777780
08E77E80
.088880.
..0000..
........

@SPRITE :bolt_good 8x8
..0000..
.0CC7C0.
0C7777C0
0C7AA7C0
0C7777C0
.0CCCC0.
..0000..
........

@SPRITE :gem 8x8
...00...
..0AA0..
.0A77A0.
0A7AA9A0
0AA999A0
.0A99A0.
..0AA0..
...00...

@SPRITE :heart 8x8
.00..00.
08800880
08788880
08888880
.088880.
..0880..
...00...
........

@SPRITE :heart_empty 8x8
.00..00.
05500550
05055050
05000050
.050050.
..0550..
...00...
........

# ============================================================
# Arena Tilemap & Objects
# ============================================================
@MAP :arena 0 0
W = :wall
F = :floor

WWWWWWWWWWWWWWWW
WWWWWWWWWWWWWWWW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WFFFFFFFFFFFFFFW
WWWWWWWWWWWWWWWW

@OBJECTS :arena
player 120 128

# ============================================================
# Sound Effects & BGM
# ============================================================
@SFX :select
wave:pulse freq:523->784 dur:0.08 env:decay vol:0.55

@SFX :dash_slash
wave:noise freq:700->220 dur:0.09 env:decay vol:0.55

@SFX :slash_hit
wave:square freq:320->160 dur:0.07 env:punch vol:0.60

@SFX :parry_cast
wave:triangle freq:440->620 dur:0.06 env:decay vol:0.45

@SFX :parry_ok
wave:pulse freq:660->1320 dur:0.18 env:arp vol:0.75

@SFX :parry_whiff
wave:saw freq:190->120 dur:0.12 env:drop vol:0.50

@SFX :enemy_shoot
wave:triangle freq:520->260 dur:0.08 env:decay vol:0.45

@SFX :knight_charge
wave:saw freq:160->320 dur:0.16 env:attack vol:0.55

@SFX :enemy_die
wave:noise freq:420->90 dur:0.16 env:decay vol:0.65

@SFX :gem
wave:sine freq:784->1175 dur:0.08 env:decay vol:0.50

@SFX :player_hit
wave:noise freq:260->70 dur:0.24 env:drop vol:0.75

@SFX :stage_clear
wave:pulse freq:523->1046 dur:0.32 env:arp vol:0.70

@SFX :clear_fanfare
wave:square freq:523->1046 dur:0.50 env:arp vol:0.75

@SFX :gameover
wave:saw freq:330->110 dur:0.45 env:drop vol:0.70

@MUSIC :bgm
ch0: wave=pulse speed=8 e4 g4 b4 g4 a4 g4 e4 d4 e4 g4 b4 d5 c5 b4 a4 g4
ch1: wave=triangle speed=8 e3 r b2 r a2 r e3 r c3 r g2 r d3 r b2 r
ch2: wave=noise speed=8 c5 r r c5 c5 r c5 r c5 r r c5 c5 r c5 r
