config(
  title: "RECALL CHAKRAM",
  width: 256,
  height: 256,
  save_id: "recall_chakram",
  save_salt: "p6g71chk"
)

# --- CLI Test & Debug Hooks ---
$scene_arg = arg(:scene, :title)
$stage_arg = arg(:stage, 1)
$bot_mode  = arg(:bot, :none)     # :none | :idle | :mash | :human
$god_mode  = arg(:god, false)

# --- Shallow Config Tables ---
$cfg = {
  w: 256,
  h: 256,
  margin: 14,
  player_spd: 1.95,
  player_hp_max: 5,
  inv_frames: 54,
  dash_spd: 4.8,
  dash_frames: 9,
  dash_cd: 34,
  throw_spd: 6.8,
  throw_max_dist: 108.0,
  throw_cd: 10,
  recall_spd: 9.4,
  recall_hit_r: 17.0,
  throw_hit_r: 10.0,
  hover_hit_r: 11.0,
  hover_max_frames: 150,
  blink_cd: 42,
  blink_grace_frames: 7,
  blink_slash_r: 28.0,
  combo_window: 130,
  hitstop_kill: 3,
  hitstop_blink: 4,
  hitstop_hurt: 5,
  spawn_min_dist: 68.0,
  relic_interval: 240,
  mash_lockout: 20
}

$enemy_specs = {
  imp:     { hp: 2, spd: 1.08, r: 6.5, score: 100, shoot_cd: 0 },
  lancer:  { hp: 2, spd: 0.78, r: 7.5, score: 180, dash_cd: 85, dash_spd: 3.5 },
  acolyte: { hp: 2, spd: 0.58, r: 7.0, score: 150, shoot_cd: 100, orb_spd: 2.15 }
}

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$frame = 0
$score = 0
$best_score = save_get("best_score", 0).to_i
$best_chain = save_get("best_chain", 0).to_i
$survived_frames = 0
$hits_taken = 0
$kills = 0
$recall_kills = 0
$blink_catches = 0
$max_chain = 0
$wave = 1
$total_spawned = 0
$peak_score = 0
$peak_survived = 0

$px = 128.0
$py = 128.0
$hp = $cfg[:player_hp_max]

$cx = 128.0
$cy = 128.0
$c_state = :held

$game_inst = nil

# --- Verification & Balance Hooks ---
def uk_verify
  raise "Invalid arena width" if $cfg[:w] <= 0 || $cfg[:h] <= 0
  raise "Invalid player HP: #{$hp}" if $hp < 0 || $hp > $cfg[:player_hp_max]
  raise "Negative score: #{$score}" if $score < 0
  if $px < 0.0 || $px > $cfg[:w].to_f || $py < 0.0 || $py > $cfg[:h].to_f
    raise "Player out of arena: (#{$px}, #{$py})"
  end
  valid_states = [:held, :flying, :hovering, :returning]
  raise "Invalid chakram state: #{$c_state}" unless valid_states.index($c_state)
  if $cx < -32.0 || $cx > 288.0 || $cy < -32.0 || $cy > 288.0
    raise "Chakram out of bounds: (#{$cx}, #{$cy})"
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
    max_chain: $max_chain,
    wave: $wave,
    recall_kills: $recall_kills,
    blink_catches: $blink_catches
  }
end

# --- Helper Math ---
def dist_sq(x0, y0, x1, y1)
  dx = x1 - x0
  dy = y1 - y0
  dx * dx + dy * dy
end

def clamp_val(v, lo, hi)
  return lo if v < lo
  return hi if v > hi
  v
end

# --- Title Scene ---
class TitleScene
  def initialize
    $scene = :title
    @tick = 0
    @cursor = 0
    $best_score = save_get("best_score", 0).to_i
    $best_chain = save_get("best_chain", 0).to_i
    music(:arena_bgm, true, 0.65)
  end

  def update
    @tick += 1
    if $scene_arg == :play
      start_play($bot_mode)
      return
    end

    if btnp(:up) || btnp(:down)
      @cursor = 1 - @cursor
      sfx(:select)
    end

    mx = mouse_x
    my = mouse_y
    if mx >= 68 && mx <= 188
      if my >= 146 && my <= 168
        @cursor = 0
        if btnp(:mouse_l)
          sfx(:confirm)
          start_play(:none)
          return
        end
      elsif my >= 176 && my <= 198
        @cursor = 1
        if btnp(:mouse_l)
          sfx(:confirm)
          start_play(:human)
          return
        end
      end
    end

    if btnp(1) || btnp(2) || btnp(:enter) || btnp(:space)
      sfx(:confirm)
      mode = @cursor == 0 ? :none : :human
      start_play(mode)
    end
  end

  def start_play(mode)
    $bot_mode = mode
    run ArenaScene.new($stage_arg)
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.58, tint: "#7A3048", scroll_x: @tick * 0.15, mirror_x: true)

    # Decorative spinning chakram behind title
    ang = (@tick * 4) % 360
    spr_ext(:chakram, 120, 46, ang, 2.2, 2.2, false, false, nil, 0.35)
    spr_ext(:hero, 120, 48, 0, 1.5, 1.5)

    print_text("RECALL CHAKRAM", 128, 86, 10, 16, 1.0, :center, 0, 2)
    print_text("THROW  REPOSITION  RECALL!", 128, 110, 7, 8, 1.0, :center, 0)

    if $best_score > 0
      print_text("BEST #{$best_score}  MAX CHAIN x#{$best_chain}", 128, 126, 15, 8, 1.0, :center, 0)
    end

    # [ PLAY ] button
    c0 = @cursor == 0 ? 10 : 5
    b0 = @cursor == 0 ? 9 : 1
    rectfill(68, 146, 120, 22, b0, 0.85)
    rect(68, 146, 120, 22, c0, 1)
    print_text("PLAY", 128, 153, @cursor == 0 ? 7 : 6, 8, 1.0, :center, 0)

    # [ AUTO DEMO ] button
    c1 = @cursor == 1 ? 12 : 5
    b1 = @cursor == 1 ? 1 : 0
    rectfill(68, 176, 120, 22, b1, 0.85)
    rect(68, 176, 120, 22, c1, 1)
    print_text("AUTO DEMO", 128, 183, @cursor == 1 ? 7 : 6, 8, 1.0, :center, 0)

    print_text("HOLD Z:THROW  REL:RECALL", 128, 218, 6, 8, 1.0, :center, 0)
    print_text("Z->X:BLINK  X:DASH", 128, 232, 13, 8, 1.0, :center, 0)
  end
end

# --- Main Arena Scene ---
class ArenaScene
  def initialize(start_wave = 1)
    $scene = :play
    $frame = 0
    $score = 0
    $survived_frames = 0
    $hits_taken = 0
    $kills = 0
    $recall_kills = 0
    $blink_catches = 0
    $max_chain = 0
    $wave = start_wave < 1 ? 1 : start_wave
    $total_spawned = 0

    @px = 128.0
    @py = 128.0
    @vx = 0.0
    @vy = 0.0
    @aim_x = 0.0
    @aim_y = -1.0
    @hp = $cfg[:player_hp_max]
    @inv_timer = 0
    @dash_timer = 0
    @dash_vx = 0.0
    @dash_vy = 0.0
    @dash_cd = 0
    @blink_cd = 0
    @blink_grace = 0
    @throw_cd = 0
    @mash_lock = 0
    @act1_buf = 0
    @act2_buf = 0
    @flip_x = false

    # Chakram state
    @c_state = :held # :held, :flying, :hovering, :returning
    @cx = @px
    @cy = @py
    @cvx = 0.0
    @cvy = 0.0
    @c_dist = 0.0
    @c_hover_timer = 0
    @c_angle = 0.0
    @c_chain = 0
    @c_trail = []

    @combo = 0
    @combo_timer = 0
    @hitstop = 0
    @shake = 0
    @wave_timer = 0
    @spawn_cd = 20
    @relic_timer = 140
    @gameover = false
    @gameover_timer = 0

    @enemies = []
    @telegraphs = []
    @orbs = []
    @relics = []
    @particles = []
    @popups = []

    # Bot state
    @bot_timer = 0
    @bot_dir_x = 0
    @bot_dir_y = 0
    @bot_hold1 = false
    @bot_prev_hold1 = false
    @bot_act2 = false
    @bot_reaction_age = 0

    # Offscreen GPU surfaces for decals and lightmap
    @decal_surf = create_surface(256, 256, :gpu)
    clear_surface(@decal_surf, nil)
    @light_surf = create_surface(256, 256, :gpu)
    clear_surface(@light_surf, nil)

    sync_globals
    spawn_wave_burst
    music(:arena_bgm, true, 0.72)
  end

  def sync_globals
    $px = @px
    $py = @py
    $hp = @hp
    $cx = @cx
    $cy = @cy
    $c_state = @c_state
  end

  def update
    $frame += 1

    # Corner tap [MENU] button to exit demo or return to title
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if mx >= 204 && mx <= 254 && my >= 2 && my <= 18
        sfx(:cancel)
        free_surfaces
        $scene_arg = :title
        $bot_mode = :none
        run TitleScene.new
        return
      end
    end

    if @gameover
      @gameover_timer += 1
      update_particles
      update_popups
      if @gameover_timer > 30
        if $bot_mode != :none
          if @gameover_timer > 110
            free_surfaces
            run ArenaScene.new($stage_arg)
          end
        elsif btnp(1) || btnp(2) || btnp(:mouse_l) || btnp(:enter)
          sfx(:confirm)
          free_surfaces
          run ArenaScene.new(1)
        end
      end
      return
    end

    $survived_frames += 1

    if @hitstop > 0
      @hitstop -= 1
      @shake -= 1 if @shake > 0
      return
    end

    @shake -= 1 if @shake > 0
    @inv_timer -= 1 if @inv_timer > 0
    @dash_cd -= 1 if @dash_cd > 0
    @blink_cd -= 1 if @blink_cd > 0
    @blink_grace -= 1 if @blink_grace > 0
    @throw_cd -= 1 if @throw_cd > 0
    @mash_lock -= 1 if @mash_lock > 0

    if @combo_timer > 0
      @combo_timer -= 1
      @combo = 0 if @combo_timer == 0
    end

    # Input buffering (7F)
    @act1_buf -= 1 if @act1_buf > 0
    @act2_buf -= 1 if @act2_buf > 0

    # Read player or bot input
    move_x, move_y, hold1, p1, p2, aim_tx, aim_ty = read_controls

    @act1_buf = 7 if p1
    @act2_buf = 7 if p2

    # Update aim direction from movement or bot aim target
    if aim_tx && aim_ty
      dx = aim_tx - @px
      dy = aim_ty - @py
      len = Math.sqrt(dx * dx + dy * dy)
      if len > 2.0
        @aim_x = dx / len
        @aim_y = dy / len
      end
    elsif move_x != 0 || move_y != 0
      len = Math.sqrt(move_x * move_x + move_y * move_y)
      @aim_x = move_x / len
      @aim_y = move_y / len
    end

    @flip_x = @aim_x < -0.1 if @aim_x.abs > 0.1

    # Player movement / dash
    if @dash_timer > 0
      @dash_timer -= 1
      @px += @dash_vx
      @py += @dash_vy
    else
      spd = $cfg[:player_spd]
      # Slight speed boost while unarmed to help reposition for recall!
      spd = spd * 1.12 if @c_state != :held
      if move_x != 0 || move_y != 0
        len = Math.sqrt(move_x * move_x + move_y * move_y)
        @vx = (move_x / len) * spd
        @vy = (move_y / len) * spd
      else
        @vx = 0.0
        @vy = 0.0
      end
      @px += @vx
      @py += @vy
    end

    m = $cfg[:margin].to_f
    @px = clamp_val(@px, m, ($cfg[:w] - m).to_f)
    @py = clamp_val(@py, m + 12.0, ($cfg[:h] - m).to_f)

    # Action 1 (Hold to extend, Release to recall)
    if @c_state == :held
      if @act1_buf > 0 && hold1 && @throw_cd <= 0 && @mash_lock <= 0
        throw_chakram
        @act1_buf = 0
      end
    elsif @c_state == :flying || @c_state == :hovering
      unless hold1
        # Penalize instant point-blank release (anti-mash)
        if @c_dist < 26.0 && @c_state == :flying
          @mash_lock = $cfg[:mash_lockout]
        end
        @blink_grace = $cfg[:blink_grace_frames]
        recall_chakram
      end
    end

    # Action 2: Blink to Chakram (Hold 1 + Tap 2, or slide-press within 7F of releasing 1) / Dash (when held)
    if @act2_buf > 0
      can_blink = (@c_state == :flying || @c_state == :hovering || (@c_state == :returning && @blink_grace > 0))
      if can_blink && @blink_cd <= 0
        @blink_grace = 0
        blink_to_chakram
        @act2_buf = 0
      elsif @c_state == :held && @dash_cd <= 0 && @dash_timer <= 0
        start_dash
        @act2_buf = 0
      end
    end

    update_chakram
    update_spawner
    update_telegraphs
    update_enemies
    update_orbs
    update_relics
    update_particles
    update_popups

    sync_globals
    trace({
      scene: $scene,
      wave: $wave,
      px: @px.to_i,
      py: @py.to_i,
      hp: @hp,
      score: $score,
      c_state: @c_state
    })
  end

  def read_controls
    if $bot_mode != :none
      return read_bot_controls
    end

    mx_dir = 0
    my_dir = 0
    mx_dir -= 1 if btn(:left)
    mx_dir += 1 if btn(:right)
    my_dir -= 1 if btn(:up)
    my_dir += 1 if btn(:down)

    hold1 = btn(1)
    p1 = btnp(1)
    p2 = btnp(2)

    [mx_dir, my_dir, hold1, p1, p2, nil, nil]
  end

  def read_bot_controls
    if $bot_mode == :idle
      return [0, 0, false, false, false, nil, nil]
    end

    if $bot_mode == :mash
      # Naive masher: walks back and forth and rapidly taps button 1 (3F hold / 3F release)
      dx = ($frame / 24) % 2 == 0 ? 1 : -1
      hold1 = ($frame % 6) < 3
      p1 = ($frame % 6) == 0
      return [dx, 0, hold1, p1, false, nil, nil]
    end

    # :human bot: 12F reaction delay / 7-12F cadence / 14% miss rate
    @bot_timer -= 1
    c_ax = nil
    c_ay = nil

    if @bot_timer <= 0
      @bot_timer = 7 + rand(6) # 7..12 frames decision cadence
      @bot_act2 = false

      # 14% human miss/hesitation rate
      if rand(100) >= 14
        dir_x, dir_y, want_hold1, want_p2, ax, ay = decide_human_action
        @bot_dir_x = dir_x
        @bot_dir_y = dir_y
        @bot_hold1 = want_hold1
        @bot_act2 = want_p2
        c_ax = ax
        c_ay = ay
      end
    end

    p1 = @bot_hold1 && !@bot_prev_hold1
    @bot_prev_hold1 = @bot_hold1
    p2 = @bot_act2
    @bot_act2 = false
    [@bot_dir_x, @bot_dir_y, @bot_hold1, p1, p2, c_ax, c_ay]
  end

  def decide_human_action
    # Find nearest threat (enemy or orb) that has existed >= 12 frames (reaction delay)
    nearest_e = nil
    best_ed2 = 999999.0
    @enemies.each do |e|
      next if e[:age] < 12
      d2 = dist_sq(@px, @py, e[:x], e[:y])
      if d2 < best_ed2
        best_ed2 = d2
        nearest_e = e
      end
    end

    nearest_orb = nil
    best_od2 = 999999.0
    @orbs.each do |o|
      next if o[:age] < 12
      d2 = dist_sq(@px, @py, o[:x], o[:y])
      if d2 < best_od2
        best_od2 = d2
        nearest_orb = o
      end
    end

    # Movement: evade close threats, else gravitate toward center/relics
    dx = 0
    dy = 0
    if nearest_orb && best_od2 < 2200.0
      dx = @px > nearest_orb[:x] ? 1 : -1
      dy = @py > nearest_orb[:y] ? 1 : -1
    elsif nearest_e && best_ed2 < 2600.0
      dx = @px > nearest_e[:x] ? 1 : -1
      dy = @py > nearest_e[:y] ? 1 : -1
    elsif !@relics.empty?
      rel = @relics[0]
      dx = rel[:x] > @px + 8.0 ? 1 : (rel[:x] < @px - 8.0 ? -1 : 0)
      dy = rel[:y] > @py + 8.0 ? 1 : (rel[:y] < @py - 8.0 ? -1 : 0)
    else
      # Stay near mid-arena to avoid corners
      dx = @px < 100.0 ? 1 : (@px > 156.0 ? -1 : 0)
      dy = @py < 100.0 ? 1 : (@py > 156.0 ? -1 : 0)
    end

    want_hold1 = @bot_hold1
    want_p2 = false
    ax = nil
    ay = nil

    if @c_state == :held && nearest_e && @throw_cd <= 0
      # Aim at nearest enemy with slight human inaccuracy, press & hold 1
      ax = nearest_e[:x] + (rand(15) - 7).to_f
      ay = nearest_e[:y] + (rand(15) - 7).to_f
      want_hold1 = true
    elsif @c_state == :flying || @c_state == :hovering
      # Keep holding 1 while extending; release to recall or tap 2 to blink!
      if nearest_e && best_ed2 < 900.0 && @blink_cd <= 0 && dist_sq(@px, @py, @cx, @cy) > 2500.0
        want_p2 = true
        want_hold1 = false
      elsif @c_state == :hovering && (@c_hover_timer > 16 || @enemies.size >= 2)
        want_hold1 = false
      elsif @c_state == :flying && @c_dist > 72.0 && @enemies.size >= 2
        want_hold1 = false
      else
        want_hold1 = true
      end
    else
      want_hold1 = false
    end

    [dx, dy, want_hold1, want_p2, ax, ay]
  end

  def throw_chakram
    @c_state = :flying
    @cx = @px + @aim_x * 8.0
    @cy = @py + @aim_y * 8.0
    @cvx = @aim_x * $cfg[:throw_spd]
    @cvy = @aim_y * $cfg[:throw_spd]
    @c_dist = 0.0
    @c_hover_timer = 0
    @c_chain = 0
    @throw_cd = $cfg[:throw_cd]
    @enemies.each { |e| e[:hit_this_swing] = false }
    sfx(:throw)
  end

  def recall_chakram
    @c_state = :returning
    @c_hover_timer = 0
    @enemies.each { |e| e[:hit_this_swing] = false }
    sfx(:recall)
    spawn_burst(@cx, @cy, 10, 8, 16)
  end

  def blink_to_chakram
    old_x = @px
    old_y = @py
    @px = clamp_val(@cx, $cfg[:margin].to_f, ($cfg[:w] - $cfg[:margin]).to_f)
    @py = clamp_val(@cy, ($cfg[:margin] + 12).to_f, ($cfg[:h] - $cfg[:margin]).to_f)
    @c_state = :held
    @blink_cd = $cfg[:blink_cd]
    @inv_timer = 22 if @inv_timer < 22
    $blink_catches += 1
    @hitstop = $cfg[:hitstop_blink]
    @shake = 5

    # Paint blink slash line onto decal surface
    render_to(@decal_surf) do
      line(old_x, old_y, @px, @py, 12, 3, 0.32)
      circ(@px, @py, 18, 7, 0.35)
    end
    spawn_burst(old_x, old_y, 12, 8, 16)
    spawn_burst(@px, @py, 7, 14, 20)
    sfx(:blink)

    # Shockwave slash around blink arrival
    r2 = $cfg[:blink_slash_r] * $cfg[:blink_slash_r]
    @enemies.each do |e|
      if dist_sq(@px, @py, e[:x], e[:y]) <= r2
        damage_enemy(e, 2, true)
      end
    end
    cleanup_dead_enemies
  end

  def start_dash
    @dash_timer = $cfg[:dash_frames]
    @dash_cd = $cfg[:dash_cd]
    @dash_vx = @aim_x * $cfg[:dash_spd]
    @dash_vy = @aim_y * $cfg[:dash_spd]
    @inv_timer = 12 if @inv_timer < 12
    sfx(:dash)
    spawn_burst(@px, @py, 12, 5, 12)
  end

  def update_chakram
    if @c_state == :held
      @cx = @px
      @cy = @py
      @c_trail.clear
      return
    end

    @c_angle = (@c_angle + 22.0) % 360.0
    @c_trail << [@cx, @cy]
    @c_trail.shift if @c_trail.size > 6

    if @c_state == :flying
      @cx += @cvx
      @cy += @cvy
      @c_dist += $cfg[:throw_spd]

      m = 12.0
      bounced = false
      if @cx < m
        @cx = m
        @cvx = @cvx.abs
        bounced = true
      elsif @cx > 256.0 - m
        @cx = 256.0 - m
        @cvx = -@cvx.abs
        bounced = true
      end
      if @cy < 24.0
        @cy = 24.0
        @cvy = @cvy.abs
        bounced = true
      elsif @cy > 256.0 - m
        @cy = 256.0 - m
        @cvy = -@cvy.abs
        bounced = true
      end
      sfx(:wall_hit) if bounced

      check_chakram_hits($cfg[:throw_hit_r], 1, false)

      if @c_dist >= $cfg[:throw_max_dist]
        @c_state = :hovering
        @c_hover_timer = 0
        @enemies.each { |e| e[:hit_this_swing] = false }
      end
    elsif @c_state == :hovering
      @c_hover_timer += 1
      check_chakram_hits($cfg[:hover_hit_r], 1, false)
    elsif @c_state == :returning
      dx = @px - @cx
      dy = @py - @cy
      d = Math.sqrt(dx * dx + dy * dy)
      if d <= $cfg[:recall_spd] + 6.0
        @cx = @px
        @cy = @py
        @c_state = :held
        @c_trail.clear
        sfx(:catch) if @c_chain == 0
        return
      end
      nx = dx / d
      ny = dy / d
      @cx += nx * $cfg[:recall_spd]
      @cy += ny * $cfg[:recall_spd]

      # Paint crimson recall scar onto persistent decal surface
      if $frame % 2 == 0
        render_to(@decal_surf) do
          pset(@cx.to_i, @cy.to_i, 8, 0.35)
        end
      end

      check_chakram_hits($cfg[:recall_hit_r], 3, true)
    end
  end

  def check_chakram_hits(hit_r, dmg, is_recall)
    r2 = hit_r * hit_r
    @enemies.each do |e|
      next if e[:hit_this_swing]
      if dist_sq(@cx, @cy, e[:x], e[:y]) <= r2 + e[:r] * e[:r]
        e[:hit_this_swing] = true
        damage_enemy(e, dmg, is_recall)
      end
    end
    cleanup_dead_enemies

    # Also slice relics with chakram!
    @relics.each do |rel|
      if dist_sq(@cx, @cy, rel[:x], rel[:y]) <= r2 + 64.0
        collect_relic(rel)
      end
    end
    @relics.reject! { |rel| rel[:dead] }
  end

  def damage_enemy(e, dmg, is_recall)
    e[:hp] -= dmg
    e[:flash] = 6
    if e[:hp] <= 0
      e[:dead] = true
      $kills += 1
      $recall_kills += 1 if is_recall
      @c_chain += 1
      $max_chain = @c_chain if @c_chain > $max_chain
      @combo += 1
      @combo_timer = $cfg[:combo_window]
      mult = is_recall ? (1 + @c_chain) : 1
      pts = e[:score] * mult
      $score += pts

      @hitstop = $cfg[:hitstop_kill]
      @shake = is_recall ? 4 : 2
      sfx(:kill, -1, 0.85, clamp_val(0.9 + @c_chain * 0.1, 0.9, 1.8))

      # Persistent slash decal on arena stone floor
      render_to(@decal_surf) do
        col = is_recall ? 8 : 2
        line(e[:x] - 6, e[:y] - 4, e[:x] + 6, e[:y] + 4, col, 2, 0.42)
        circfill(e[:x], e[:y], 3, 1, 0.25)
      end

      spawn_burst(e[:x], e[:y], is_recall ? 8 : 10, 10, 18)
      label = mult > 1 ? "+#{pts} x#{mult}!" : "+#{pts}"
      @popups << { x: e[:x], y: e[:y] - 6, text: label, col: is_recall ? 10 : 7, timer: 28 }
      trace_event(:kill, { kind: e[:kind], recall: is_recall, chain: @c_chain, score: $score })
    else
      # Knockback on non-lethal hit to group enemies for Recall!
      dx = e[:x] - @cx
      dy = e[:y] - @cy
      d = Math.sqrt(dx * dx + dy * dy)
      if d > 0.1
        e[:x] = clamp_val(e[:x] + (dx / d) * 6.0, 12.0, 244.0)
        e[:y] = clamp_val(e[:y] + (dy / d) * 6.0, 24.0, 244.0)
      end
      sfx(:slash)
      spawn_burst(e[:x], e[:y], 7, 5, 10)
    end
  end

  def cleanup_dead_enemies
    @enemies.reject! { |e| e[:dead] }
  end

  def collect_relic(rel)
    return if rel[:dead]
    rel[:dead] = true
    $score += 250
    @combo_timer = $cfg[:combo_window]
    if rel[:kind] == :heart && @hp < $cfg[:player_hp_max]
      @hp += 1
      @popups << { x: rel[:x], y: rel[:y] - 6, text: "+1 HP", col: 11, timer: 32 }
    else
      @blink_cd = 0
      @popups << { x: rel[:x], y: rel[:y] - 6, text: "+250 BLINK!", col: 10, timer: 32 }
    end
    sfx(:pickup)
    spawn_burst(rel[:x], rel[:y], 10, 10, 16)
  end

  def update_spawner
    @wave_timer += 1
    @spawn_cd -= 1
    @relic_timer -= 1

    # Periodic wave escalation
    if @wave_timer >= 420
      @wave_timer = 0
      $wave += 1
      sfx(:wave)
      @popups << { x: 128.0, y: 48.0, text: "WAVE #{$wave}", col: 10, timer: 45 }
    end

    # Keep action dense: spawn quickly when few enemies remain
    max_enemies = 4 + ($wave * 2)
    max_enemies = 14 if max_enemies > 14

    if @enemies.size + @telegraphs.size < 2 && @spawn_cd > 16
      @spawn_cd = 16
    end

    if @spawn_cd <= 0 && @enemies.size + @telegraphs.size < max_enemies
      count = 1 + ($wave / 3)
      count = 3 if count > 3
      (1..count).each { |_| schedule_enemy_spawn }
      base_cd = 82 - ($wave * 6)
      base_cd = 38 if base_cd < 38
      @spawn_cd = base_cd
    end

    # Spawn center-biased relics to reward leaving corners
    if @relic_timer <= 0 && @relics.size < 2
      rx = 64.0 + rand(128).to_f
      ry = 68.0 + rand(120).to_f
      kind = (@hp < $cfg[:player_hp_max] && rand(100) < 35) ? :heart : :relic
      @relics << { x: rx, y: ry, kind: kind, timer: 360, dead: false }
      @relic_timer = $cfg[:relic_interval]
    end
  end

  def spawn_wave_burst
    (1..3).each { |_| schedule_enemy_spawn }
  end

  def schedule_enemy_spawn
    sx = 0.0
    sy = 0.0
    tries = 0
    while tries < 8
      sx = 22.0 + rand(212).to_f
      sy = 34.0 + rand(198).to_f
      if dist_sq(@px, @py, sx, sy) >= $cfg[:spawn_min_dist] * $cfg[:spawn_min_dist]
        break
      end
      tries += 1
    end

    roll = rand(100)
    kind = :imp
    if $wave >= 2 && roll < 28
      kind = :acolyte
    elsif $wave >= 3 && roll < 54
      kind = :lancer
    end

    @telegraphs << { x: sx, y: sy, kind: kind, timer: 24 }
  end

  def update_telegraphs
    @telegraphs.each do |t|
      t[:timer] -= 1
      if t[:timer] <= 0
        spec = $enemy_specs[t[:kind]]
        @enemies << {
          x: t[:x],
          y: t[:y],
          kind: t[:kind],
          hp: spec[:hp],
          spd: spec[:spd] + ($wave - 1) * 0.04,
          r: spec[:r],
          score: spec[:score],
          cd: spec.has_key?(:shoot_cd) ? (45 + rand(50)) : (50 + rand(40)),
          dash_t: 0,
          dvx: 0.0,
          dvy: 0.0,
          flash: 0,
          age: 0,
          hit_this_swing: false,
          dead: false
        }
        $total_spawned += 1
      end
    end
    @telegraphs.reject! { |t| t[:timer] <= 0 }
  end

  def update_enemies
    @enemies.each do |e|
      e[:age] += 1
      e[:flash] -= 1 if e[:flash] > 0
      dx = @px - e[:x]
      dy = @py - e[:y]
      d = Math.sqrt(dx * dx + dy * dy)
      nx = d > 0.1 ? dx / d : 0.0
      ny = d > 0.1 ? dy / d : 0.0

      if e[:kind] == :imp
        e[:x] += nx * e[:spd]
        e[:y] += ny * e[:spd]
      elsif e[:kind] == :lancer
        if e[:dash_t] > 0
          e[:dash_t] -= 1
          e[:x] += e[:dvx]
          e[:y] += e[:dvy]
        else
          e[:x] += nx * e[:spd]
          e[:y] += ny * e[:spd]
          e[:cd] -= 1
          if e[:cd] <= 0 && d < 120.0
            e[:dash_t] = 18
            e[:dvx] = nx * $enemy_specs[:lancer][:dash_spd]
            e[:dvy] = ny * $enemy_specs[:lancer][:dash_spd]
            e[:cd] = $enemy_specs[:lancer][:dash_cd]
          end
        end
      elsif e[:kind] == :acolyte
        # Keep medium distance and fire aimed orbs
        if d > 86.0
          e[:x] += nx * e[:spd]
          e[:y] += ny * e[:spd]
        elsif d < 48.0
          e[:x] -= nx * e[:spd] * 0.8
          e[:y] -= ny * e[:spd] * 0.8
        end
        e[:cd] -= 1
        if e[:cd] <= 0
          e[:cd] = $enemy_specs[:acolyte][:shoot_cd]
          ospd = $enemy_specs[:acolyte][:orb_spd]
          @orbs << { x: e[:x], y: e[:y], vx: nx * ospd, vy: ny * ospd, age: 0, dead: false }
        end
      end

      e[:x] = clamp_val(e[:x], 12.0, 244.0)
      e[:y] = clamp_val(e[:y], 24.0, 244.0)

      # Player collision
      if @inv_timer <= 0 && dist_sq(@px, @py, e[:x], e[:y]) <= (e[:r] + 5.0) * (e[:r] + 5.0)
        hurt_player
      end
    end
  end

  def update_orbs
    @orbs.each do |o|
      o[:age] += 1
      o[:x] += o[:vx]
      o[:y] += o[:vy]
      if o[:x] < 0.0 || o[:x] > 256.0 || o[:y] < 16.0 || o[:y] > 256.0
        o[:dead] = true
        next
      end
      if @inv_timer <= 0 && dist_sq(@px, @py, o[:x], o[:y]) <= 64.0
        o[:dead] = true
        hurt_player
      end
    end
    @orbs.reject! { |o| o[:dead] }
  end

  def update_relics
    @relics.each do |rel|
      rel[:timer] -= 1
      rel[:dead] = true if rel[:timer] <= 0
      if !rel[:dead] && dist_sq(@px, @py, rel[:x], rel[:y]) <= 144.0
        collect_relic(rel)
      end
    end
    @relics.reject! { |rel| rel[:dead] }
  end

  def hurt_player
    return if $god_mode || @gameover
    @hp -= 1
    $hits_taken += 1
    @inv_timer = $cfg[:inv_frames]
    @hitstop = $cfg[:hitstop_hurt]
    @shake = 8
    @combo = 0
    sfx(:hit)
    spawn_burst(@px, @py, 8, 12, 20)
    trace_event(:hit, { hp: @hp, wave: $wave, frame: $frame })

    if @hp <= 0
      @hp = 0
      @gameover = true
      @gameover_timer = 0
      sfx(:gameover)
      if $score > $peak_score
        $peak_score = $score
      end
      if $survived_frames > $peak_survived
        $peak_survived = $survived_frames
      end
      if $score > $best_score
        $best_score = $score
        save_set("best_score", $best_score)
      end
      if $max_chain > $best_chain
        $best_chain = $max_chain
        save_set("best_chain", $best_chain)
      end
      trace_event(:dead, { score: $score, wave: $wave, kills: $kills })
    end
  end

  def spawn_burst(x, y, col, count, life)
    (1..count).each do |_|
      ang = rand(360) * 3.14159 / 180.0
      spd = 0.8 + rand(22) * 0.1
      @particles << {
        x: x,
        y: y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        col: col,
        life: life,
        max_life: life
      }
    end
  end

  def update_particles
    @particles.each do |pt|
      pt[:x] += pt[:vx]
      pt[:y] += pt[:vy]
      pt[:vx] *= 0.92
      pt[:vy] *= 0.92
      pt[:life] -= 1
    end
    @particles.reject! { |pt| pt[:life] <= 0 }
  end

  def update_popups
    @popups.each do |pp|
      pp[:y] -= 0.35
      pp[:timer] -= 1
    end
    @popups.reject! { |pp| pp[:timer] <= 0 }
  end

  def free_surfaces
    free_surface(@decal_surf) if @decal_surf
    free_surface(@light_surf) if @light_surf
    @decal_surf = nil
    @light_surf = nil
  end

  def draw
    cls(0)
    if @shake > 0
      sx = rand(5) - 2
      sy = rand(5) - 2
      camera(sx, sy)
    else
      camera(0, 0)
    end

    # Arena floor background
    bg(:cave, dim: 0.40, tint: "#8A4052")
    rect(8, 22, 240, 226, 5, 1, 0.7)

    # Persistent floor slash scars
    draw_surface(@decal_surf, 0, 0, 0.85) if @decal_surf

    # Spawn telegraphs
    @telegraphs.each do |t|
      r = (t[:timer] / 2.0).to_i + 2
      circ(t[:x], t[:y], r, 8, 0.75)
      pset(t[:x], t[:y], 10)
    end

    # Relics
    @relics.each do |rel|
      bob = Math.sin($frame * 0.15) * 2.0
      spr_id_sym = rel[:kind] == :heart ? :heart : :relic
      spr(spr_id_sym, rel[:x] - 4, rel[:y] - 4 + bob)
    end

    # Chakram tether & trail when thrown
    if @c_state != :held
      line(@px, @py, @cx, @cy, @c_state == :returning ? 8 : 10, 1, 0.32)
      @c_trail.each_with_index do |pt, idx|
        a = (idx + 1).to_f / (@c_trail.size + 1) * 0.45
        col = @c_state == :returning ? 8 : 9
        circfill(pt[0], pt[1], 5, col, a)
      end
    end

    # Enemies
    @enemies.each do |e|
      if e[:flash] > 0
        pal(1, 7)
        pal(2, 7)
        pal(8, 7)
        pal(14, 7)
      end
      spr(e[:kind], e[:x] - 8, e[:y] - 8, e[:x] > @px)
      pal() if e[:flash] > 0
    end

    # Orbs
    @orbs.each do |o|
      spr(:orb, o[:x] - 4, o[:y] - 4)
    end

    # Player
    if @inv_timer == 0 || (@inv_timer / 3) % 2 == 0
      hframe = ($frame / 10) % 2
      spr(spr_id(:hero, hframe), @px - 8, @py - 8, @flip_x)
    end

    # Chakram blade
    if @c_state == :held
      # Orbiting ready indicator
      ox = @px + @aim_x * 9.0
      oy = @py + @aim_y * 9.0
      spr_ext(:chakram, ox - 8, oy - 8, ($frame * 5) % 360, 0.72, 0.72)
    else
      sc = @c_state == :returning ? 1.28 : 1.08
      blend(:add) if @c_state == :returning
      spr_ext(:chakram, @cx - 8, @cy - 8, @c_angle, sc, sc)
      blend(:normal)
    end

    # Particles
    @particles.each do |pt|
      a = pt[:life].to_f / pt[:max_life]
      rectfill(pt[:x], pt[:y], 2, 2, pt[:col], a)
    end

    # Dynamic additive glow around player, chakram, and relics
    blend(:add)
    circfill(@px, @py, 36, 1, 0.22)
    if @c_state != :held
      circfill(@cx, @cy, @c_state == :returning ? 24 : 18, @c_state == :returning ? 8 : 9, 0.22)
    end
    @relics.each { |rel| circfill(rel[:x], rel[:y], 14, 10, 0.16) }
    blend(:normal)

    # Popups (world space)
    @popups.each do |pp|
      print_text(pp[:text], pp[:x].to_i, pp[:y].to_i, pp[:col], 8, 1.0, :center, 0)
    end

    # --- HUD (Reset camera, clip, blend, pal) ---
    set_target(nil)
    camera()
    clip()
    blend(:normal)
    pal()

    rectfill(0, 0, 256, 20, 0, 0.78)
    # HP hearts
    (0..($cfg[:player_hp_max] - 1)).each do |i|
      if i < @hp
        spr(:heart, 4 + i * 10, 5)
      else
        rectfill(5 + i * 10, 6, 6, 6, 5, 0.5)
      end
    end

    print_text("SCR #{$score}", 62, 6, 7, 8, 1.0, :left, 0)
    print_text("W#{$wave}", 134, 6, 10, 8, 1.0, :left, 0)
    if @combo > 1
      print_text("x#{@combo}", 166, 6, 9, 8, 1.0, :left, 0)
    end

    # Corner [MENU] button
    rectfill(204, 2, 50, 15, 1, 0.85)
    rect(204, 2, 50, 15, 6, 1)
    print_text($bot_mode != :none ? "DEMO" : "MENU", 229, 6, 7, 8, 1.0, :center, 0)

    # Bottom status bar (Blink CD)
    if @blink_cd > 0
      pct = 1.0 - (@blink_cd.to_f / $cfg[:blink_cd])
      rectfill(8, 250, (48 * pct).to_i, 3, 12)
      rect(8, 250, 48, 3, 5)
    else
      print_text("BLINK READY", 8, 246, 12, 8, 1.0, :left, 0)
    end

    if @gameover
      rectfill(42, 88, 172, 74, 0, 0.88)
      rect(42, 88, 172, 74, 8, 1)
      print_text("GAME OVER", 128, 98, 8, 16, 1.0, :center, 0)
      print_text("SCORE #{$score}  KILLS #{$kills}", 128, 122, 7, 8, 1.0, :center, 0)
      print_text("Z / CLICK TO RETRY", 128, 140, 10, 8, 1.0, :center, 0)
    end
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #181425
2: #7A1C4B
3: #007858
B: #18C878
A: #FFE040
9: #FF8820
8: #F02848
C: #30B8FF

@SPRITE :hero 16x16 pal:1
................
.....111111.....
....133BB331....
...13BBBBBB31...
...131FFFF131...
...11F0FF0F11...
....11FFFF11....
...1133AA3311...
..133BBBBBB331..
..1F13BBBB31F1..
.....133331.....
....111..111....
....144..441....
....111..111....
................
................
---
................
.....111111.....
....133BB331....
...13BBBBBB31...
...131FFFF131...
...11F0FF0F11...
....11FFFF11....
...1133AA3311...
..133BBBBBB331..
..1F13BBBB31F1..
.....133331.....
.....111111.....
....14411441....
.....11..11.....
................
................

@SPRITE :chakram 16x16 pal:1
.....111111.....
...11AAAAAA11...
..1AA779977AA1..
.1AA71111117AA1.
.1A71......17A1.
1A91........19A1
1A71........17A1
1A71........17A1
1A71........17A1
1A91........19A1
.1A71......17A1.
.1AA71111117AA1.
..1AA889988AA1..
...11AAAAAA11...
.....111111.....
................

@SPRITE :imp 16x16 pal:1
................
...11......11...
..1881....1881..
..182111111281..
...1222222221...
..122A1221A221..
..122222222221..
...1227777221...
....11222211....
...1228888221...
..121222222121..
....121..121....
....11....11....
................
................
................

@SPRITE :lancer 16x16 pal:1
......1111......
....11566511....
...1567667651...
...1518558151...
...1555555551...
..119955559911..
.19991666619991.
.191.167761.191.
.....156651.....
....15511551....
....151..151....
...111....111...
................
................
................
................

@SPRITE :acolyte 16x16 pal:1
.....111111.....
....12222221....
...1222222221...
...1211111121...
...121E11E121...
...1211111121...
....12222221....
...122CCCC221...
..1222C77C2221..
..1222CCCC2221..
..122222222221..
...1122222211...
.....11..11.....
................
................
................

@SPRITE :orb 8x8 pal:1
..1111..
.1E77E1.
1E7887E1
1E8778E1
1E8778E1
1E7887E1
.1E77E1.
..1111..

@SPRITE :relic 8x8 pal:1
...11...
..1AA1..
.1A77A1.
1A7777A1
1A9779A1
.1A99A1.
..1AA1..
...11...

@SPRITE :heart 8x8 pal:1
.11..11.
18811881
18788881
18888881
.188881.
..1881..
...11...
........

@SFX :throw
wave:saw freq:360->740 dur:0.11 env:punch vol:0.65

@SFX :recall
wave:pulse12 freq:280->880 dur:0.16 env:attack vol:0.75

@SFX :blink
wave:phaser freq:520->1240->620 dur:0.18 env:arp vol:0.8

@SFX :dash
wave:noise freq:420->160 dur:0.09 env:drop vol:0.45

@SFX :slash
wave:saw freq:480->210 dur:0.08 env:decay vol:0.6

@SFX :kill
wave:square freq:320->640->960 dur:0.15 env:arp vol:0.75

@SFX :catch
wave:triangle freq:520->780 dur:0.06 env:decay vol:0.45

@SFX :wall_hit
wave:triangle freq:240->140 dur:0.05 env:drop vol:0.35

@SFX :pickup
wave:pulse12 freq:660->990->1320 dur:0.16 env:arp vol:0.7

@SFX :hit
wave:saw freq:190->70 dur:0.22 env:drop vol:0.8

@SFX :wave
wave:organ freq:440->554->659->880 dur:0.28 env:arp vol:0.65

@SFX :select
wave:pulse12 freq:440->580 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:pulse12 freq:523->784->1046 dur:0.16 env:arp vol:0.65

@SFX :cancel
wave:triangle freq:392->261 dur:0.10 env:drop vol:0.5

@SFX :gameover
wave:saw freq:330->220->110 dur:0.45 env:drop vol:0.75

@MUSIC :arena_bgm
# Spanish Phrygian (E, F, G#, A, B, C, D, E) - 8 bars @ T154 (64 eighth notes)
ch0 wave=saw vol=4 T154 L8 O5 e4. f8 e4 r4 g#4 a4 b4. r8 c4 b4 a4 g#4 f8 e8 d8 e8 e2 b4. c8 b4 a4 g#4 a4 b4 e4 c4 d8 c8 b4 a4 g#4 f4 e2
ch1 wave=tri vol=3 T154 L8 O3 e4 e8 r8 e4 b4 e4 f8 r8 e4 b4 a4 e4 a4 g#4 f4 d4 e4 r4 e4 e8 r8 g#4 b4 e4 f8 r8 e4 b4 a4 f4 d4 b4 e4 b4 e2
ch2 wave=pulse12 vol=2 T154 L8 O4 r4 g#4 r8 a8 g#4 r4 b4 r8 c8 b4 e4 r4 c4 b4 a8 g#8 f8 g#8 g#2 r4 g#4 r8 a8 c4 b4 c4 g#4 r4 e4 f8 e8 d4 c4 b4 a4 g#2
ch3 wave=noise vol=1 T154 L16 O4 c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r c r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r c r
