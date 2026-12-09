config(
  title: "RECOIL GUNBOOTS",
  width: 320,
  height: 240,
  save_id: "recoil_gunboots",
  save_salt: "p6g72rgb"
)

# --- CLI Test & Debug Hooks ---
$scene_arg = arg(:scene, :title)
$stage_arg = arg(:stage, 1)
$bot_mode  = arg(:bot, :none)     # :none | :idle | :mash | :human
$god_mode  = arg(:god, false)

# --- Shallow Config Tables ---
$cfg = {
  w: 320,
  h: 240,
  tile: 16,
  cols: 20,
  gravity: 0.21,
  max_fall: 4.5,
  slam_vy: 7.4,
  move_acc: 0.54,
  move_max: 2.40,
  air_acc: 0.40,
  friction: 0.78,
  jump_vy: -4.55,
  coyote_frames: 6,
  jump_buf_frames: 7,
  recoil_vy: -3.45,
  max_shells: 4,
  shot_cd: 8,
  pellets: 4,
  pellet_spd: 6.6,
  pellet_life: 16,
  stomp_vy: -4.35,
  slam_bounce_vy: -4.85,
  dash_vx: 4.2,
  dash_frames: 8,
  dash_cd: 26,
  hp_max: 5,
  inv_frames: 60,
  hitstop_stomp: 4,
  hitstop_kill: 3,
  hitstop_hurt: 5,
  hitstop_slam: 4,
  miasma_grace: 200,
  miasma_base_spd: 0.22,
  miasma_stage_inc: 0.035,
  combo_window: 145,
  total_stages: 6
}

$enemy_specs = {
  slime:  { hp: 1, spd: 0.65, score: 100, stomp: true,  bullet_immune: false, shoot_cd: 0 },
  bat:    { hp: 1, spd: 0.90, score: 140, stomp: true,  bullet_immune: false, shoot_cd: 0 },
  hopper: { hp: 1, spd: 0.78, score: 180, stomp: false, bullet_immune: false, shoot_cd: 0 },
  golem:  { hp: 2, spd: 0.45, score: 220, stomp: true,  bullet_immune: true,  shoot_cd: 0 },
  turret: { hp: 2, spd: 0.0,  score: 200, stomp: true,  bullet_immune: false, shoot_cd: 145, orb_spd: 1.55 }
}
$enemy_order = [:slime, :bat, :hopper, :golem, :turret]

$stage_syms = [:stage1, :stage2, :stage3, :stage4, :stage5, :stage6]
$stage_names = [
  "1: SUNKEN ENTRY",
  "2: MOSSY WELL",
  "3: IRON CRYPT",
  "4: SPIKE GAUNTLET",
  "5: EMBER VAULT",
  "6: ABYSSAL CORE"
]

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$stage = 1
$frame = 0
$score = 0
$best_score = save_get("best_score", 0).to_i
$best_stage = save_get("best_stage", 1).to_i
$survived_frames = 0
$hits_taken = 0
$kills = 0
$stomps = 0
$shots_fired = 0
$max_combo = 0
$max_stage_reached = 1
$clears = 0
$peak_score = 0
$peak_survived = 0

$px = 160.0
$py = 32.0
$hp = $cfg[:hp_max]
$shells = $cfg[:max_shells]
$map_h_px = 768.0
$game_inst = nil

# --- Verification & Balance Hooks ---
def uk_verify
  raise "Invalid screen dims" if $cfg[:w] != 320 || $cfg[:h] != 240
  stone_id = spr_id(:stone)
  cracked_id = spr_id(:cracked)
  spike_id = spr_id(:spike)
  bounce_id = spr_id(:bounce)
  grounded_types = [:slime, :hopper, :golem, :turret]

  $stage_syms.each do |sym|
    sz = map_size(sym)
    raise "Stage #{sym} width != 20 (#{sz[0]})" if sz[0] != 20
    raise "Stage #{sym} height too small (#{sz[1]})" if sz[1] < 40
    spawns = map_objects(:player, sym)
    raise "Missing :player in #{sym}" if spawns.empty?
    goals = mfind(:goal, sym)
    raise "Missing :goal in #{sym}" if goals.empty?

    # Check static map & object placement invariants
    map_reset(sym)
    map_use(sym)
    objs = map_objects(nil, sym)
    objs.each do |o|
      cx = (o[:x] / 16).to_i
      cy = (o[:y] / 16).to_i
      t = mget(cx, cy)
      if t == stone_id || t == cracked_id || t == spike_id
        raise "#{sym}: #{o[:type]} buried in tile at (#{cx},#{cy})"
      end
      if grounded_types.index(o[:type])
        below = mget(cx, cy + 1)
        if below != stone_id && below != cracked_id
          raise "#{sym}: #{o[:type]} floating without floor at (#{cx},#{cy})"
        end
      end
    end

    bounces = mfind(:bounce, sym)
    bounces.each do |pt|
      bx = pt[0]
      by = pt[1]
      above1 = mget(bx, by - 1)
      above2 = mget(bx, by - 2)
      below = mget(bx, by + 1)
      if above1 == stone_id || above2 == stone_id || above1 == spike_id
        raise "#{sym}: bounce blocked above at (#{bx},#{by})"
      end
      if below == spike_id
        raise "#{sym}: bounce placed on spike at (#{bx},#{by})"
      end
    end
  end

  raise "Invalid HP: #{$hp}" if $hp < 0 || $hp > $cfg[:hp_max]
  raise "Invalid shells: #{$shells}" if $shells < 0 || $shells > $cfg[:max_shells]
  raise "Negative score: #{$score}" if $score < 0
  if $px < 0.0 || $px > $cfg[:w].to_f
    raise "Player X out of shaft: #{$px}"
  end
  if $py < -32.0 || $py > $map_h_px + 32.0
    raise "Player Y out of shaft: #{$py}"
  end
  true
end

def check_balance
  best_s = $score > $peak_score ? $score : $peak_score
  best_f = $survived_frames > $peak_survived ? $survived_frames : $peak_survived
  {
    score: best_s,
    survived_frames: best_f,
    hits: $hits_taken,
    kills: $kills,
    stomps: $stomps,
    shots: $shots_fired,
    max_combo: $max_combo,
    stage_reached: $max_stage_reached,
    clears: $clears
  }
end

# --- Helper Math ---
def clamp_val(v, lo, hi)
  return lo if v < lo
  return hi if v > hi
  v
end

def abs_val(v)
  v < 0 ? -v : v
end

class RecoilGunbootsGame
  def initialize
    @light_surf = create_surface($cfg[:w], $cfg[:h], :gpu)
    clear_surface(@light_surf, nil)
    @cursor = 0
    @demo_mode = false
    @bot_timer = 0
    @bot_dir = :none
    @bot_b1 = false
    @bot_b2 = false
    @bot_b1_prev = false
    @bot_b2_prev = false
    @bot_react_cd = 0

    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @on_ground = false
    @coyote = 0
    @jump_buf = 0
    @shot_cd = 0
    @slamming = false
    @dash_timer = 0
    @dash_cd = 0
    @inv_timer = 0
    @hitstop = 0
    @shake = 0
    @combo = 0
    @combo_timer = 0
    @cam_y = 0.0
    @miasma_y = -24.0
    @stage_frames = 0
    @stage_clear_timer = 0
    @flash_timer = 0
    @muzzle_flash = 0

    @enemies = []
    @pellets = []
    @ebullets = []
    @particles = []
    @popups = []
    @rings = []

    if $scene_arg == :play
      start_game($stage_arg, $bot_mode != :none)
    else
      $scene = :title
      music(:bgm, 0.55)
    end
  end

  def start_game(stage_num, is_demo)
    @demo_mode = is_demo
    $stage = clamp_val(stage_num.to_i, 1, $cfg[:total_stages])
    $max_stage_reached = $stage if $stage > $max_stage_reached
    $scene = :play
    $score = 0
    $survived_frames = 0
    $hits_taken = 0
    $kills = 0
    $stomps = 0
    $shots_fired = 0
    $max_combo = 0
    $clears = 0
    $hp = $cfg[:hp_max]
    @combo = 0
    @combo_timer = 0
    @stage_clear_timer = 0
    load_stage($stage)
    music(:bgm, 0.65)
  end

  def load_stage(stage_num)
    sym = $stage_syms[stage_num - 1]
    map_reset(sym)
    map_use(sym)
    sz = map_size(sym)
    @map_cols = sz[0]
    @map_rows = sz[1]
    $map_h_px = (@map_rows * $cfg[:tile]).to_f

    spawns = map_objects(:player, sym)
    if spawns.size > 0
      $px = spawns[0][:x].to_f
      $py = spawns[0][:y].to_f
    else
      $px = 152.0
      $py = 32.0
    end

    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @on_ground = false
    @coyote = 0
    @jump_buf = 0
    @shot_cd = 0
    @slamming = false
    @dash_timer = 0
    @dash_cd = 0
    @inv_timer = 30
    @hitstop = 0
    @shake = 0
    $shells = $cfg[:max_shells]
    @miasma_y = -32.0
    @stage_frames = 0
    @cam_y = clamp_val($py - 90.0, 0.0, $map_h_px - $cfg[:h].to_f)

    @enemies.clear
    @pellets.clear
    @ebullets.clear
    @particles.clear
    @popups.clear
    @rings.clear
    @muzzle_flash = 0

    objs = map_objects(nil, sym)
    objs.each do |o|
      tp = o[:type]
      next if tp == :player
      spec = $enemy_specs[tp]
      next unless spec
      dir = rand(2) == 0 ? 1 : -1
      scd = spec[:shoot_cd] > 0 ? (30 + rand(spec[:shoot_cd])) : 0
      @enemies << {
        type: tp,
        x: o[:x].to_f,
        y: o[:y].to_f,
        base_y: o[:y].to_f,
        vx: spec[:spd] * dir,
        vy: 0.0,
        hp: spec[:hp],
        dir: dir,
        shoot_cd: scd,
        phase: rand(60),
        flash: 0
      }
    end
  end

  def solid_tile?(t)
    return false unless t
    t == spr_id(:stone) || t == spr_id(:cracked)
  end

  def tile_at_px(wx, wy)
    cx = (wx / 16.0).floor
    cy = (wy / 16.0).floor
    return spr_id(:stone) if cx < 0 || cx >= @map_cols
    return nil if cy < 0 || cy >= @map_rows
    mget(cx, cy)
  end

  def box_hits_solid?(x, y, w, h)
    x0 = (x / 16.0).floor
    x1 = ((x + w - 0.01) / 16.0).floor
    y0 = (y / 16.0).floor
    y1 = ((y + h - 0.01) / 16.0).floor
    cy = y0
    while cy <= y1
      cx = x0
      while cx <= x1
        if cx < 0 || cx >= @map_cols
          return true
        end
        if cy >= 0 && cy < @map_rows
          t = mget(cx, cy)
          return true if solid_tile?(t)
        end
        cx += 1
      end
      cy += 1
    end
    false
  end

  def add_particle(x, y, vx, vy, col, life, size = 2)
    return if @particles.size >= 90
    @particles << { x: x, y: y, vx: vx, vy: vy, col: col, life: life, max_life: life, size: size }
  end

  def burst_particles(x, y, col, count, spd = 2.2)
    i = 0
    while i < count
      ang = rand() * 6.283
      sp = 0.5 + rand() * spd
      add_particle(x, y, Math.cos(ang) * sp, Math.sin(ang) * sp - 0.5, col, 14 + rand(12), 2)
      i += 1
    end
  end

  def add_popup(x, y, text, col)
    return if @popups.size >= 16
    @popups << { x: x, y: y, text: text, col: col, life: 36 }
  end

  def add_score(pts)
    mult = 1 + (@combo > 7 ? 7 : @combo)
    gained = pts * mult
    $score += gained
    $peak_score = $score if $score > $peak_score
    gained
  end

  def reload_shells(play_sfx)
    if $shells < $cfg[:max_shells]
      $shells = $cfg[:max_shells]
      sfx(:reload) if play_sfx
    end
  end

  # --- Bot Input Logic ---
  def update_bot_inputs
    @bot_b1_prev = @bot_b1
    @bot_b2_prev = @bot_b2
    return if $bot_mode == :none

    if $bot_mode == :idle
      @bot_dir = :none
      @bot_b1 = false
      @bot_b2 = false
      return
    end

    if $bot_mode == :mash
      @bot_dir = ($frame / 18) % 2 == 0 ? :right : :left
      @bot_b1 = ($frame % 4 == 0)
      @bot_b2 = ($frame % 11 == 0)
      return
    end

    # :human bot: reaction delay + cadence + 14% miss rate
    @bot_timer -= 1
    if @bot_timer <= 0
      @bot_timer = 6 + rand(6)
      if rand(100) < 14
        @bot_b1 = false
        @bot_b2 = false
        return
      end

      px_c = $px + 6.0
      py_c = $py + 7.0
      below_t = tile_at_px(px_c, $py + 22.0)
      below_deep = tile_at_px(px_c, $py + 46.0)
      spike_below = (below_t == spr_id(:spike)) || (below_deep == spr_id(:spike))
      cracked_below = (below_t == spr_id(:cracked)) || (below_deep == spr_id(:cracked))

      # Look for nearby enemies below or at same level
      target_e = nil
      best_d = 99999.0
      threat_close = false
      @enemies.each do |e|
        dy = (e[:y] + 8.0) - py_c
        dx = (e[:x] + 8.0) - px_c
        if dy >= -10.0 && dy < 84.0
          d = abs_val(dx) + abs_val(dy) * 0.6
          if d < best_d
            best_d = d
            target_e = e
          end
        end
        if abs_val(dx) < 22.0 && abs_val(dy) < 18.0
          threat_close = true
        end
      end

      @ebullets.each do |b|
        if abs_val(b[:x] - px_c) < 26.0 && abs_val(b[:y] - py_c) < 26.0
          threat_close = true
        end
      end

      @bot_b1 = false
      @bot_b2 = false

      if @on_ground
        # On a ledge: always move toward an opening (or cracked block) to descend!
        if cracked_below
          @bot_dir = :none
          @bot_b1 = true
        else
          found_dir = nil
          step = 1
          while step <= 10
            lx = px_c - step * 16.0
            rx = px_c + step * 16.0
            l_open = lx > 16.0 && !solid_tile?(tile_at_px(lx, $py + 20.0))
            r_open = rx < 304.0 && !solid_tile?(tile_at_px(rx, $py + 20.0))
            if l_open && tile_at_px(lx, $py + 20.0) != spr_id(:spike)
              found_dir = :left
              break
            end
            if r_open && tile_at_px(rx, $py + 20.0) != spr_id(:spike)
              found_dir = :right
              break
            end
            step += 1
          end
          @bot_dir = found_dir ? found_dir : (px_c < 160.0 ? :right : :left)
          if threat_close || spike_below || rand(100) < 12
            @bot_b1 = true
          elsif @dash_cd == 0 && rand(100) < 25
            @bot_b2 = true
          end
        end
      else
        # In mid-air: steer away from spikes/hoppers, toward stompable enemies or open space
        if spike_below
          @bot_dir = px_c < 160.0 ? :right : :left
          @bot_b1 = true if $shells > 0
        elsif target_e && target_e[:type] == :hopper && abs_val((target_e[:x] + 8.0) - px_c) < 28.0
          if (target_e[:y] - $py) > 6.0 && $shells > 0
            @bot_dir = (target_e[:x] + 8.0) > px_c ? :right : :left
            @bot_b1 = true
          else
            @bot_dir = (target_e[:x] + 8.0) > px_c ? :left : :right
          end
        elsif target_e && target_e[:type] != :hopper
          dx = (target_e[:x] + 8.0) - px_c
          if abs_val(dx) > 6.0
            @bot_dir = dx > 0.0 ? :right : :left
          else
            @bot_dir = :none
            if (target_e[:y] - $py) > 10.0 && @vy > 0.4
              @bot_b2 = true
            end
          end
          if $shells > 0 && @vy > 2.2 && abs_val(dx) < 22.0 && !@bot_b2
            @bot_b1 = true
          elsif $shells > 0 && (target_e[:y] - $py) > 16.0 && (target_e[:y] - $py) < 68.0 && abs_val(dx) < 18.0 && !@bot_b2
            @bot_b1 = true
          end
        else
          if px_c < 44.0
            @bot_dir = :right
          elsif px_c > 276.0
            @bot_dir = :left
          else
            @bot_dir = rand(3) == 0 ? :none : (@facing > 0 ? :right : :left)
          end
          if cracked_below && $shells > 0
            @bot_b1 = true
          elsif @vy > 3.2 && $shells > 0 && rand(100) < 40
            @bot_b1 = true
          end
        end
      end
    end
  end

  def in_held?(key)
    if $bot_mode == :none
      return btn(key)
    end
    return @bot_b1 if key == 1
    return @bot_b2 if key == 2
    @bot_dir == key
  end

  def in_pressed?(key)
    if $bot_mode == :none
      return btnp(key)
    end
    return (@bot_b1 && !@bot_b1_prev) if key == 1
    return (@bot_b2 && !@bot_b2_prev) if key == 2
    false
  end

  def update
    $frame += 1
    update_bot_inputs

    if $scene == :title
      update_title
    elsif $scene == :play
      update_play
    elsif $scene == :gameover || $scene == :victory
      update_end_screen
    end

    trace({
      scene: $scene,
      stage: $stage,
      px: $px.to_i,
      py: $py.to_i,
      hp: $hp,
      shells: $shells,
      score: $score,
      combo: @combo
    })
  end

  def update_title
    if btnp(:up) || btnp(:down)
      @cursor = 1 - @cursor
      sfx(:select)
    end

    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if mx >= 84 && mx <= 236 && my >= 134 && my <= 160
        sfx(:confirm)
        start_game($stage_arg, false)
        return
      elsif mx >= 84 && mx <= 236 && my >= 168 && my <= 194
        sfx(:confirm)
        $bot_mode = :human
        start_game($stage_arg, true)
        return
      end
    end

    if btnp(1) || btnp(2)
      sfx(:confirm)
      if @cursor == 0
        start_game($stage_arg, false)
      else
        $bot_mode = :human
        start_game($stage_arg, true)
      end
    end
  end

  def update_end_screen
    if btnp(:mouse_l) || btnp(1) || btnp(2)
      sfx(:confirm)
      if $scene == :victory
        $bot_mode = :none if @demo_mode
        $scene = :title
        music(:bgm, 0.55)
      else
        start_game(1, @demo_mode)
      end
    end
  end

  def update_play
    # Tap top-right DEMO/MENU button to return to title
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if mx >= 270 && mx <= 318 && my >= 2 && my <= 18
        sfx(:cancel)
        $bot_mode = :none if @demo_mode
        @demo_mode = false
        $scene = :title
        music(:bgm, 0.55)
        return
      end
    end

    if @flash_timer > 0
      @flash_timer -= 1
    end
    if @muzzle_flash > 0
      @muzzle_flash -= 1
    end

    if @shake > 0
      @shake -= 1
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    if @stage_clear_timer > 0
      @stage_clear_timer -= 1
      if @stage_clear_timer == 0
        if $stage < $cfg[:total_stages]
          $stage += 1
          $max_stage_reached = $stage if $stage > $max_stage_reached
          load_stage($stage)
        else
          save_records
          $scene = :victory
          sfx(:clear)
        end
      end
      return
    end

    $survived_frames += 1
    $peak_survived = $survived_frames if $survived_frames > $peak_survived
    @stage_frames += 1

    # Combo decay
    if @combo > 0
      @combo_timer -= 1
      if @combo_timer <= 0
        @combo = 0
      end
    end

    # Timers
    @shot_cd -= 1 if @shot_cd > 0
    @dash_cd -= 1 if @dash_cd > 0
    @inv_timer -= 1 if @inv_timer > 0
    @jump_buf -= 1 if @jump_buf > 0
    if in_pressed?(1)
      @jump_buf = $cfg[:jump_buf_frames]
    end

    # Horizontal movement
    move_dir = 0
    move_dir -= 1 if in_held?(:left)
    move_dir += 1 if in_held?(:right)
    if move_dir != 0
      @facing = move_dir
    end

    if @dash_timer > 0
      @dash_timer -= 1
      @vx = @facing * $cfg[:dash_vx]
      @vy = 0.0
      add_particle($px + 6.0, $py + 8.0, -@facing * 1.2, 0.0, 9, 8, 2)
    else
      acc = @on_ground ? $cfg[:move_acc] : $cfg[:air_acc]
      if move_dir != 0
        @vx += move_dir * acc
        @vx = clamp_val(@vx, -$cfg[:move_max], $cfg[:move_max])
      else
        @vx *= $cfg[:friction]
        @vx = 0.0 if abs_val(@vx) < 0.08
      end
    end

    # Button 1: Jump (ground/coyote) OR Gunboots Recoil Shot (air)
    if @jump_buf > 0
      if @on_ground || @coyote > 0
        @vy = $cfg[:jump_vy]
        @on_ground = false
        @coyote = 0
        @jump_buf = 0
        @slamming = false
        sfx(:jump)
        burst_particles($px + 6.0, $py + 14.0, 6, 5, 1.4)
      elsif @shot_cd == 0 && $shells > 0
        fire_gunboots
        @jump_buf = 0
      end
    end

    # Button 2: Dive Slam (air) OR Ground Dash (ground)
    if in_pressed?(2)
      if !@on_ground && !@slamming
        @slamming = true
        @vy = $cfg[:slam_vy]
        @vx *= 0.35
        sfx(:slam)
      elsif @on_ground && @dash_cd == 0
        @dash_timer = $cfg[:dash_frames]
        @dash_cd = $cfg[:dash_cd]
        sfx(:dash)
      end
    end

    # Gravity
    if @dash_timer == 0
      if @slamming
        @vy = $cfg[:slam_vy]
      else
        @vy += $cfg[:gravity]
        @vy = $cfg[:max_fall] if @vy > $cfg[:max_fall]
      end
    end

    # Move X with collision
    nx = $px + @vx
    if box_hits_solid?(nx, $py, 12.0, 14.0)
      step_x = @vx > 0.0 ? 0.5 : -0.5
      while !box_hits_solid?($px + step_x, $py, 12.0, 14.0)
        $px += step_x
      end
      @vx = 0.0
    else
      $px = nx
    end
    $px = clamp_val($px, 0.0, ($cfg[:w] - 12).to_f)

    # Move Y with collision
    was_ground = @on_ground
    @on_ground = false
    ny = $py + @vy
    if box_hits_solid?($px, ny, 12.0, 14.0)
      if @vy > 0.0
        while !box_hits_solid?($px, $py + 0.5, 12.0, 14.0)
          $py += 0.5
        end
        # If slamming onto cracked block, break it!
        if @slamming
          broke = break_cracked_below($px, $py + 15.0)
          if broke
            @vy = -2.2
            @slamming = false
            @hitstop = $cfg[:hitstop_slam]
            @shake = 6
            reload_shells(true)
          else
            @on_ground = true
            @vy = 0.0
            @slamming = false
            @shake = 4
            burst_particles($px + 6.0, $py + 14.0, 9, 7, 2.0)
            reload_shells(!was_ground)
          end
        else
          @on_ground = true
          @vy = 0.0
          reload_shells(!was_ground)
        end
      else
        while !box_hits_solid?($px, $py - 0.5, 12.0, 14.0)
          $py -= 0.5
        end
        @vy = 0.0
      end
    else
      $py = ny
    end

    if @on_ground
      @coyote = $cfg[:coyote_frames]
      @slamming = false
    else
      @coyote -= 1 if @coyote > 0
    end

    # Check special tiles (coins, bounce, spikes, goal)
    check_player_tiles

    # Update miasma pressure from top
    if @stage_frames > $cfg[:miasma_grace]
      m_spd = $cfg[:miasma_base_spd] + ($stage - 1) * $cfg[:miasma_stage_inc]
      @miasma_y += m_spd
      if @miasma_y < @cam_y - 40.0
        @miasma_y = @cam_y - 40.0
      end
    end
    if $py + 4.0 < @miasma_y
      hurt_player(true)
    end

    # Update pellets, enemies, enemy bullets, particles, popups
    update_pellets
    update_enemies
    update_ebullets
    update_particles
    update_popups
    update_rings

    # Smooth camera follow
    target_cam = clamp_val($py - 88.0, 0.0, $map_h_px - $cfg[:h].to_f)
    @cam_y += (target_cam - @cam_y) * 0.16
  end

  def fire_gunboots
    $shells -= 1
    $shots_fired += 1
    @shot_cd = $cfg[:shot_cd]
    @slamming = false
    @vy = $cfg[:recoil_vy]
    @shake = 3
    @muzzle_flash = 5
    sfx(:shot)

    # Spawn downward spread pellets
    spreads = [-1.4, -0.45, 0.45, 1.4]
    spreads.each do |svx|
      @pellets << {
        x: $px + 5.0,
        y: $py + 13.0,
        vx: svx,
        vy: $cfg[:pellet_spd],
        life: $cfg[:pellet_life]
      }
    end
    burst_particles($px + 6.0, $py + 15.0, 10, 6, 1.8)
  end

  def break_cracked_below(px, py)
    broke = false
    cx0 = (px / 16.0).floor
    cx1 = ((px + 11.0) / 16.0).floor
    cy = (py / 16.0).floor
    cx = cx0
    while cx <= cx1
      if cx >= 0 && cx < @map_cols && cy >= 0 && cy < @map_rows
        if mget(cx, cy) == spr_id(:cracked)
          mdel(cx, cy)
          broke = true
          burst_particles(cx * 16.0 + 8.0, cy * 16.0 + 8.0, 4, 8, 2.5)
          sfx(:kill)
          add_score(40)
        end
      end
      cx += 1
    end
    broke
  end

  def check_player_tiles
    x0 = ($px / 16.0).floor
    x1 = (($px + 11.0) / 16.0).floor
    y0 = ($py / 16.0).floor
    y1 = (($py + 13.0) / 16.0).floor
    cy = y0
    while cy <= y1
      cx = x0
      while cx <= x1
        if cx >= 0 && cx < @map_cols && cy >= 0 && cy < @map_rows
          t = mget(cx, cy)
          if t == spr_id(:coin)
            mdel(cx, cy)
            @combo_timer = $cfg[:combo_window] if @combo > 0
            g = add_score(50)
            sfx(:coin)
            burst_particles(cx * 16.0 + 8.0, cy * 16.0 + 8.0, 10, 6, 1.8)
            add_popup(cx * 16.0, cy * 16.0, "+#{g}", 10)
          elsif t == spr_id(:bounce)
            @vy = -5.8
            @on_ground = false
            @slamming = false
            reload_shells(true)
            sfx(:jump)
            burst_particles(cx * 16.0 + 8.0, cy * 16.0 + 4.0, 11, 6, 2.0)
          elsif t == spr_id(:spike)
            hurt_player(false)
          elsif t == spr_id(:goal)
            $clears += 1
            $hp += 1 if $hp < $cfg[:hp_max]
            g = 500 * $stage
            $score += g
            $peak_score = $score if $score > $peak_score
            save_records
            trace_event(:clear, { stage: $stage, score: $score })
            sfx(:clear)
            @stage_clear_timer = 45
            return
          end
        end
        cx += 1
      end
      cy += 1
    end
  end

  def hurt_player(from_miasma)
    return if @inv_timer > 0 || $god_mode || @stage_clear_timer > 0
    $hp -= 1
    $hits_taken += 1
    @combo = 0
    @inv_timer = $cfg[:inv_frames]
    @hitstop = $cfg[:hitstop_hurt]
    @shake = 7
    @flash_timer = 8
    @slamming = false
    @vy = from_miasma ? 2.6 : -4.2
    sfx(:hit)
    burst_particles($px + 6.0, $py + 7.0, 8, 10, 2.8)
    trace_event(:hit, { stage: $stage, hp: $hp, miasma: from_miasma })

    if $hp <= 0
      $hp = 0
      save_records
      trace_event(:dead, { stage: $stage, score: $score, survived: $survived_frames })
      $scene = :gameover
      sfx(:gameover)
    end
  end

  def save_records
    if $score > $best_score
      $best_score = $score
      save_set("best_score", $best_score)
    end
    if $stage > $best_stage
      $best_stage = $stage
      save_set("best_stage", $best_stage)
    end
  end

  def update_pellets
    @pellets.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:life] -= 1
      next if p[:life] <= 0

      cx = (p[:x] / 16.0).floor
      cy = (p[:y] / 16.0).floor
      if cx < 0 || cx >= @map_cols || cy < 0 || cy >= @map_rows
        p[:life] = 0
        next
      end
      t = mget(cx, cy)
      if t == spr_id(:cracked)
        mdel(cx, cy)
        p[:life] = 0
        burst_particles(cx * 16.0 + 8.0, cy * 16.0 + 8.0, 4, 7, 2.2)
        sfx(:kill)
        add_score(40)
        next
      elsif t == spr_id(:stone)
        p[:life] = 0
        add_particle(p[:x], p[:y], -p[:vx] * 0.3, -1.2, 6, 8, 1)
        next
      end

      @enemies.each do |e|
        next if e[:hp] <= 0
        if p[:x] >= e[:x] - 2.0 && p[:x] <= e[:x] + 16.0 && p[:y] >= e[:y] - 2.0 && p[:y] <= e[:y] + 16.0
          p[:life] = 0
          spec = $enemy_specs[e[:type]]
          if spec[:bullet_immune]
            sfx(:clang)
            add_particle(p[:x], p[:y], -p[:vx] * 0.5, -1.5, 7, 10, 2)
          else
            damage_enemy(e, 1, false)
          end
          break
        end
      end
    end
    @pellets.reject! { |p| p[:life] <= 0 }
  end

  def damage_enemy(e, dmg, by_stomp)
    e[:hp] -= dmg
    e[:flash] = 6
    if e[:hp] <= 0
      $kills += 1
      spec = $enemy_specs[e[:type]]
      if by_stomp
        $stomps += 1
        @combo += 1
        $max_combo = @combo if @combo > $max_combo
        @combo_timer = $cfg[:combo_window]
        @hitstop = $cfg[:hitstop_stomp]
      else
        @hitstop = $cfg[:hitstop_kill]
      end
      g = add_score(spec[:score])
      @shake = 4
      sfx(:kill)
      burst_particles(e[:x] + 8.0, e[:y] + 8.0, 9, 10, 2.6)
      add_popup(e[:x], e[:y] - 4.0, "+#{g}", 10)
      trace_event(:kill, { type: e[:type], stomp: by_stomp, combo: @combo })
    else
      sfx(:stomp)
      burst_particles(e[:x] + 8.0, e[:y] + 8.0, 7, 4, 1.5)
    end
  end

  def update_enemies
    @enemies.each do |e|
      next if e[:hp] <= 0
      e[:phase] += 1
      e[:flash] -= 1 if e[:flash] > 0
      tp = e[:type]

      if tp == :bat
        nx = e[:x] + e[:vx]
        if box_hits_solid?(nx, e[:y], 14.0, 12.0)
          e[:vx] = -e[:vx]
        else
          e[:x] = nx
        end
        e[:y] = e[:base_y] + Math.sin(e[:phase] * 0.08) * 10.0
      elsif tp == :turret
        e[:shoot_cd] -= 1
        if e[:shoot_cd] <= 0
          e[:shoot_cd] = $enemy_specs[:turret][:shoot_cd]
          dy = abs_val(e[:y] - $py)
          if dy < 140.0
            dx = ($px + 6.0) - (e[:x] + 8.0)
            dy_p = ($py + 7.0) - (e[:y] + 8.0)
            len = Math.sqrt(dx * dx + dy_p * dy_p)
            len = 1.0 if len < 1.0
            spd = $enemy_specs[:turret][:orb_spd]
            @ebullets << {
              x: e[:x] + 8.0,
              y: e[:y] + 8.0,
              vx: (dx / len) * spd,
              vy: (dy_p / len) * spd,
              life: 140
            }
          end
        end
      else
        # Ground patrol (slime, hopper, golem)
        nx = e[:x] + e[:vx]
        ahead_x = e[:vx] > 0.0 ? (nx + 14.0) : nx
        has_floor = solid_tile?(tile_at_px(ahead_x, e[:y] + 18.0))
        if box_hits_solid?(nx, e[:y], 14.0, 14.0) || !has_floor
          e[:vx] = -e[:vx]
        else
          e[:x] = nx
        end
      end

      # Player collision check
      if $px + 11.0 > e[:x] + 1.0 && $px + 1.0 < e[:x] + 15.0 &&
         $py + 13.0 > e[:y] + 1.0 && $py + 1.0 < e[:y] + 15.0
        spec = $enemy_specs[tp]
        stomp_hit = (@vy > 0.0 || @slamming) && ($py + 10.0 < e[:y] + 10.0)
        if stomp_hit && spec[:stomp]
          dmg = @slamming ? 2 : 1
          @vy = @slamming ? $cfg[:slam_bounce_vy] : $cfg[:stomp_vy]
          @slamming = false
          reload_shells(true)
          sfx(:stomp)
          @rings << { x: e[:x] + 8.0, y: e[:y] + 8.0, r: 4.0, col: 10, life: 10 }
          damage_enemy(e, dmg, true)
        else
          hurt_player(false)
        end
      end
    end
    @enemies.reject! { |e| e[:hp] <= 0 }
  end

  def update_ebullets
    @ebullets.each do |b|
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      b[:life] -= 1
      if solid_tile?(tile_at_px(b[:x], b[:y]))
        b[:life] = 0
        next
      end
      if b[:x] >= $px && b[:x] <= $px + 12.0 && b[:y] >= $py && b[:y] <= $py + 14.0
        b[:life] = 0
        hurt_player(false)
      end
    end
    @ebullets.reject! { |b| b[:life] <= 0 }
  end

  def update_particles
    @particles.each do |pt|
      pt[:x] += pt[:vx]
      pt[:y] += pt[:vy]
      pt[:vy] += 0.08
      pt[:life] -= 1
    end
    @particles.reject! { |pt| pt[:life] <= 0 }
  end

  def update_popups
    @popups.each do |pp|
      pp[:y] -= 0.45
      pp[:life] -= 1
    end
    @popups.reject! { |pp| pp[:life] <= 0 }
  end

  def update_rings
    @rings.each do |rg|
      rg[:r] += 1.8
      rg[:life] -= 1
    end
    @rings.reject! { |rg| rg[:life] <= 0 }
  end

  def draw
    if $scene == :title
      draw_title
    elsif $scene == :play
      draw_play
    elsif $scene == :gameover || $scene == :victory
      draw_play
      draw_end_overlay
    end
  end

  def draw_title
    cls(1)
    bg(:cave, dim: 0.35, scroll_y: -($frame * 0.3))

    # Decorative title box
    rectfill(36, 28, 248, 72, 1)
    rect(36, 28, 248, 72, 9)
    print_text("RECOIL GUNBOOTS", 160, 46, 10, 8, 2.0, :center, 0)
    print_text("DESCENT OF THE RUIN SHAFT", 160, 74, 7, 8, 1.0, :center, 0)

    # Preview hero sprite
    spr(:hero, 152, 108, false, ($frame / 18) % 2)

    # [ PLAY ] button
    p_bg = @cursor == 0 ? 9 : 1
    p_bd = @cursor == 0 ? 10 : 5
    rectfill(84, 134, 152, 26, p_bg)
    rect(84, 134, 152, 26, p_bd)
    print_text("PLAY", 160, 143, 7, 8, 1.0, :center, 0)

    # [ AUTO DEMO ] button
    d_bg = @cursor == 1 ? 12 : 1
    d_bd = @cursor == 1 ? 7 : 5
    rectfill(84, 168, 152, 26, d_bg)
    rect(84, 168, 152, 26, d_bd)
    print_text("AUTO DEMO", 160, 177, 7, 8, 1.0, :center, 0)

    print_text("BEST:#{$best_score}  MAX STG:#{$best_stage}", 160, 204, 10, 8, 1.0, :center, 0)
    print_text("Z/1:JUMP+BLAST  X/2:SLAM/DASH", 160, 222, 6, 8, 1.0, :center, 0)
  end

  def draw_play
    cls(1)
    bg(:cave, dim: 0.30, scroll_y: -(@cam_y * 0.25))

    sx = @shake > 0 ? rand(-3..3) : 0
    sy = @shake > 0 ? rand(-3..3) : 0
    cam_i = @cam_y.to_i
    camera(sx, cam_i + sy)

    # Tilemap
    map($stage_syms[$stage - 1])

    # Miasma ceiling hazard
    my_i = @miasma_y.to_i
    if my_i > cam_i - 16
      h_m = my_i - (cam_i - 16)
      h_m = 260 if h_m > 260
      rectfill(0, cam_i - 16, 320, h_m, 2)
      rectfill(0, my_i - 3, 320, 3, 8)
    end

    # Enemies
    @enemies.each do |e|
      ey = e[:y].to_i
      next if ey < cam_i - 20 || ey > cam_i + 260
      if e[:flash] > 0 && (e[:flash] % 2 == 0)
        pal(8, 7)
      end
      fr = (e[:phase] / 14) % 2
      spr(e[:type], e[:x].to_i, ey, e[:vx] < 0.0, fr)
      pal()
    end

    # Pellets & Enemy bullets
    @pellets.each do |p|
      spr(:pellet, (p[:x] - 4.0).to_i, (p[:y] - 4.0).to_i)
    end
    @ebullets.each do |b|
      spr(:ebullet, (b[:x] - 4.0).to_i, (b[:y] - 4.0).to_i)
    end

    # Player
    if @inv_timer == 0 || (@inv_timer / 4) % 2 == 0
      pfr = @on_ground ? (($frame / 10) % 2) : 1
      spr(:hero, $px.to_i - 2, $py.to_i - 2, @facing < 0, pfr)
    end

    # Additive muzzle cone & stomp rings
    blend(:add)
    if @muzzle_flash > 0
      mx = $px.to_i + 6
      my = $py.to_i + 14
      trifill(mx, my, mx - 12, my + 24, mx + 12, my + 24, 9)
      circfill(mx, my + 4, 8, 10)
    end
    @rings.each do |rg|
      circ(rg[:x].to_i, rg[:y].to_i, rg[:r].to_i, rg[:col])
    end
    blend(:normal)

    # Particles
    @particles.each do |pt|
      rectfill(pt[:x].to_i, pt[:y].to_i, pt[:size], pt[:size], pt[:col])
    end

    # Popups
    @popups.each do |pp|
      print_text(pp[:text], pp[:x].to_i, pp[:y].to_i, pp[:col], 8, 1.0, :left, 0)
    end

    # GPU Lightmap (player + muzzle + miasma glow)
    set_target(@light_surf)
    cls(1)
    blend(:erase)
    circfill($px.to_i + 6 - sx, $py.to_i + 7 - cam_i - sy, 76, 7)
    @pellets.each do |p|
      circfill(p[:x].to_i - sx, p[:y].to_i - cam_i - sy, 18, 7)
    end
    blend(:normal)
    set_target(nil)
    camera()
    clip()
    blend(:normal)
    pal()

    draw_surface(@light_surf, 0, 0, 0.32, :mul)

    if @flash_timer > 0
      rect(0, 20, 320, 220, 8)
      rect(1, 21, 318, 218, 8)
      rect(2, 22, 316, 216, 8)
    end

    # --- HUD (always 320x240 safe) ---
    rectfill(0, 0, 320, 20, 0)
    i = 0
    while i < $cfg[:hp_max]
      if i < $hp
        spr(:heart, 6 + i * 10, 6)
      else
        rect(6 + i * 10, 7, 7, 6, 5)
      end
      i += 1
    end

    j = 0
    while j < $cfg[:max_shells]
      if j < $shells
        spr(:shell, 64 + j * 10, 6)
      else
        rect(64 + j * 10, 7, 7, 6, 5)
      end
      j += 1
    end

    print_text("SC:#{$score}", 104, 6, 10, 8, 1.0, :left, 0)
    print_text("STG #{$stage}/#{$cfg[:total_stages]}", 198, 6, 7, 8, 1.0, :center, 0)
    if @combo > 1
      print_text("x#{@combo}", 246, 6, 9, 8, 1.0, :center, 0)
    end

    # Top-right MENU/DEMO button
    rectfill(272, 3, 44, 14, @demo_mode ? 12 : 5)
    rect(272, 3, 44, 14, 7)
    print_text(@demo_mode ? "DEMO" : "MENU", 294, 6, 7, 8, 1.0, :center, 0)

    if @stage_clear_timer > 0
      rectfill(70, 96, 180, 36, 1)
      rect(70, 96, 180, 36, 10)
      print_text("STAGE #{$stage} CLEAR!", 160, 110, 10, 8, 1.0, :center, 0)
    end
  end

  def draw_end_overlay
    rectfill(52, 64, 216, 108, 1)
    rect(52, 64, 216, 108, $scene == :victory ? 10 : 8)
    title = $scene == :victory ? "RUINS CONQUERED!" : "GAME OVER"
    tcol = $scene == :victory ? 10 : 8
    print_text(title, 160, 80, tcol, 8, 1.5, :center, 0)
    print_text("SCORE: #{$score}", 160, 108, 7, 8, 1.0, :center, 0)
    print_text("STAGE: #{$stage}  KILLS: #{$kills}", 160, 124, 6, 8, 1.0, :center, 0)
    print_text("TAP / Z TO RETRY", 160, 148, 10, 8, 1.0, :center, 0)
  end
end

$game_inst = RecoilGunbootsGame.new
run($game_inst)

__END__
@PALETTE 1
1: #141022  # Deep ruin shadow
2: #4A1E4D  # Miasma purple
3: #1B6B46  # Ruin moss green
4: #7A442C  # Cracked wood/earth
5: #4A4E69  # Stone shadow slate
6: #9A9EB8  # Stone midtone
7: #FFF4E8  # Bright highlight
8: #FF294D  # Danger crimson
9: #FF8811  # Gunboots flame orange
A: #FFE033  # Gold / muzzle spark
B: #38E56B  # Slime / spring green
C: #2EB5FF  # Visor / energy cyan
D: #7E6BC4  # Bat / ruin indigo

@SPRITE :hero 16x16 pal:1
....11111111....
...1CCCCCCCC1...
..1CC77CCCCCC1..
..111111111111..
...1155555511...
..155666666551..
..156766666651..
...1555555551...
....11999911....
....19A11A91....
....19911991....
....15511551....
...1991..1991...
...1AA1..1AA1...
....11....11....
................
---
....11111111....
...1CCCCCCCC1...
..1CC77CCCCCC1..
..111111111111..
..115555555511..
.15566666666551.
..115555555511..
....11999911....
....19A11A91....
...1991..1991...
...1AA1..1AA1...
...19A1..1A91...
...1A91..19A1...
....11....11....
................
................

@SPRITE :slime 16x16 pal:1
................
.....111111.....
...11BBBBBB11...
..1BB77BBBBBB1..
.1BBB7BBBBBBBB1.
.1BBB1BBBB1BBB1.
.1BBB1BBBB1BBB1.
.1BBBBBBBBBBBB1.
..133BBBBBB331..
...1111111111...
................
................
................
................
................
................
---
................
................
....11111111....
..11BB77BBBB11..
.1BBBBBBBBBBBB1.
.1BBB1BBBB1BBB1.
.1BBB1BBBB1BBB1.
.133BBBBBBBB331.
..111111111111..
................
................
................
................
................
................
................

@SPRITE :bat 16x16 pal:1
................
.11..........11.
1DD1..1111..1DD1
1DDD11DDDD11DDD1
1D1DDD8DD8DDD1D1
11.1DDDDDDDD1.11
....11DDDD11....
.....11..11.....
................
................
................
................
................
................
................
................
---
................
................
....11111111....
...1DDDDDDDD1...
..1DDD8DD8DDD1..
.111DDDDDDDD111.
1DD111DDDD111DD1
11....1111....11
................
................
................
................
................
................
................
................

@SPRITE :hopper 16x16 pal:1
.......11.......
..1...1881...1..
.181.187781.181.
.18818888881881.
..188888888881..
.18811888811881.
.18817888871881.
.18888888888881.
..188222222881..
..181..11..181..
.181........181.
.11..........11.
................
................
................
................
---
......1..1......
..1..181181..1..
.181.187781.181.
..181888888181..
.18888888888881.
.18811888811881.
.18817888871881.
..188222222881..
..181.1..1.181..
.181........181.
.11..........11.
................
................
................
................
................

@SPRITE :golem 16x16 pal:1
...1111111111...
..166776666661..
.16666666666661.
.16555555555561.
.1651C1551C1561.
.16555555555561.
.16665555556661.
..155555555551..
.16655555555661.
.16655666655661.
.15555655655551.
..11555..55511..
...1551..1551...
...111....111...
................
................
---
...1111111111...
..166776666661..
.16666666666661.
.16555555555561.
.1651C1551C1561.
.16555555555561.
.16665555556661.
..155555555551..
.16655555555661.
.16655666655661.
.15555655655551.
..11551..15511..
...1551..1551...
...111....111...
................
................

@SPRITE :turret 16x16 pal:1
....11111111....
...1556666551...
..156766666651..
..156618816651..
..156687786651..
..155518815551..
...1555555551...
..155665566551..
..155665566551..
..155555555551..
.11555555555511.
.15555555555551.
.11111111111111.
................
................
................
---
....11111111....
...1556666551...
..156766666651..
..15661AA16651..
..1566A77A6651..
..15551AA15551..
...1555555551...
..155665566551..
..155665566551..
..155555555551..
.11555555555511.
.15555555555551.
.11111111111111.
................
................
................

@SPRITE :stone 16x16 pal:1
1111111111111111
1666666166666661
1655555165555551
1655555165555551
1111111111111111
1666166666661661
1655165555551651
1655165555551651
1111111111111111
1666666616666661
1655555516555551
1655555516555551
1111111111111111
1661666666661661
1551555555551551
1111111111111111

@SPRITE :cracked 16x16 pal:1
1111111111111111
1944441444444491
1494414444414441
1444144494441441
1111444444444111
1444414444144441
1494441441444941
1444444114444441
1111144114411111
1444441441444441
1449414444149441
1444144444414441
1111444444444111
1444414444144441
1944441441444491
1111111111111111

@SPRITE :spike 16x16 pal:1
................
................
................
................
................
..1..........1..
..17........17..
.1681..11..1681.
.1681.1781.1681.
1668816688166881
1658816588165881
1555815558155581
1555515555155551
1111111111111111
................
................

@SPRITE :bounce 16x16 pal:1
................
................
................
................
................
................
..111111111111..
.17BBBBBBBBBB71.
.1B3333333333B1.
..111111111111..
....16611661....
....15511551....
...1666116661...
..155555555551..
..111111111111..
................

@SPRITE :coin 16x16 pal:1
................
......1111......
....11AAAA11....
...1AA77AAAA1...
..1AA77AAAAAA1..
..1AA7AAAAAAA1..
..1AAAA99AAAA1..
..1AAA9999AAA1..
..1AAAA99AAAA1..
...1AAAAAAAA1...
....11AAAA11....
......1111......
................
................
................
................

@SPRITE :goal 16x16 pal:1
..111111111111..
.16666666666661.
1651111111111561
161CCCCCCCCCC161
161CC77CCCCCC161
161C77CCCCCCC161
161CCCCCCCCCC161
161CCCC77CCCC161
161CCCC77CCCC161
161CCCCCCCCCC161
161CCCCCCCCCC161
161CCCCCCCCCC161
161CCCCCCCCCC161
161CCCCCCCCCC161
1611111111111161
1111111111111111

@SPRITE :pellet 8x8 pal:1
..1111..
.1A77A1.
1A7777A1
19A77A91
199AA991
.199991.
..1111..
........

@SPRITE :ebullet 8x8 pal:1
..1111..
.187781.
18788781
18888881
12888821
.122221.
..1111..
........

@SPRITE :shell 8x8 pal:1
..1111..
.1A77A1.
.1AAAA1.
.199991.
.188881.
.188881.
.111111.
........

@SPRITE :heart 8x8 pal:1
.11..11.
18811881
18788881
18888881
.188881.
..1881..
...11...
........

@MAP :stage1
W = :stone
X = :cracked
^ = :spike
B = :bounce
C = :coin
G = :goal
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W.....WWWWWWWW.....W
W..C............C..W
W..W...XXXXXX...W..W
W..W............W..W
W..WWWW......WWWW..W
W..................W
W......W....W......W
W..C...W....W...C..W
W..WWWW......WWWW..W
W..................W
W....XXX....XXX....W
W..................W
W..W...WWWWWW...W..W
W..W............W..W
W..W..C......C..W..W
W..WWWW......WWWW..W
W..................W
W......XXXXXX......W
W......XXXXXX......W
W......XXXXXX......W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W........WW........W
W..C.....WW.....C..W
W..XXXXXX..XXXXXX..W
W..................W
W....WWWWWWWWWW....W
W..................W
W..W............W..W
W..W..C......C..W..W
W..WWWW......WWWW..W
W..................W
W......XXXXXX......W
W......XXXXXX......W
W..C............C..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage1
player 144 32
slime 112 32
bat 144 128
slime 64 160
bat 224 224
slime 128 224
bat 144 304
slime 64 368
slime 224 368
bat 144 464
slime 208 528

@MAP :stage2
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W.......WWWW.......W
W..C............C..W
W..XXXXX....XXXXX..W
W........WW........W
W........WW........W
W..WWW...WW...WWW..W
W........WW........W
W..C..B..WW..B..C..W
W..WWWW..WW..WWWW..W
W........WW........W
W....XX..WW..XX....W
W........WW........W
W..WWW...WW...WWW..W
W..C.....WW.....C..W
W......B.WW.B......W
W..WWWWW.WW.WWWWW..W
W..................W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W......WWWWWW......W
W..C............C..W
W..B............B..W
W..WWWW......WWWW..W
W........WW........W
W....XX..WW..XX....W
W........WW........W
W..WWWW..WW..WWWW..W
W..C.....WW.....C..W
W........WW........W
W..XXXX..WW..XXXX..W
W..................W
W....WWWWWWWWWW....W
W..C............C..W
W..B............B..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage2
player 144 32
slime 128 32
hopper 224 160
bat 80 192
slime 64 272
hopper 224 272
bat 144 400
slime 128 400
hopper 80 512
bat 224 544
slime 144 592

@MAP :stage3
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W....WWWWWWWWWW....W
W....W........W....W
W..C.W..XXXX..W.C..W
W....W........W....W
W....WWWW..WWWW....W
W..................W
W..WWWW......WWWW..W
W..W............W..W
W..W.C.XXXXXX.C.W..W
W..W............W..W
W..WWWW..WW..WWWW..W
W........WW........W
W....WWWWWWWWWW....W
W....W........W....W
W..C.W........W.C..W
W....W.XXXXXX.W....W
W....W.XXXXXX.W....W
W....WWWW..WWWW....W
W..................W
W..WWWW......WWWW..W
W..WWWW......WWWW..W
W..................W
WXXXXXXXXXXXXXXXXXXW
WXXXCXXXXXXXXCXXXXXW
WXXXXXXXXXXXXXXXXXXW
WXXXXXXXXXXXXXXXXXXW
W..................W
W....WWWWWWWWWW....W
W....W........W....W
W..C.W........W.C..W
W....W..XXXX..W....W
W....WWWW..WWWW....W
W..................W
W..WWWW......WWWW..W
W..W............W..W
W..W.C........C.W..W
W..WWWW......WWWW..W
W......XXXXXX......W
W......XXXXXX......W
W..C............C..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage3
player 144 32
golem 112 32
bat 144 128
turret 48 128
golem 224 192
slime 128 224
hopper 176 272
turret 256 336
golem 80 384
bat 144 464
golem 224 560
slime 64 608

@MAP :stage4
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W..WWWWWW..........W
W......C...........W
W....WWWWWW........W
W..........C.......W
W......WWWWWW......W
W............C.....W
W..^^....WWWWWW....W
W..WWWW............W
W..........C.......W
W............WWWW..W
W........WWWW......W
W......C...........W
W....WWWW..........W
W..C............^^.W
W..WWWW......WWWWW.W
W..................W
W.....XXXXXXXX.....W
W.....XXXXXXXX.....W
W.....XXXXXXXX.....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWWWW..........W
W..^^....C.........W
W....WWWWWW........W
W..........C.......W
W......WWWWWW......W
W............C..^^.W
W........WWWWWWWWW.W
W..................W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W......WWWWWW......W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W....XXX....XXX....W
W..C............C..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage4
player 48 32
slime 80 32
hopper 112 64
golem 144 96
bat 208 128
turret 240 176
slime 176 192
hopper 96 224
bat 144 288
golem 224 352
hopper 80 384
turret 112 416
golem 144 448
bat 144 512
slime 64 576
hopper 224 640

@MAP :stage5
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W.....WWWWWWWW.....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWW......WWWW..W
W..C............C..W
W......XXXXXX......W
W......XXXXXX......W
W..................W
W..WWWW......WWWW..W
W..................W
W..C............C..W
W..WWWW......WWWW..W
W........B.........W
W......XXXXXX......W
W......XXXXXX......W
W......XXXXXX......W
W..................W
W..WWWW......WWWW..W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWW......WWWW..W
W........B.........W
W......WWWWWW......W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWW......WWWW..W
W......XXXXXX......W
W......XXXXXX......W
W......XXXXXX......W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W....WWWWWWWWWW....W
W..C............C..W
W..B............B..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage5
player 144 32
golem 112 32
turret 48 64
turret 256 64
bat 144 128
turret 48 176
hopper 240 176
golem 64 224
turret 240 224
bat 144 320
turret 64 320
hopper 224 352
turret 48 448
golem 240 448
bat 144 496
turret 64 544
hopper 240 576
golem 144 688

@MAP :stage6
WWWWWWWWWWWWWWWWWWWW
W..................W
W..................W
W....WWWWWWWWWW....W
W....W........W....W
W..C.W..XXXX..W.C..W
W....WWWW..WWWW....W
W..................W
W..WWWW......WWWW..W
W..........C.......W
W......WWWWWW......W
W..C...............W
W..WWWWWW..........W
W..........C.......W
W......WWWWWW......W
W............C..^^.W
W........WWWWWWWWW.W
W..................W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWW......WWWW..W
W........B.........W
W......WWWWWW......W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W....XXXXXXXXXX....W
W..C............C..W
W..WWWW......WWWW..W
W..................W
W..WWWW......WWWW..W
W..C............C..W
W......XXXXXX......W
W......XXXXXX......W
W......XXXXXX......W
W..................W
W..WWWW......WWWW..W
W..C............C..W
W......B....B......W
W..WWWW......WWWW..W
W......XXXXXX......W
W..C............C..W
W..WWWW......WWWW..W
W........GG........W
WWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage6
player 144 32
golem 112 32
turret 48 112
hopper 240 112
golem 144 144
bat 96 176
turret 160 208
bat 144 272
golem 64 352
turret 240 352
hopper 64 384
turret 240 384
bat 144 480
turret 64 544
hopper 240 544
golem 64 576
turret 240 576
hopper 80 672
golem 224 672

@SFX :jump
wave:pulse freq:320->680 dur:0.12 env:punch vol:0.65

@SFX :shot
wave:noise freq:280->90 dur:0.14 env:drop vol:0.80

@SFX :stomp
wave:triangle freq:440->180 dur:0.12 env:punch vol:0.75

@SFX :reload
wave:pulse12 freq:520->880 dur:0.10 env:arp vol:0.55

@SFX :hit
wave:noise freq:180->60 dur:0.22 env:drop vol:0.80

@SFX :kill
wave:phaser freq:560->240 dur:0.16 env:drop vol:0.70

@SFX :clang
wave:pulse12 freq:1200->900 dur:0.07 env:decay vol:0.60

@SFX :coin
wave:sine freq:880->1320 dur:0.12 env:arp vol:0.60

@SFX :slam
wave:saw freq:360->110 dur:0.16 env:drop vol:0.70

@SFX :dash
wave:noise freq:600->240 dur:0.09 env:drop vol:0.50

@SFX :select
wave:pulse12 freq:660->780 dur:0.05 env:decay vol:0.45

@SFX :confirm
wave:pulse12 freq:523->784->1046 dur:0.16 env:arp vol:0.65

@SFX :cancel
wave:triangle freq:392->261 dur:0.10 env:drop vol:0.50

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.35 env:arp vol:0.75

@SFX :gameover
wave:saw freq:320->220->90 dur:0.42 env:drop vol:0.75

@MUSIC :bgm
ch0: T148 L8 O5 wave=pulse vol=5 e4 r8 g8 b8 r8 a4 g4. e8 d8 e8 g4 a4 b8 >d8 <b4 a8 g8 e2 r4 r8 g8 b4 >d4. <b8 a8 g8 e8 d4 e8 g4 a8 g8 e4 d4 c4 d4 e2 r2
ch1: T148 L8 O4 wave=phaser vol=3 r4 e8 e8 r8 g8 r8 b8 c4. c8 d4 r4 e4 r8 g8 d4. d8 c4. <b8 a4 b4 >c4. c8 <b4 r8 b8 a4. a8 b4 r4 e4 g8 b8 a4 g8 d8 e2 r2
ch2: T148 L8 O3 wave=tri vol=6 e4 r8 e8 g8 r8 b4 a4 r8 a8 g8 r8 d4 c4 r8 c8 d8 r8 d4 e4 r8 e8 e8 r8 d4 c4 r8 c8 d8 r8 d4 e4 r8 e8 g8 r8 b4 a4 r8 a8 b8 r8 b4 e4 r8 e8 e2
ch3: T148 L16 O4 wave=noise vol=2 c r c r c r r c c r r c c r c r c r c r c r r c c r c c c r c r c r c r c r r c c r r c c r c r c r c r c r r c c r c c c r r c c r c r c r r c c r r c c r c r c r c r c r r c c r c c c r c r c r c r c r r c c r r c c r c r c r c r c r r c c r c c c r r c
