# RABBIT & SHELL (月と甲羅の遺跡)
# Usakame Engine v1.0 Flagship 2D Precision Action & Boss Battle Game
# Single-file Ruby script (zero external image/audio assets)

config(
  title: "RABBIT & SHELL",
  width: 320,
  height: 180,
  scale: 3.0,
  save_id: "rabbit_and_shell",
  save_salt: "v1_0"
)

# ============================================================
# CLI Arguments & Runtime Config
# ============================================================
$cfg = {
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  boss: arg(:boss, false),
  mode: arg(:mode, :story),
  bot: arg(:bot, :none),
  god: arg(:god, false),
  lang: arg(:lang, :en)
}

SCREEN_W = 320
SCREEN_H = 180
TILE = 16

# ============================================================
# Physics Constants (Verified by uk_verify_once)
# ============================================================
PHYS = {
  max_run: 2.45,
  ground_accel: 0.55,
  ground_decel: 0.62,
  air_accel: 0.38,
  air_decel: 0.18,
  jump_vy: -4.85,
  jump_cut: 0.52,
  grav_rise: 0.24,
  grav_apex: 0.13,
  grav_fall: 0.31,
  max_fall: 4.8,
  coyote_frames: 6,
  jump_buf_frames: 7,
  atk_buf_frames: 6,
  wall_slide_vy: 1.05,
  wall_jump_vx: 3.1,
  wall_jump_vy: -4.65,
  shell_drop_vy: 6.2,
  shell_bounce_vy: -5.15,
  shell_dash_vx: 4.4,
  shell_dash_dur: 14,
  shell_parry_win: 12,
  shell_dash_cd: 24,
  slash_dur: 11,
  slash_cd: 13
}

# ============================================================
# Boss Specs & Attack Telegraphs (Verified >= 24F)
# ============================================================
BOSS_SPECS = {
  1 => {
    name_en: "RUIN GOLEM",
    name_ja: "イセキノキョヘイ",
    hp: 24,
    pal: 4,
    spr: :boss_golem,
    attacks: {
      slam:   { telegraph: 32, recover: 38, dodge: :jump_or_parry },
      rocks:  { telegraph: 28, recover: 34, dodge: :gap_positioning },
      charge: { telegraph: 30, recover: 42, dodge: :jump_wall_or_parry }
    }
  },
  2 => {
    name_en: "PRISM WYVERN",
    name_ja: "スイショウノヒリュウ",
    hp: 20,
    pal: 5,
    spr: :boss_wyvern,
    attacks: {
      swoop:      { telegraph: 30, recover: 42, dodge: :jump_or_shell_drop },
      prism_orbs: { telegraph: 26, recover: 36, dodge: :reflect_or_jump },
      beam:       { telegraph: 34, recover: 70, dodge: :jump_then_shell_drop }
    }
  },
  3 => {
    name_en: "MECHA OVERLORD",
    name_ja: "ゲッショクノハオウ",
    hp: 28,
    pal: 6,
    pal_p2: 7,
    spr: :boss_mecha,
    attacks: {
      dash_slash:   { telegraph: 30, recover: 40, dodge: :jump_wall_or_parry },
      orb_fan:      { telegraph: 26, recover: 32, dodge: :reflect_or_jump },
      meteor_stomp: { telegraph: 32, recover: 50, dodge: :move_and_jump },
      twin_laser:   { telegraph: 32, recover: 42, dodge: :jump_wave }
    }
  }
}

STAGE_INFO = {
  1 => { map: :stage1, name_en: "STAGE 1: MOONLIT RUINS",   name_ja: "STAGE 1: ツキカゲノイセキ",   bgm: :bgm_stage1, boss_x: 47 * TILE },
  2 => { map: :stage2, name_en: "STAGE 2: CRYSTAL CAVERN",  name_ja: "STAGE 2: スイショウノドウクツ", bgm: :bgm_stage1, boss_x: 49 * TILE },
  3 => { map: :stage3, name_en: "STAGE 3: ECLIPSE CITADEL", name_ja: "STAGE 3: ゲッショクノキカイジョウ", bgm: :bgm_stage3, boss_x: 51 * TILE }
}

# ============================================================
# Localization & Gamepad-First UI Helpers
# ============================================================
$lang = $cfg[:lang] == :ja ? :ja : :en

def tr(en_str, ja_str)
  $lang == :ja ? ja_str : en_str
end

def pad_mode?
  gamepad_count > 0
end

def btn_label_1
  pad_mode? ? "A" : "Z"
end

def btn_label_2
  pad_mode? ? "B" : "X"
end

def fmt_time(frames)
  secs = frames / 60
  mins = secs / 60
  rem_s = secs % 60
  cs = ((frames % 60) * 100) / 60
  sprintf("%02d:%02d.%02d", mins, rem_s, cs)
end

def calc_rank(frames, deaths, gems, total_gems)
  score = 100
  score -= deaths * 12
  score -= ((frames / 60) > 180 ? ((frames / 60) - 180) / 10 : 0)
  score += gems * 4
  if score >= 95 && deaths <= 1
    "S"
  elsif score >= 78
    "A"
  elsif score >= 58
    "B"
  else
    "C"
  end
end

def rank_to_medal(rank)
  return 3 if rank == "S"
  return 2 if rank == "A"
  return 1 if rank == "B"
  0
end

def save_clear_record(total_frames, deaths, gems, boss_rush)
  if boss_rush
    best = save_get(:rush_best_frames, 999999)
    save_set(:rush_best_frames, total_frames) if total_frames < best
    save_set(:rush_clears, save_get(:rush_clears, 0) + 1)
  else
    rank = calc_rank(total_frames, deaths, gems, 9)
    best_t = save_get(:best_frames, 999999)
    save_set(:best_frames, total_frames) if total_frames < best_t
    best_g = save_get(:best_gems, 0)
    save_set(:best_gems, gems) if gems > best_g
    save_set(:cleared, true)
    medal = rank_to_medal(rank)
    old_medal = save_get(:best_medal, 0)
    save_set(:best_medal, medal) if medal > old_medal
    old_rank = save_get(:best_rank, "C")
    order = { "C" => 0, "B" => 1, "A" => 2, "S" => 3 }
    save_set(:best_rank, rank) if (order[rank] || 0) > (order[old_rank] || 0)
  end
end

# ============================================================
# Tile Classification Cache
# ============================================================
def tile_sets
  return $tile_sets if $tile_sets
  $tile_sets = {
    solid: [
      spr_id(:tile_stone),
      spr_id(:tile_moss),
      spr_id(:tile_crystal_wall),
      spr_id(:tile_crystal_top),
      spr_id(:tile_cyber_wall),
      spr_id(:tile_cyber_top),
      spr_id(:tile_crack)
    ],
    crack: spr_id(:tile_crack),
    spike: spr_id(:tile_spike),
    plat: spr_id(:tile_plat),
    gate: spr_id(:tile_gate)
  }
end

# ============================================================
# Effect System (Hitstop, Shake, Particles, Afterimages, Popups)
# ============================================================
class EffectSystem
  attr_reader :hitstop, :shake_t

  def initialize
    @hitstop = 0
    @shake_t = 0
    @shake_amp = 0
    @particles = []
    @afterimages = []
    @rings = []
    @popups = []
    @flash_t = 0
    @flash_col = 7
  end

  def hitstop!(frames)
    @hitstop = frames if frames > @hitstop
  end

  def shake!(frames, amp)
    if frames >= @shake_t || amp > @shake_amp
      @shake_t = frames
      @shake_amp = amp
    end
  end

  def flash!(frames, col = 7)
    @flash_t = frames
    @flash_col = col
  end

  def spawn_sparks(x, y, count, col, speed = 2.2, life = 16, additive = true)
    count.times do
      ang = rand * Math::PI * 2.0
      spd = speed * (0.4 + rand * 0.8)
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * spd, vy: sin(ang) * spd - 0.4,
        col: col, life: life + rand(6), max_life: life + 6,
        size: rand(2) + 1, add: additive, grav: 0.08
      }
    end
  end

  def spawn_dust(x, y, count = 5, col = 6)
    count.times do
      @particles << {
        x: x.to_f + rand(-3..3), y: y.to_f,
        vx: (rand - 0.5) * 1.4, vy: -0.3 - rand * 0.9,
        col: col, life: 12 + rand(6), max_life: 18,
        size: 2, add: false, grav: 0.02
      }
    end
  end

  def spawn_ring(x, y, max_r, col, life = 14)
    @rings << { x: x.to_f, y: y.to_f, r: 2.0, max_r: max_r.to_f, col: col, life: life, max_life: life }
  end

  def spawn_afterimage(spr_sym, frame, x, y, flip_x, pal, col_tint = nil)
    @afterimages << {
      spr: spr_sym, frame: frame, x: x.to_f, y: y.to_f,
      flip_x: flip_x, pal: pal, life: 10, max_life: 10
    }
  end

  def spawn_popup(x, y, text, col = 10)
    @popups << { x: x.to_f, y: y.to_f, text: text, col: col, life: 34 }
  end

  def update
    @hitstop -= 1 if @hitstop > 0
    @shake_t -= 1 if @shake_t > 0
    @flash_t -= 1 if @flash_t > 0

    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vy] += p[:grav]
      p[:vx] *= 0.96
      p[:life] -= 1
    end
    @particles.reject! { |p| p[:life] <= 0 }

    @afterimages.each { |a| a[:life] -= 1 }
    @afterimages.reject! { |a| a[:life] <= 0 }

    @rings.each do |r|
      r[:life] -= 1
      t = 1.0 - (r[:life].to_f / r[:max_life])
      r[:r] = 2.0 + (r[:max_r] - 2.0) * t
    end
    @rings.reject! { |r| r[:life] <= 0 }

    @popups.each do |pop|
      pop[:y] -= 0.45
      pop[:life] -= 1
    end
    @popups.reject! { |pop| pop[:life] <= 0 }
  end

  def shake_offset
    return [0, 0] if @shake_t <= 0
    a = @shake_amp
    [rand(-a..a), rand(-a..a)]
  end

  def draw_world
    @afterimages.each do |a|
      al = (a[:life].to_f / a[:max_life]) * 0.45
      spr(spr_id(a[:spr], a[:frame]), a[:x].to_i, a[:y].to_i, a[:flip_x], a[:pal], 0.0, 1.0, al)
    end

    @particles.each do |p|
      al = p[:life].to_f / p[:max_life]
      blend(:add) if p[:add]
      if p[:size] <= 1
        pset(p[:x].to_i, p[:y].to_i, p[:col], al)
      else
        rectfill(p[:x].to_i, p[:y].to_i, p[:size], p[:size], p[:col], al)
      end
      blend(:normal) if p[:add]
    end

    blend(:add)
    @rings.each do |r|
      al = r[:life].to_f / r[:max_life]
      circ(r[:x].to_i, r[:y].to_i, r[:r].to_i, r[:col], al)
    end
    blend(:normal)

    @popups.each do |pop|
      al = pop[:life] < 10 ? pop[:life] / 10.0 : 1.0
      print_text(pop[:text], pop[:x].to_i, pop[:y].to_i, pop[:col], 8, al, :center, 0)
    end
  end

  def draw_screen_flash
    return if @flash_t <= 0
    blend(:add)
    rectfill(0, 0, SCREEN_W, SCREEN_H, @flash_col, (@flash_t / 8.0).clamp(0.0, 0.45))
    blend(:normal)
  end
end

# ============================================================
# Bot Input Controller (:none, :idle, :mash, :human)
# ============================================================
class BotInput
  KEYS = [:left, :right, :up, :down, 1, 2]

  def initialize(mode)
    @mode = mode
    @cur = {}
    @prev = {}
    @hold = {}
    @think_t = 0
    @stuck_t = 0
    @last_px = 0.0
    @reaction_queue = []
  end

  def update(scene)
    return if @mode == :none
    KEYS.each { |k| @prev[k] = @cur[k] ? true : false }
    @cur = {}

    if @mode == :idle
      return
    elsif @mode == :mash
      # Mindless mashing: stand/jitter and spam attack button 2
      @cur[:right] = true if (scene.frame / 25) % 2 == 0
      @cur[:left] = true if (scene.frame / 25) % 2 == 1
      @cur[2] = true if scene.frame % 6 == 0
      return
    end

    # :human bot — plays with realistic human reaction cadence & occasional misses
    @think_t -= 1
    if scene.boss_active && scene.boss && scene.boss[:hp] > 0
      update_boss_bot(scene)
    else
      update_stage_bot(scene)
    end

    @hold.each { |k, v| @cur[k] = v }
  end

  def update_stage_bot(scene)
    px = scene.px
    py = scene.py
    if (px - @last_px).abs < 0.3
      @stuck_t += 1
    else
      @stuck_t = 0
    end
    @last_px = px

    return if @think_t > 0
    @think_t = 4 + rand(4)
    @hold = {}

    # Default: move right toward goal
    @hold[:right] = true

    # Check cracked floor beneath us
    tx = ((px + 8) / TILE).to_i
    ty = ((py + 16) / TILE).to_i
    if mget(tx, ty) == tile_sets[:crack]
      @hold[:down] = true
      @hold[2] = true unless scene.on_ground
      @hold[1] = true if scene.on_ground
      return
    end

    # Check bounce crystal nearby
    near_crystal = scene.crystals.find { |c| (c[:x] - px).abs < 28 && c[:y] > py - 8 && c[:y] < py + 56 }
    if near_crystal && !scene.on_ground && scene.vy > -1.0
      @hold[:down] = true
      @hold[2] = true
      @hold[:right] = near_crystal[:x] >= px
      @hold[:left] = near_crystal[:x] < px
      return
    end

    # Check gap or spike ahead
    ahead_tx = ((px + 18) / TILE).to_i
    ahead_ty = ((py + 16) / TILE).to_i
    ahead_wall = scene.solid_tile?(ahead_tx, ((py + 8) / TILE).to_i)
    ahead_spike = mget(ahead_tx, ahead_ty) == tile_sets[:spike] || mget(ahead_tx, ahead_ty - 1) == tile_sets[:spike]
    ahead_gap = !scene.solid_tile?(ahead_tx, ahead_ty) && !scene.plat_tile?(ahead_tx, ahead_ty)

    if ahead_wall || ahead_spike || ahead_gap || @stuck_t > 18
      @hold[1] = true if scene.on_ground || scene.wall_dir != 0 || scene.coyote > 0
      if scene.wall_dir != 0
        @hold[:left] = scene.wall_dir > 0
        @hold[:right] = scene.wall_dir < 0
      end
    end

    # Check nearby enemy or bullet
    near_enemy = scene.enemies.find { |e| e[:hp] > 0 && (e[:x] - px).abs < 44 && (e[:y] - py).abs < 28 }
    if near_enemy
      if near_enemy[:kind] == :shield && near_enemy[:x] > px
        @hold[1] = true if scene.on_ground
        if !scene.on_ground && py < near_enemy[:y] - 10
          @hold[:down] = true
          @hold[2] = true
        end
      else
        @hold[2] = true if rand(100) < 75
      end
    end

    near_bul = scene.bullets.find { |b| !b[:friendly] && (b[:x] - px).abs < 36 && (b[:y] - py).abs < 20 }
    if near_bul && rand(100) < 70
      @hold[2] = true if near_bul[:reflectable]
      @hold[1] = true if scene.on_ground
    end
  end

  def update_boss_bot(scene)
    b = scene.boss
    px = scene.px + 8
    py = scene.py + 8
    bx = b[:x] + 16
    by = b[:y] + 16
    dx = bx - px
    dist = dx.abs

    # Immediate air follow-up: if airborne directly above boss, Shell Drop!
    if !scene.on_ground && py < by - 10 && dist < 24 && scene.vy > -2.0
      @hold = { down: true, 2 => true }
      @hold[dx > 0 ? :right : :left] = true
      return
    end

    # Immediate parry reaction during active charge/dash_slash/swoop when boss closes in
    if b[:state] == :attack && (b[:atk] == :charge || b[:atk] == :dash_slash || b[:atk] == :swoop) && dist < 46 && scene.on_ground && scene.dash_cd <= 0
      if rand(100) < 62
        @hold = { down: true, 2 => true }
        @hold[dx > 0 ? :right : :left] = true
        @think_t = 6
        return
      end
    end

    return if @think_t > 0
    @think_t = 4 + rand(4) # Human reaction cadence
    @hold = {}

    # Realistic human miss rate (14%)
    miss = rand(100) < 14

    # 1. React to incoming bullets / shockwaves
    threat_bul = scene.bullets.find do |bul|
      !bul[:friendly] && (bul[:x] - px).abs < 64 && (bul[:y] - py).abs < 28
    end
    if threat_bul && !miss
      if threat_bul[:reflectable] && (threat_bul[:x] - px).abs < 36
        @hold[threat_bul[:x] > px ? :right : :left] = true
        @hold[2] = true
        return
      elsif threat_bul[:kind] == :rock
        @hold[px < threat_bul[:x] ? :left : :right] = true
        return
      else
        @hold[1] = true if scene.on_ground || scene.coyote > 0
        @hold[px < scene.boss_room_mid ? :right : :left] = true
        return
      end
    end

    # 2. React to warnings (falling rocks / meteor stomp)
    warn = scene.warnings.find { |w| (w[:x] - px).abs < 30 }
    if warn && !miss
      @hold[px < warn[:x] ? :left : :right] = true
      return
    end

    # 3. React to active/telegraphed boss attacks
    if (b[:state] == :telegraph || b[:state] == :attack) && !miss
      atk = b[:atk]
      if atk == :charge || atk == :dash_slash
        if b[:state] == :attack && dist < 82
          @hold[1] = true if scene.on_ground || scene.coyote > 0
          @hold[dx > 0 ? :left : :right] = true
        elsif dist < 56
          @hold[dx > 0 ? :left : :right] = true
        end
        return
      elsif atk == :slam || atk == :twin_laser
        @hold[dx > 0 ? :left : :right] = true if dist < 64
        @hold[1] = true if b[:state] == :attack && (scene.on_ground || scene.coyote > 0)
        return
      elsif atk == :swoop
        if b[:state] == :attack && dist < 86
          @hold[1] = true if scene.on_ground || scene.coyote > 0
        end
        @hold[dx > 0 ? :right : :left] = true if dist > 28
        return
      elsif atk == :beam
        if (b[:state] == :attack || (b[:state] == :telegraph && b[:timer] < 8)) && (scene.on_ground || scene.coyote > 0)
          @hold[1] = true
        end
        return
      end
    end

    # 4. Punish stunned or recovering boss (safe spacing + Shell Drop + Slash)
    if b[:state] == :stunned || b[:state] == :recover
      if dist > 38
        @hold[dx > 0 ? :right : :left] = true
      elsif dist < 24 && b[:state] != :stunned
        @hold[dx > 0 ? :left : :right] = true
      else
        @hold[dx > 0 ? :right : :left] = true
        if scene.on_ground && rand(100) < 35
          @hold[1] = true
        else
          @hold[2] = true
        end
      end
      return
    end

    # 5. Neutral spacing: stay in safe slash range (32..46px) or jump toward airborne wyvern
    if by < py - 24
      @hold[dx > 0 ? :right : :left] = true if dist > 24
      @hold[1] = true if scene.on_ground && dist < 56
      @hold[2] = true if !scene.on_ground && dist < 44 && !miss
    elsif dist > 44
      @hold[dx > 0 ? :right : :left] = true
    elsif dist < 28
      @hold[dx > 0 ? :left : :right] = true
    else
      @hold[dx > 0 ? :right : :left] = true
      @hold[2] = true if !miss
    end
  end

  def down?(key)
    return btn(key) if @mode == :none
    @cur[key] ? true : false
  end

  def pressed?(key)
    return btnp(key) if @mode == :none
    (@cur[key] ? true : false) && !(@prev[key] ? true : false)
  end
end

# ============================================================
# Game Scene (Main Gameplay + Boss Battles)
# ============================================================
class GameScene
  attr_reader :stage, :px, :py, :vx, :vy, :hp, :max_hp, :frame, :on_ground
  attr_reader :wall_dir, :coyote, :dash_cd, :boss, :boss_active, :boss_room_mid
  attr_reader :enemies, :bullets, :crystals, :warnings
  attr_reader :deaths, :gems_collected, :parry_count, :shell_drop_count
  attr_reader :damage_dealt, :damage_taken, :boss_cleared, :boss_rush
  attr_reader :total_frames, :total_deaths, :total_gems

  def initialize(stage = 1, opts = {})
    @stage = stage
    @boss_rush = opts[:boss_rush] ? true : false
    @start_at_boss = opts[:boss] ? true : (@boss_rush ? true : false)
    @total_frames = opts[:total_frames] || 0
    @total_deaths = opts[:total_deaths] || 0
    @total_gems = opts[:total_gems] || 0

    @max_hp = 5
    @hp = opts[:hp] ? opts[:hp].clamp(1, @max_hp) : @max_hp
    @frame = 0
    @stage_frames = 0
    @deaths = 0
    @gems_collected = 0
    @parry_count = 0
    @shell_drop_count = 0
    @damage_dealt = 0
    @damage_taken = 0
    @boss_cleared = false
    @clear_timer = 0
    @respawn_timer = 0
    @banner_timer = 110

    @fx = EffectSystem.new
    @bot = BotInput.new($cfg[:bot])
    @light_surf = nil

    load_stage(@stage)
  end

  def load_stage(st)
    info = STAGE_INFO[st] || STAGE_INFO[1]
    @map_name = info[:map]
    map_use(@map_name)
    map_reset(@map_name)
    sz = map_size(@map_name)
    @map_w = sz[0]
    @map_h = sz[1]
    @world_w = @map_w * TILE
    @world_h = @map_h * TILE

    # Stage 2 dark cavern lightmap surface
    if st == 2
      @light_surf = create_surface(SCREEN_W, SCREEN_H, :gpu) if @light_surf.nil?
    elsif @light_surf
      free_surface(@light_surf)
      @light_surf = nil
    end

    @spawn_x = 32.0
    @spawn_y = 144.0
    @cp_x = @spawn_x
    @cp_y = @spawn_y
    @boss_gate_x = info[:boss_x]
    @boss_room_left = @boss_gate_x + TILE
    @boss_room_right = @world_w - TILE
    @boss_room_mid = (@boss_room_left + @boss_room_right) / 2.0
    @boss_active = false
    @boss = nil

    @checkpoints = []
    @gems = []
    @crystals = []
    @crumbles = []
    @enemies = []
    @bullets = []
    @warnings = []
    @slash_box = nil

    objs = map_objects(nil, @map_name)
    objs.each do |o|
      t = o[:type]
      ox = o[:x].to_f
      oy = o[:y].to_f
      if t == :spawn
        @spawn_x = ox
        @spawn_y = oy
        @cp_x = ox
        @cp_y = oy
      elsif t == :checkpoint
        @checkpoints << { x: ox, y: oy, lit: false }
      elsif t == :gem
        @gems << { x: ox, y: oy, got: false, bob: rand * 6.28 }
      elsif t == :crystal
        @crystals << { x: ox, y: oy, glow: 0 }
      elsif t == :crumble
        @crumbles << { x: ox, y: oy, state: :solid, timer: 0 }
      elsif t == :boss_gate
        @boss_gate_x = ox
        @boss_room_left = ox + TILE * 2
        @boss_room_mid = (@boss_room_left + @boss_room_right) / 2.0
      elsif t == :boss
        @boss_spawn_x = ox
        @boss_spawn_y = oy
      elsif t == :slime || t == :shield || t == :turret || t == :bat || t == :mage
        @enemies << make_enemy(t, ox, oy)
      end
    end

    @boss_spawn_x ||= @boss_room_right - 48.0
    @boss_spawn_y ||= 128.0

    if @start_at_boss
      @cp_x = @boss_room_left + 24.0
      @cp_y = 160.0
      @px = @cp_x
      @py = @cp_y
      start_boss_fight
    else
      @px = @spawn_x
      @py = @spawn_y
      music(info[:bgm], true, 0.72)
    end

    reset_player_physics
    @cam_x = (@px - SCREEN_W * 0.35).clamp(0.0, [(@world_w - SCREEN_W).to_f, 0.0].max)
    @cam_y = (@py - SCREEN_H * 0.55).clamp(0.0, [(@world_h - SCREEN_H).to_f, 0.0].max)
  end

  def make_enemy(kind, x, y)
    hp_map = { slime: 2, shield: 3, turret: 2, bat: 2, mage: 3 }
    {
      kind: kind, x: x, y: y, home_x: x, home_y: y,
      vx: kind == :slime ? -0.7 : (kind == :shield ? -0.55 : 0.0),
      vy: 0.0, hp: hp_map[kind] || 2, max_hp: hp_map[kind] || 2,
      dir: -1, timer: rand(40), flash: 0, anim: 0
    }
  end

  def reset_player_physics
    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @on_ground = false
    @coyote = 0
    @jump_buf = 0
    @atk_buf = 0
    @wall_dir = 0
    @wall_coyote = 0
    @wall_lock = 0
    @slash_t = 0
    @slash_cd = 0
    @shell_mode = :none # :none | :drop_prep | :drop | :dash | :land
    @shell_t = 0
    @dash_cd = 0
    @parry_t = 0
    @inv_t = 0
    @sx = 1.0
    @sy = 1.0
    @anim_t = 0.0
    @slash_box = nil
  end

  def start_boss_fight
    return if @boss_active
    @boss_active = true
    @cp_x = @boss_room_left + 20.0
    @cp_y = 160.0
    spec = BOSS_SPECS[@stage] || BOSS_SPECS[1]
    @boss = {
      id: @stage,
      x: @boss_spawn_x,
      y: @stage == 2 ? 84.0 : 144.0,
      vx: 0.0, vy: 0.0,
      hp: spec[:hp], max_hp: spec[:hp],
      facing: -1,
      phase: 1,
      state: :idle, # :idle | :telegraph | :attack | :recover | :stunned | :phase2 | :dying
      timer: 42,
      atk: nil,
      atk_idx: 0,
      flash: 0,
      anim: 0,
      beam_y: 148.0,
      target_x: @px
    }
    music(:bgm_boss, true, 0.8)
    sfx(:boss_warn)
    @fx.shake!(8, 3)
    trace_event(:boss_start, { stage: @stage })
  end

  def solid_tile?(tx, ty)
    return true if tx < 0 || tx >= @map_w
    return false if ty < 0 || ty >= @map_h
    tid = mget(tx, ty)
    return false unless tid
    return true if @boss_active && tid == tile_sets[:gate]
    tile_sets[:solid].include?(tid)
  end

  def plat_tile?(tx, ty)
    return false if tx < 0 || tx >= @map_w || ty < 0 || ty >= @map_h
    mget(tx, ty) == tile_sets[:plat]
  end

  def spike_tile?(tx, ty)
    return false if tx < 0 || tx >= @map_w || ty < 0 || ty >= @map_h
    mget(tx, ty) == tile_sets[:spike]
  end

  def overlap?(ax, ay, aw, ah, bx, by, bw, bh)
    ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by
  end

  def update
    @frame += 1
    @bot.update(self)

    # Pause trigger (keyboard Esc / Enter / P when not bot)
    if $cfg[:bot] == :none && (btnp(:esc) || btnp(:enter) || btnp(:key_p))
      sfx(:pause)
      run PauseScene.new(self), reset_state: false
      return
    end

    @fx.update
    return if @fx.hitstop > 0

    @banner_timer -= 1 if @banner_timer > 0

    # Respawn wipe sequence (0.3s = 18F)
    if @respawn_timer > 0
      @respawn_timer -= 1
      if @respawn_timer == 9
        do_respawn
      end
      return
    end

    # Stage clear celebration sequence
    if @boss_cleared
      @clear_timer += 1
      if @clear_timer % 12 == 0 && @clear_timer < 72 && @boss
        @fx.spawn_sparks(@boss[:x] + rand(32), @boss[:y] + rand(32), 10, [8, 9, 10, 7].sample, 3.0, 18, true)
        @fx.shake!(5, 3)
        sfx(:boss_die, -1, 0.85, 0.9 + rand * 0.3)
      end
      if @clear_timer >= 96
        advance_after_clear
      end
      return
    end

    @stage_frames += 1
    @total_frames += 1

    update_player
    update_crumbles
    update_crystals
    update_checkpoints_and_gems
    update_enemies
    update_boss if @boss_active && @boss
    update_bullets
    update_warnings
    update_camera

    # Boss gate trigger (once player steps past the gate column)
    if !@boss_active && @px >= @boss_gate_x + TILE * 2
      start_boss_fight
    end

    # Trace (zero-cost no-op unless --trace/--stats)
    trace({
      stage: @stage, px: @px.to_i, py: @py.to_i, hp: @hp,
      boss_hp: @boss ? @boss[:hp] : -1, shell: @shell_mode
    })
  end

  def update_player
    @inv_t -= 1 if @inv_t > 0
    @slash_t -= 1 if @slash_t > 0
    @slash_cd -= 1 if @slash_cd > 0
    @dash_cd -= 1 if @dash_cd > 0
    @parry_t -= 1 if @parry_t > 0
    @wall_lock -= 1 if @wall_lock > 0
    @slash_box = nil if @slash_t <= 0

    # Recover squash & stretch smoothly
    @sx += (1.0 - @sx) * 0.25
    @sy += (1.0 - @sy) * 0.25

    in_left  = @bot.down?(:left)
    in_right = @bot.down?(:right)
    in_up    = @bot.down?(:up)
    in_down  = @bot.down?(:down)
    in_jump  = @bot.down?(1)
    p_jump   = @bot.pressed?(1)
    p_atk    = @bot.pressed?(2)

    @jump_buf = p_jump ? PHYS[:jump_buf_frames] : [@jump_buf - 1, 0].max
    @atk_buf  = p_atk  ? PHYS[:atk_buf_frames]  : [@atk_buf - 1, 0].max

    move_dir = 0
    move_dir -= 1 if in_left
    move_dir += 1 if in_right

    if @wall_lock <= 0 && move_dir != 0 && @shell_mode != :dash
      @facing = move_dir
    end

    # --- Action Button 2 Handling ---
    if @atk_buf > 0 && @shell_mode == :none
      if !@on_ground && in_down
        # SHELL DROP!
        @atk_buf = 0
        @shell_mode = :drop_prep
        @shell_t = 4
        @vx *= 0.2
        @vy = -0.8
        @sx = 1.25
        @sy = 0.78
        @shell_drop_count += 1
        sfx(:shell_drop)
        trace_event(:shell_drop, { x: @px.to_i, y: @py.to_i })
      elsif @on_ground && (in_down || in_up) && @dash_cd <= 0
        # SHELL DASH & JUST PARRY!
        @atk_buf = 0
        @shell_mode = :dash
        @shell_t = PHYS[:shell_dash_dur]
        @parry_t = PHYS[:shell_parry_win]
        @dash_cd = PHYS[:shell_dash_cd]
        @vx = @facing * PHYS[:shell_dash_vx]
        @vy = 0.0
        @sx = 1.35
        @sy = 0.72
        sfx(:shell_dash)
        @fx.spawn_dust(@px + 8, @py + 15, 6, 7)
        @fx.spawn_ring(@px + 8, @py + 8, 14, 10, 10)
      elsif @slash_cd <= 0
        # BLADE SLASH!
        @atk_buf = 0
        @slash_t = PHYS[:slash_dur]
        @slash_cd = PHYS[:slash_cd]
        sfx(:slash)
      end
    end

    # --- Shell States ---
    if @shell_mode == :drop_prep
      @shell_t -= 1
      @vy = 0.0
      if @shell_t <= 0
        @shell_mode = :drop
        @vy = PHYS[:shell_drop_vy]
      end
    elsif @shell_mode == :drop
      @vy = PHYS[:shell_drop_vy]
      @vx = move_dir * 1.1
      @fx.spawn_afterimage(:hero_shell, 0, @px, @py, @facing < 0, 1) if @frame % 2 == 0
      # Allow cancelling drop into jump if hitting jump? No, keep commitment crisp
    elsif @shell_mode == :dash
      @shell_t -= 1
      @vx = @facing * PHYS[:shell_dash_vx]
      @vy = 0.0
      @fx.spawn_afterimage(:hero_shell, 0, @px, @py, @facing < 0, 1) if @frame % 2 == 0
      if @shell_t <= 0
        @shell_mode = :none
        @vx *= 0.45
      end
    elsif @shell_mode == :land
      @shell_t -= 1
      @vx *= 0.7
      @shell_mode = :none if @shell_t <= 0
    else
      # Normal Horizontal Movement
      if @wall_lock <= 0
        accel = @on_ground ? PHYS[:ground_accel] : PHYS[:air_accel]
        decel = @on_ground ? PHYS[:ground_decel] : PHYS[:air_decel]
        if move_dir != 0
          @vx += move_dir * accel
          @vx = @vx.clamp(-PHYS[:max_run], PHYS[:max_run])
        else
          if @vx.abs <= decel
            @vx = 0.0
          else
            @vx -= (@vx > 0 ? decel : -decel)
          end
        end
      end

      # Coyote & Wall Slide
      if @on_ground
        @coyote = PHYS[:coyote_frames]
        @wall_dir = 0
        @wall_coyote = 0
      else
        @coyote -= 1 if @coyote > 0
        # Detect wall touch
        touch_l = solid_tile?(((@px + 2) / TILE).to_i, ((@py + 5) / TILE).to_i) ||
                  solid_tile?(((@px + 2) / TILE).to_i, ((@py + 12) / TILE).to_i)
        touch_r = solid_tile?(((@px + 13) / TILE).to_i, ((@py + 5) / TILE).to_i) ||
                  solid_tile?(((@px + 13) / TILE).to_i, ((@py + 12) / TILE).to_i)
        if touch_l && (in_left || @wall_coyote > 0)
          @wall_dir = -1
          @wall_coyote = 5 if touch_l
        elsif touch_r && (in_right || @wall_coyote > 0)
          @wall_dir = 1
          @wall_coyote = 5 if touch_r
        else
          @wall_coyote -= 1 if @wall_coyote > 0
          @wall_dir = 0 if @wall_coyote <= 0
        end
      end

      # Jump & Wall Jump
      if @jump_buf > 0
        if @coyote > 0
          @vy = PHYS[:jump_vy]
          @on_ground = false
          @coyote = 0
          @jump_buf = 0
          @sx = 0.76
          @sy = 1.28
          sfx(:jump)
          @fx.spawn_dust(@px + 8, @py + 15, 5, 7)
        elsif @wall_dir != 0 || @wall_coyote > 0
          wdir = @wall_dir != 0 ? @wall_dir : @facing
          @vx = -wdir * PHYS[:wall_jump_vx]
          @vy = PHYS[:wall_jump_vy]
          @facing = -wdir
          @wall_lock = 8
          @wall_dir = 0
          @wall_coyote = 0
          @jump_buf = 0
          @sx = 0.78
          @sy = 1.25
          sfx(:wall_jump)
          @fx.spawn_dust(@px + (wdir > 0 ? 14 : 2), @py + 8, 6, 7)
        end
      end

      # Variable Jump Height Cut
      if !in_jump && @vy < -1.5
        @vy *= PHYS[:jump_cut]
      end

      # Gravity with Apex Hang
      if @vy < 0
        grav = (@vy.abs < 0.75 && in_jump) ? PHYS[:grav_apex] : PHYS[:grav_rise]
      else
        grav = (@vy < 0.75 && in_jump) ? PHYS[:grav_apex] : PHYS[:grav_fall]
      end
      @vy += grav

      # Wall Slide clamp
      if !@on_ground && @wall_dir != 0 && @vy > PHYS[:wall_slide_vy] &&
         ((@wall_dir < 0 && in_left) || (@wall_dir > 0 && in_right))
        @vy = PHYS[:wall_slide_vy]
        @fx.spawn_dust(@px + (@wall_dir > 0 ? 13 : 3), @py + 10, 1, 6) if @frame % 5 == 0
      end

      @vy = PHYS[:max_fall] if @vy > PHYS[:max_fall]
    end

    # Move & Collide X / Y
    move_player_x(@vx)
    was_ground = @on_ground
    move_player_y(@vy)

    # Landing juice
    if !was_ground && @on_ground
      if @shell_mode == :drop
        @shell_mode = :land
        @shell_t = 6
        @sx = 1.38
        @sy = 0.65
        @fx.shake!(5, 2)
        @fx.spawn_dust(@px + 8, @py + 15, 8, 7)
        sfx(:land, -1, 1.0, 0.8)
      else
        @sx = 1.22
        @sy = 0.80
        @fx.spawn_dust(@px + 8, @py + 15, 4, 6)
        sfx(:land, -1, 0.5)
      end
    end

    # Update active slash hitbox (generous crescent reach)
    if @slash_t > 0
      sbx = @facing > 0 ? @px + 8 : @px - 20
      @slash_box = { x: sbx, y: @py - 2, w: 28, h: 18 }
    end

    # Spike & Pit Check
    check_hazards

    # Walk animation
    if @on_ground && @vx.abs > 0.3
      @anim_t += 0.22
    else
      @anim_t += 0.08
    end
  end

  def move_player_x(dx)
    @px += dx
    # Lock inside boss room once active
    if @boss_active
      min_x = @boss_room_left.to_f
      max_x = (@boss_room_right - 16).to_f
      if @px < min_x
        @px = min_x
        @vx = 0.0
      elsif @px > max_x
        @px = max_x
        @vx = 0.0
      end
    end

    left = @px + 3
    right = @px + 12
    top = @py + 2
    bottom = @py + 15
    ty0 = (top / TILE).to_i
    ty1 = (bottom / TILE).to_i

    if dx > 0
      tx = (right / TILE).to_i
      ty0.upto(ty1) do |ty|
        if solid_tile?(tx, ty)
          @px = tx * TILE - 13.0
          @vx = 0.0
          break
        end
      end
    elsif dx < 0
      tx = (left / TILE).to_i
      ty0.upto(ty1) do |ty|
        if solid_tile?(tx, ty)
          @px = (tx + 1) * TILE - 3.0
          @vx = 0.0
          break
        end
      end
    end
  end

  def move_player_y(dy)
    old_bottom = @py + 16
    @py += dy
    @on_ground = false

    left = @px + 3
    right = @px + 12
    tx0 = (left / TILE).to_i
    tx1 = (right / TILE).to_i

    if dy >= 0
      bottom = @py + 16
      ty = (bottom / TILE).to_i

      # Check cracked blocks first if Shell Dropping!
      if @shell_mode == :drop
        broke = false
        tx0.upto(tx1) do |tx|
          if mget(tx, ty) == tile_sets[:crack]
            mdel(tx, ty)
            broke = true
            @fx.spawn_sparks(tx * TILE + 8, ty * TILE + 8, 10, 6, 2.6, 18, false)
            @fx.shake!(5, 2)
            @fx.hitstop!(3)
            sfx(:crack)
          end
        end
        return if broke
      end

      # Solid tiles
      tx0.upto(tx1) do |tx|
        if solid_tile?(tx, ty)
          @py = ty * TILE - 16.0
          @vy = 0.0
          @on_ground = true
          return
        end
      end

      # One-way platforms
      if old_bottom <= ty * TILE + 3 && !(@shell_mode == :drop)
        tx0.upto(tx1) do |tx|
          if plat_tile?(tx, ty)
            @py = ty * TILE - 16.0
            @vy = 0.0
            @on_ground = true
            return
          end
        end
      end

      # Crumbling platforms
      @crumbles.each do |c|
        next unless c[:state] == :solid || c[:state] == :shake
        if @px + 12 > c[:x] && @px + 3 < c[:x] + 16 && old_bottom <= c[:y] + 4 && bottom >= c[:y]
          @py = c[:y] - 16.0
          @vy = 0.0
          @on_ground = true
          if c[:state] == :solid
            c[:state] = :shake
            c[:timer] = 24
          end
          return
        end
      end
    elsif dy < 0
      top = @py + 2
      ty = (top / TILE).to_i
      tx0.upto(tx1) do |tx|
        if solid_tile?(tx, ty)
          @py = (ty + 1) * TILE - 2.0
          @vy = 0.0
          return
        end
      end
    end
  end

  def check_hazards
    # Fell into pit
    if @py > @world_h + 12
      kill_player
      return
    end
    # Spike contact (forgiving inner box)
    tx0 = ((@px + 5) / TILE).to_i
    tx1 = ((@px + 10) / TILE).to_i
    ty0 = ((@py + 5) / TILE).to_i
    ty1 = ((@py + 14) / TILE).to_i
    tx0.upto(tx1) do |tx|
      ty0.upto(ty1) do |ty|
        if spike_tile?(tx, ty)
          hurt_player(1, @px + 8)
          return
        end
      end
    end
  end

  def trigger_just_parry(src_x, src_y)
    @parry_t = 0
    @shell_mode = :none
    @dash_cd = 4
    @inv_t = 38
    @parry_count += 1
    @fx.hitstop!(7)
    @fx.shake!(8, 4)
    @fx.flash!(5, 10)
    @fx.spawn_ring(@px + 8, @py + 8, 28, 10, 14)
    @fx.spawn_sparks(@px + 8, @py + 8, 14, 10, 3.4, 20, true)
    @fx.spawn_popup(@px + 8, @py - 8, "PARRY!", 10)
    sfx(:parry)
    trace_event(:parry, { stage: @stage, x: @px.to_i, y: @py.to_i })

    # Fire empowered counter shockwave
    dir = src_x >= @px + 8 ? 1 : -1
    @bullets << {
      x: @px + 8 + dir * 8, y: @py + 8,
      vx: dir * 5.2, vy: 0.0,
      friendly: true, reflectable: false, dmg: 3,
      life: 45, col: 10, r: 5, kind: :wave
    }
  end

  def hurt_player(dmg, src_x)
    return if $cfg[:god] || @inv_t > 0 || @respawn_timer > 0

    # Check Just-Parry window!
    if @parry_t > 0
      trigger_just_parry(src_x, @py + 8)
      return :parried
    end

    @hp -= dmg
    @damage_taken += dmg
    @inv_t = 52
    @shell_mode = :none
    kb = (@px + 8) < src_x ? -2.6 : 2.6
    @vx = kb
    @vy = -3.0
    @fx.hitstop!(5)
    @fx.shake!(8, 3)
    @fx.flash!(4, 8)
    @fx.spawn_sparks(@px + 8, @py + 8, 10, 8, 2.5, 16, true)
    sfx(:player_hit)
    trace_event(:hit, { hp: @hp, stage: @stage })

    if @hp <= 0
      kill_player
    end
    :hit
  end

  def kill_player
    return if @respawn_timer > 0
    @hp = 0
    @deaths += 1
    @total_deaths += 1
    @respawn_timer = 18
    @fx.shake!(8, 4)
    @fx.spawn_sparks(@px + 8, @py + 8, 16, 8, 3.0, 22, true)
    sfx(:player_hit, -1, 1.0, 0.7)
    trace_event(:dead, { stage: @stage, boss: @boss_active ? 1 : 0, frame: @frame })
  end

  def do_respawn
    @hp = @max_hp
    @px = @cp_x
    @py = @cp_y
    reset_player_physics
    @bullets.clear
    @warnings.clear
    if @boss_active && @boss
      # Reset boss cleanly for fair retry
      spec = BOSS_SPECS[@stage] || BOSS_SPECS[1]
      @boss[:hp] = spec[:hp]
      @boss[:phase] = 1
      @boss[:x] = @boss_spawn_x
      @boss[:y] = @stage == 2 ? 84.0 : 144.0
      @boss[:vx] = 0.0
      @boss[:vy] = 0.0
      @boss[:state] = :idle
      @boss[:timer] = 40
    end
  end

  def update_crumbles
    @crumbles.each do |c|
      if c[:state] == :shake
        c[:timer] -= 1
        if c[:timer] <= 0
          c[:state] = :gone
          c[:timer] = 110
          @fx.spawn_dust(c[:x] + 8, c[:y] + 8, 5, 5)
          sfx(:crack, -1, 0.5, 1.3)
        end
      elsif c[:state] == :gone
        c[:timer] -= 1
        c[:state] = :solid if c[:timer] <= 0
      end
    end
  end

  def update_crystals
    @crystals.each do |c|
      c[:glow] -= 1 if c[:glow] > 0
      next unless @shell_mode == :drop
      if overlap?(@px + 1, @py + 1, 14, 15, c[:x] - 2, c[:y] - 2, 20, 20)
        @vy = @bot.down?(1) ? PHYS[:shell_bounce_vy] * 1.08 : PHYS[:shell_bounce_vy]
        @shell_mode = :none
        @dash_cd = 0
        @inv_t = 12 if @inv_t < 12
        @sx = 0.72
        @sy = 1.32
        c[:glow] = 20
        @fx.hitstop!(3)
        @fx.spawn_ring(c[:x] + 8, c[:y] + 8, 16, 12, 12)
        @fx.spawn_sparks(c[:x] + 8, c[:y] + 8, 8, 12, 2.4, 15, true)
        sfx(:shell_bounce)
      end
    end
  end

  def update_checkpoints_and_gems
    @checkpoints.each do |cp|
      next if cp[:lit]
      if overlap?(@px, @py, 16, 16, cp[:x] - 4, cp[:y] - 4, 24, 24)
        cp[:lit] = true
        @cp_x = cp[:x]
        @cp_y = cp[:y]
        @hp = @max_hp
        @fx.spawn_ring(cp[:x] + 8, cp[:y] + 8, 22, 12, 16)
        @fx.spawn_sparks(cp[:x] + 8, cp[:y] + 8, 12, 12, 2.4, 20, true)
        @fx.spawn_popup(cp[:x] + 8, cp[:y] - 8, "CHECKPOINT!", 12)
        sfx(:checkpoint)
        trace_event(:checkpoint, { stage: @stage })
      end
    end

    @gems.each do |g|
      next if g[:got]
      g[:bob] += 0.1
      if overlap?(@px, @py, 16, 16, g[:x] + 2, g[:y] + 2, 12, 12)
        g[:got] = true
        @gems_collected += 1
        @total_gems += 1
        @fx.spawn_ring(g[:x] + 8, g[:y] + 8, 18, 10, 14)
        @fx.spawn_sparks(g[:x] + 8, g[:y] + 8, 12, 10, 2.6, 18, true)
        @fx.spawn_popup(g[:x] + 8, g[:y] - 8, "MOON GEM!", 10)
        sfx(:gem)
        trace_event(:gem, { stage: @stage, count: @gems_collected })
      end
    end
  end

  def update_enemies
    @enemies.each do |e|
      next if e[:hp] <= 0
      e[:flash] -= 1 if e[:flash] > 0
      e[:anim] += 1
      e[:timer] += 1

      dist_x = (@px - e[:x]).abs
      next if dist_x > SCREEN_W + 48

      case e[:kind]
      when :slime, :shield
        e[:x] += e[:vx]
        e[:dir] = e[:vx] < 0 ? -1 : 1
        ahead_tx = ((e[:x] + (e[:dir] > 0 ? 15 : 0)) / TILE).to_i
        foot_ty = ((e[:y] + 16) / TILE).to_i
        body_ty = ((e[:y] + 8) / TILE).to_i
        if solid_tile?(ahead_tx, body_ty) || !solid_tile?(ahead_tx, foot_ty) || (e[:x] - e[:home_x]).abs > 64
          e[:vx] = -e[:vx]
        end
        # Shield knight faces player when close
        if e[:kind] == :shield && dist_x < 72
          e[:dir] = @px < e[:x] ? -1 : 1
        end
      when :turret
        e[:dir] = @px < e[:x] ? -1 : 1
        if e[:timer] % 95 == 0 && dist_x < 170
          @bullets << {
            x: e[:x] + 8 + e[:dir] * 6, y: e[:y] + 8,
            vx: e[:dir] * 2.2, vy: 0.0,
            friendly: false, reflectable: true, dmg: 1,
            life: 140, col: 14, r: 3, kind: :orb
          }
          sfx(:slash, -1, 0.4, 1.5)
        end
      when :bat
        e[:x] = e[:home_x] + sin(e[:timer] * 0.04) * 32.0
        e[:y] = e[:home_y] + cos(e[:timer] * 0.07) * 14.0
        e[:dir] = @px < e[:x] ? -1 : 1
      when :mage
        e[:dir] = @px < e[:x] ? -1 : 1
        e[:y] = e[:home_y] + sin(e[:timer] * 0.06) * 6.0
        if e[:timer] % 105 == 0 && dist_x < 185
          ang = atan2((@py + 8) - (e[:y] + 8), (@px + 8) - (e[:x] + 8))
          @bullets << {
            x: e[:x] + 8, y: e[:y] + 8,
            vx: cos(ang) * 2.1, vy: sin(ang) * 2.1,
            friendly: false, reflectable: true, dmg: 1,
            life: 150, col: 12, r: 4, kind: :orb
          }
          sfx(:slash, -1, 0.45, 1.8)
        end
      end

      # Player Slash vs Enemy
      if @slash_box && overlap?(@slash_box[:x], @slash_box[:y], @slash_box[:w], @slash_box[:h], e[:x] + 1, e[:y] + 1, 14, 14)
        if e[:flash] <= 0
          blocked = e[:kind] == :shield && ((@facing > 0 && e[:dir] < 0 && @px < e[:x]) || (@facing < 0 && e[:dir] > 0 && @px > e[:x]))
          if blocked
            e[:flash] = 8
            @vx = -@facing * 2.0
            @fx.spawn_sparks(e[:x] + 8, e[:y] + 8, 6, 7, 2.0, 10, true)
            sfx(:clang)
          else
            damage_enemy(e, 1)
          end
        end
      end

      # Player Shell Drop / Dash vs Enemy
      if overlap?(@px + 2, @py + 2, 12, 13, e[:x] + 1, e[:y] + 1, 14, 14)
        if @shell_mode == :drop
          damage_enemy(e, 2)
          @vy = @bot.down?(1) ? PHYS[:shell_bounce_vy] * 1.06 : PHYS[:shell_bounce_vy]
          @shell_mode = :none
          @inv_t = 14 if @inv_t < 14
          @sx = 0.72
          @sy = 1.32
          sfx(:shell_bounce)
        elsif @shell_mode == :dash
          if @parry_t > 0
            trigger_just_parry(e[:x] + 8, e[:y] + 8)
            damage_enemy(e, 2)
          else
            damage_enemy(e, 1)
            @inv_t = 14 if @inv_t < 14
          end
        else
          hurt_player(1, e[:x] + 8)
        end
      end
    end
  end

  def damage_enemy(e, dmg)
    e[:hp] -= dmg
    e[:flash] = 10
    @damage_dealt += dmg
    @fx.hitstop!(3)
    @fx.spawn_sparks(e[:x] + 8, e[:y] + 8, 8, 9, 2.4, 14, true)
    if e[:hp] <= 0
      sfx(:enemy_die)
      @fx.spawn_sparks(e[:x] + 8, e[:y] + 8, 14, 10, 3.0, 20, true)
      @fx.spawn_ring(e[:x] + 8, e[:y] + 8, 16, 9, 12)
    else
      sfx(:hit_enemy)
    end
  end

  # ============================================================
  # 3-Boss AI & Combat Logic
  # ============================================================
  def update_boss
    b = @boss
    b[:flash] -= 1 if b[:flash] > 0
    b[:anim] += 1

    # Phase 2 transition for Stage 3 Final Boss
    if b[:id] == 3 && b[:phase] == 1 && b[:hp] <= (b[:max_hp] / 2) && b[:state] != :phase2
      b[:phase] = 2
      b[:state] = :phase2
      b[:timer] = 42
      b[:vx] = 0.0
      b[:vy] = 0.0
      @bullets.clear
      @warnings.clear
      @fx.shake!(18, 4)
      @fx.flash!(8, 8)
      @fx.spawn_ring(b[:x] + 16, b[:y] + 16, 48, 8, 22)
      @fx.spawn_popup(b[:x] + 16, b[:y] - 10, "OVERDRIVE!", 8)
      sfx(:boss_phase2)
      trace_event(:boss_phase2, { stage: 3 })
      return
    end

    if b[:state] == :phase2
      b[:timer] -= 1
      @fx.spawn_sparks(b[:x] + 16, b[:y] + 16, 2, 8, 2.8, 14, true) if @frame % 3 == 0
      if b[:timer] <= 0
        b[:state] = :idle
        b[:timer] = 20
      end
      return
    end

    if b[:state] == :stunned
      b[:timer] -= 1
      b[:vx] *= 0.85
      b[:x] += b[:vx]
      clamp_boss_x(b)
      if b[:timer] <= 0
        b[:state] = :idle
        b[:timer] = 24
      end
    elsif b[:state] == :idle
      b[:facing] = @px < b[:x] + 8 ? -1 : 1
      # Boss 2 hovers gently at reachable jump height
      if b[:id] == 2
        b[:y] += (104.0 + sin(b[:anim] * 0.06) * 6.0 - b[:y]) * 0.1
      end
      b[:timer] -= 1
      if b[:timer] <= 0
        choose_boss_attack(b)
      end
    elsif b[:state] == :telegraph
      b[:timer] -= 1
      if b[:timer] <= 0
        execute_boss_attack(b)
      end
    elsif b[:state] == :attack
      step_boss_attack(b)
    elsif b[:state] == :recover
      b[:vx] *= 0.85
      b[:x] += b[:vx]
      clamp_boss_x(b)
      b[:timer] -= 1
      if b[:timer] <= 0
        b[:state] = :idle
        b[:timer] = b[:phase] == 2 ? 20 : 30
      end
    end

    # --- Player Attacks vs Boss ---
    if @slash_box && overlap?(@slash_box[:x], @slash_box[:y], @slash_box[:w], @slash_box[:h], b[:x] + 3, b[:y] + 3, 26, 28)
      if b[:flash] <= 0
        dmg = b[:state] == :stunned ? 2 : 1
        damage_boss(b, dmg)
      end
    end

    # Player Body / Shell vs Boss
    if overlap?(@px + 2, @py + 2, 12, 13, b[:x] + 6, b[:y] + 6, 20, 24)
      if @shell_mode == :drop
        dmg = (b[:state] == :stunned || b[:state] == :recover) ? 3 : 2
        damage_boss(b, dmg)
        @vy = @bot.down?(1) ? PHYS[:shell_bounce_vy] * 1.08 : PHYS[:shell_bounce_vy]
        @shell_mode = :none
        @inv_t = 18 if @inv_t < 18
        @sx = 0.72
        @sy = 1.32
        sfx(:shell_bounce)
      elsif @parry_t > 0
        trigger_just_parry(b[:x] + 16, b[:y] + 16)
        if b[:state] == :attack && (b[:atk] == :charge || b[:atk] == :dash_slash || b[:atk] == :swoop)
          b[:state] = :stunned
          b[:timer] = 85
          b[:vx] = -b[:facing] * 1.5
          @fx.spawn_popup(b[:x] + 16, b[:y] - 10, "STUNNED!", 10)
        end
      elsif b[:state] != :stunned
        hurt_player(1, b[:x] + 16)
      end
    end
  end

  def clamp_boss_x(b)
    min_x = @boss_room_left + 4.0
    max_x = @boss_room_right - 36.0
    b[:x] = b[:x].clamp(min_x, max_x)
  end

  def choose_boss_attack(b)
    spec = BOSS_SPECS[b[:id]]
    pool =
      if b[:id] == 1
        [:slam, :rocks, :charge]
      elsif b[:id] == 2
        [:swoop, :prism_orbs, :beam]
      else
        b[:phase] == 2 ? [:dash_slash, :orb_fan, :meteor_stomp, :twin_laser] : [:dash_slash, :orb_fan, :meteor_stomp]
      end
    atk = pool[b[:atk_idx] % pool.size]
    b[:atk_idx] += 1 + (rand(100) < 35 ? 1 : 0)
    b[:atk] = atk
    b[:facing] = @px < b[:x] + 8 ? -1 : 1
    b[:state] = :telegraph
    b[:timer] = spec[:attacks][atk][:telegraph]
    b[:target_x] = @px
    b[:beam_y] = 164.0
    sfx(:boss_warn, -1, 0.75)

    # Pre-place ceiling warnings for rocks / meteor_stomp
    if atk == :rocks
      3.times do |i|
        wx = @boss_room_left + 32.0 + i * 80.0 + rand(-18..18)
        @warnings << { x: wx, y: 24.0, timer: 32, kind: :rock }
      end
    elsif atk == :meteor_stomp
      @warnings << { x: (@px + 8).clamp(@boss_room_left + 24.0, @boss_room_right - 24.0), y: 168.0, timer: 32, kind: :stomp }
    end
  end

  def execute_boss_attack(b)
    b[:state] = :attack
    case b[:atk]
    when :slam
      @fx.shake!(8, 3)
      sfx(:boss_slam)
      # Dual low shockwaves along the floor (y = 168)
      [-1, 1].each do |dir|
        @bullets << {
          x: b[:x] + 16 + dir * 10, y: 168.0,
          vx: dir * 2.6, vy: 0.0,
          friendly: false, reflectable: false, dmg: 1,
          life: 115, col: 9, r: 6, kind: :shockwave
        }
      end
      b[:timer] = 18
    when :rocks
      @fx.shake!(6, 2)
      sfx(:boss_slam, -1, 0.8, 0.85)
      b[:timer] = 28
    when :charge
      b[:vx] = b[:facing] * 3.6
      b[:timer] = 44
      sfx(:shell_dash, -1, 1.0, 0.7)
    when :swoop
      b[:vx] = b[:facing] * 3.2
      b[:vy] = 2.2
      b[:timer] = 44
      sfx(:shell_dash, -1, 1.0, 1.2)
    when :prism_orbs
      2.times do |i|
        ang = atan2((@py + 8) - (b[:y] + 16), (@px + 8) - (b[:x] + 16)) + (i == 0 ? -0.18 : 0.18)
        @bullets << {
          x: b[:x] + 16, y: b[:y] + 16,
          vx: cos(ang) * 1.9, vy: sin(ang) * 1.9,
          friendly: false, reflectable: true, dmg: 1,
          life: 150, col: 14, r: 4, kind: :orb
        }
      end
      sfx(:boss_laser, -1, 0.7, 1.4)
      b[:timer] = 24
    when :beam
      sfx(:boss_laser)
      @fx.shake!(8, 3)
      b[:timer] = 20
    when :dash_slash
      b[:vx] = b[:facing] * (b[:phase] == 2 ? 4.4 : 3.8)
      b[:timer] = 36
      sfx(:slash, -1, 1.0, 0.7)
    when :orb_fan
      cnt = b[:phase] == 2 ? 4 : 3
      cnt.times do |i|
        spread = (i - (cnt - 1) / 2.0) * 0.24
        ang = atan2((@py + 8) - (b[:y] + 16), (@px + 8) - (b[:x] + 16)) + spread
        @bullets << {
          x: b[:x] + 16, y: b[:y] + 16,
          vx: cos(ang) * (b[:phase] == 2 ? 2.6 : 2.3), vy: sin(ang) * (b[:phase] == 2 ? 2.6 : 2.3),
          friendly: false, reflectable: true, dmg: 1,
          life: 140, col: 12, r: 4, kind: :orb
        }
      end
      sfx(:boss_laser, -1, 0.7, 1.3)
      b[:timer] = 22
    when :meteor_stomp
      w = @warnings.first
      b[:x] = w ? (w[:x] - 16.0) : (@px - 8.0)
      clamp_boss_x(b)
      b[:y] = 28.0
      b[:vy] = 5.5
      b[:timer] = 36
    when :twin_laser
      sfx(:boss_laser)
      @fx.shake!(8, 3)
      [-1, 1].each do |dir|
        @bullets << {
          x: b[:x] + 16, y: 168.0,
          vx: dir * 3.1, vy: 0.0,
          friendly: false, reflectable: false, dmg: 1,
          life: 100, col: 8, r: 6, kind: :shockwave
        }
      end
      b[:timer] = 30
    end
  end

  def step_boss_attack(b)
    spec = BOSS_SPECS[b[:id]]
    b[:timer] -= 1

    case b[:atk]
    when :charge, :dash_slash
      b[:x] += b[:vx]
      if b[:x] <= @boss_room_left + 4 || b[:x] >= @boss_room_right - 36
        clamp_boss_x(b)
        b[:vx] = 0.0
        @fx.shake!(6, 3)
        b[:timer] = 0
      end
    when :swoop
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      if b[:y] >= 140.0
        b[:y] = 140.0
        b[:vy] = 0.0
      end
      clamp_boss_x(b)
    when :beam
      # Horizontal prism beam hitbox (cleanly jumpable floor sweep)
      if (@py + 8 - b[:beam_y]).abs < 7
        hurt_player(1, b[:x] + 16)
      end
      if b[:timer] <= 0
        # Exhausted dive-stick to ground for juicy Shell Drop punish!
        b[:y] = 144.0
        b[:state] = :recover
        b[:timer] = spec[:attacks][:beam][:recover]
        @fx.spawn_dust(b[:x] + 16, 174, 8, 12)
        return
      end
    when :meteor_stomp
      b[:y] += b[:vy]
      if b[:y] >= 144.0
        b[:y] = 144.0
        b[:vy] = 0.0
        @fx.shake!(8, 4)
        sfx(:boss_slam)
        [-1, 1].each do |dir|
          @bullets << {
            x: b[:x] + 16, y: 168.0,
            vx: dir * 2.8, vy: 0.0,
            friendly: false, reflectable: false, dmg: 1,
            life: 100, col: 9, r: 6, kind: :shockwave
          }
        end
        b[:timer] = 0
      end
    end

    if b[:timer] <= 0
      b[:vx] = 0.0
      b[:vy] = 0.0
      b[:state] = :recover
      b[:timer] = spec[:attacks][b[:atk]][:recover]
      b[:timer] = (b[:timer] * 0.88).to_i if b[:phase] == 2
    end
  end

  def damage_boss(b, dmg)
    return if b[:hp] <= 0
    b[:hp] -= dmg
    b[:hp] = 0 if b[:hp] < 0
    b[:flash] = 10
    @damage_dealt += dmg
    @fx.hitstop!(4)
    @fx.shake!(5, 2)
    @fx.spawn_sparks(b[:x] + 16, b[:y] + 16, 10, 10, 2.8, 16, true)
    sfx(:hit_enemy, -1, 1.0, 0.9)

    if b[:hp] <= 0
      @boss_cleared = true
      @clear_timer = 0
      @bullets.clear
      @warnings.clear
      @fx.hitstop!(10)
      @fx.shake!(16, 4)
      @fx.flash!(8, 7)
      stop_music
      sfx(:boss_die)
      music(:bgm_clear, false, 0.85)
      trace_event(:boss_clear, { stage: @stage, frames: @stage_frames, deaths: @deaths })
    end
  end

  def update_warnings
    @warnings.dup.each do |w|
      w[:timer] -= 1
      if w[:timer] <= 0 && w[:kind] == :rock
        @bullets << {
          x: w[:x], y: 16.0,
          vx: 0.0, vy: 3.1,
          friendly: false, reflectable: false, dmg: 1,
          life: 90, col: 6, r: 6, kind: :rock
        }
      end
    end
    @warnings.reject! { |w| w[:timer] <= 0 }
  end

  def update_bullets
    @bullets.dup.each do |bul|
      break if @boss_cleared || @respawn_timer > 0
      bul[:x] += bul[:vx]
      bul[:y] += bul[:vy]
      bul[:life] -= 1

      # Tile wall collision for rocks/orbs
      tx = (bul[:x] / TILE).to_i
      ty = (bul[:y] / TILE).to_i
      if bul[:kind] != :wave && bul[:kind] != :shockwave && solid_tile?(tx, ty)
        bul[:life] = 0
        @fx.spawn_sparks(bul[:x], bul[:y], 5, bul[:col], 1.8, 10, false)
        next
      end

      if bul[:friendly]
        # Friendly reflected orb or parry wave hits enemies & boss
        @enemies.each do |e|
          next if e[:hp] <= 0
          if overlap?(bul[:x] - bul[:r], bul[:y] - bul[:r], bul[:r] * 2, bul[:r] * 2, e[:x], e[:y], 16, 16)
            damage_enemy(e, bul[:dmg])
            bul[:life] = 0 if bul[:kind] != :wave
          end
        end
        if @boss_active && @boss && @boss[:hp] > 0
          if overlap?(bul[:x] - bul[:r], bul[:y] - bul[:r], bul[:r] * 2, bul[:r] * 2, @boss[:x] + 2, @boss[:y] + 2, 28, 28)
            damage_boss(@boss, bul[:dmg])
            bul[:life] = 0
          end
        end
      else
        # Player Slash deflects reflectable orbs!
        if bul[:reflectable] && @slash_box &&
           overlap?(@slash_box[:x] - 2, @slash_box[:y] - 2, @slash_box[:w] + 4, @slash_box[:h] + 4,
                    bul[:x] - bul[:r], bul[:y] - bul[:r], bul[:r] * 2, bul[:r] * 2)
          bul[:friendly] = true
          bul[:reflectable] = false
          if @boss_active && @boss && @boss[:hp] > 0
            ang = atan2((@boss[:y] + 16) - bul[:y], (@boss[:x] + 16) - bul[:x])
            bul[:vx] = cos(ang) * 4.2
            bul[:vy] = sin(ang) * 4.2
          else
            bul[:vx] = -bul[:vx] * 1.65
            bul[:vy] = -bul[:vy] * 1.65
          end
          bul[:dmg] = 3
          bul[:col] = 10
          bul[:life] = 90
          @fx.hitstop!(4)
          @fx.spawn_sparks(bul[:x], bul[:y], 10, 10, 2.8, 14, true)
          @fx.spawn_popup(bul[:x], bul[:y] - 8, "REFLECT!", 10)
          sfx(:parry, -1, 0.9, 1.15)
          trace_event(:reflect, { stage: @stage })
          next
        end

        # Hit player
        if overlap?(@px + 3, @py + 3, 10, 12, bul[:x] - bul[:r], bul[:y] - bul[:r], bul[:r] * 2, bul[:r] * 2)
          res = hurt_player(bul[:dmg], bul[:x])
          bul[:life] = 0 if res == :hit || res == :parried
        end
      end
    end
    @bullets.reject! { |b| b[:life] <= 0 }
  end

  def update_camera
    if @boss_active
      target_x = (@boss_room_left - TILE).clamp(0.0, [(@world_w - SCREEN_W).to_f, 0.0].max)
      target_y = [(@world_h - SCREEN_H).to_f, 0.0].max
    else
      target_x = (@px + @facing * 24 - SCREEN_W * 0.42).clamp(0.0, [(@world_w - SCREEN_W).to_f, 0.0].max)
      target_y = (@py - SCREEN_H * 0.55).clamp(0.0, [(@world_h - SCREEN_H).to_f, 0.0].max)
    end
    @cam_x += (target_x - @cam_x) * 0.14
    @cam_y += (target_y - @cam_y) * 0.14
  end

  def advance_after_clear
    if @light_surf
      free_surface(@light_surf)
      @light_surf = nil
    end

    if @stage < 3
      next_hp = @boss_rush ? [@hp + 2, @max_hp].min : @max_hp
      run GameScene.new(@stage + 1, {
        boss_rush: @boss_rush,
        boss: @boss_rush,
        hp: next_hp,
        total_frames: @total_frames,
        total_deaths: @total_deaths,
        total_gems: @total_gems
      })
    else
      save_clear_record(@total_frames, @total_deaths, @total_gems, @boss_rush)
      trace_event(:all_clear, { frames: @total_frames, deaths: @total_deaths, gems: @total_gems })
      run ResultScene.new(@total_frames, @total_deaths, @total_gems, @boss_rush)
    end
  end

  # ============================================================
  # Drawing (Parallax BG, World, Lightmap, Additive FX, HUD)
  # ============================================================
  def draw
    cls(0)
    draw_background

    sh = @fx.shake_offset
    cx = @cam_x.to_i + sh[0]
    cy = @cam_y.to_i + sh[1]
    camera(cx, cy)

    # Tilemap
    map(@map_name)

    # Crumbling platforms
    @crumbles.each do |c|
      next if c[:state] == :gone
      ox = c[:state] == :shake ? rand(-1..1) : 0
      spr(:tile_crumble, c[:x].to_i + ox, c[:y].to_i, false, 2)
    end

    # Bounce crystals
    @crystals.each do |c|
      bob = (sin(@frame * 0.08 + c[:x] * 0.05) * 2.0).to_i
      blend(:add)
      circfill(c[:x].to_i + 8, c[:y].to_i + 8 + bob, c[:glow] > 0 ? 11 : 7, 12, c[:glow] > 0 ? 0.55 : 0.25)
      blend(:normal)
      spr(:crystal, c[:x].to_i, c[:y].to_i + bob, false, 2)
    end

    # Checkpoints
    @checkpoints.each do |cp|
      spr(cp[:lit] ? :checkpoint_lit : :checkpoint, cp[:x].to_i, cp[:y].to_i, false, 2)
      if cp[:lit]
        blend(:add)
        circfill(cp[:x].to_i + 8, cp[:y].to_i + 5, 8 + (sin(@frame * 0.12) * 2).to_i, 12, 0.3)
        blend(:normal)
      end
    end

    # Moon Gems
    @gems.each do |g|
      next if g[:got]
      gy = g[:y].to_i + (sin(g[:bob]) * 2.5).to_i
      blend(:add)
      circfill(g[:x].to_i + 8, gy + 8, 7, 10, 0.28)
      blend(:normal)
      spr(:moon_gem, g[:x].to_i, gy, false, 2)
    end

    # Enemies
    @enemies.each do |e|
      next if e[:hp] <= 0
      next if (e[:x] - @cam_x).abs > SCREEN_W + 32
      spr_sym =
        if e[:kind] == :slime then :enemy_slime
        elsif e[:kind] == :shield then :enemy_shield
        elsif e[:kind] == :turret then :enemy_turret
        elsif e[:kind] == :bat then :enemy_bat
        else :enemy_mage
        end
      fr = (e[:anim] / 12) % 2
      if e[:flash] > 0 && (e[:flash] / 2) % 2 == 0
        pal(3, 7); pal(8, 7); pal(C_BLUE, 7); pal(5, 7)
      end
      spr(spr_id(spr_sym, fr), e[:x].to_i, e[:y].to_i, e[:dir] > 0, 3)
      pal()
    end

    # Boss
    draw_boss if @boss_active && @boss

    # Warnings
    @warnings.each do |w|
      blink = (@frame / 3) % 2 == 0
      if w[:kind] == :rock
        line(w[:x].to_i, 16, w[:x].to_i, 160, blink ? 8 : 9, 1, 0.5)
        print_text("!", w[:x].to_i, 20, blink ? 10 : 8, 8, 1.0, :center, 0)
      else
        rect(w[:x].to_i - 12, 148, 24, 12, blink ? 8 : 10, 1, 0.85)
        print_text("!", w[:x].to_i, 138, blink ? 10 : 8, 8, 1.0, :center, 0)
      end
    end

    # Bullets
    @bullets.each do |bul|
      blend(:add)
      circfill(bul[:x].to_i, bul[:y].to_i, bul[:r] + 2, bul[:col], 0.35)
      blend(:normal)
      if bul[:kind] == :rock
        circfill(bul[:x].to_i, bul[:y].to_i, bul[:r], 5)
        circfill(bul[:x].to_i - 1, bul[:y].to_i - 1, bul[:r] - 2, 6)
      elsif bul[:kind] == :shockwave
        rectfill(bul[:x].to_i - 6, bul[:y].to_i - 3, 12, 8, bul[:col])
        rectfill(bul[:x].to_i - 4, bul[:y].to_i - 1, 8, 4, 7)
      elsif bul[:kind] == :wave
        circfill(bul[:x].to_i, bul[:y].to_i, bul[:r], 10)
        circfill(bul[:x].to_i, bul[:y].to_i, bul[:r] - 2, 7)
      else
        circfill(bul[:x].to_i, bul[:y].to_i, bul[:r], bul[:col])
        circfill(bul[:x].to_i, bul[:y].to_i, [bul[:r] - 2, 1].max, 7)
      end
    end

    # Player
    draw_player

    # World particles & popups
    @fx.draw_world

    # Stage 2 Cavern Lightmap (offscreen :gpu surface)
    draw_cavern_lightmap(cx, cy) if @stage == 2 && @light_surf

    # HUD (screen space)
    camera(0, 0)
    @fx.draw_screen_flash
    draw_hud

    # Respawn wipe curtain
    if @respawn_timer > 0
      prog = 1.0 - ((@respawn_timer - 9).abs / 9.0)
      h = (SCREEN_H * 0.5 * prog).to_i + 2
      rectfill(0, 0, SCREEN_W, h, 0)
      rectfill(0, SCREEN_H - h, SCREEN_W, h, 0)
    end
  end

  def draw_background
    if @stage == 1
      bg(:sky, dim: 0.50, tint: "#3A5298", fit: :cover)
      bg(:mountain, dim: 0.38, scroll_x: @cam_x * 0.22, mirror_x: true, fit: :height)
      # Moon in sky
      blend(:add)
      circfill(266, 36, 18, 10, 0.16)
      blend(:normal)
      circfill(266, 36, 11, 7)
      circfill(271, 33, 9, 1)
    elsif @stage == 2
      bg(:cave, dim: 0.55, scroll_x: @cam_x * 0.25, mirror_x: true, fit: :height)
    else
      bg(:space, dim: 0.35, scroll_x: @cam_x * 0.12, loop_x: true, fit: :cover)
      bg(:cyber, dim: 0.45, alpha: 0.52, scroll_x: @cam_x * 0.35, loop_x: true, fit: :height)
      # Crimson Eclipse
      blend(:add)
      circfill(160, 42, 22, 8, 0.25)
      blend(:normal)
      circfill(160, 42, 14, 0)
      circ(160, 42, 14, 8)
    end
  end

  def draw_cavern_lightmap(cx, cy)
    render_to(@light_surf) do
      cls(1, 0.52)
      blend(:erase)
      # Player lantern aura
      circfill((@px + 8 - cx).to_i, (@py + 8 - cy).to_i, 44, 7, 0.95)
      circfill((@px + 8 - cx).to_i, (@py + 8 - cy).to_i, 62, 7, 0.45)
      # Crystals & Gems & Boss glow
      @crystals.each { |c| circfill((c[:x] + 8 - cx).to_i, (c[:y] + 8 - cy).to_i, 30, 7, 0.85) }
      @gems.each { |g| circfill((g[:x] + 8 - cx).to_i, (g[:y] + 8 - cy).to_i, 24, 7, 0.8) unless g[:got] }
      @checkpoints.each { |cp| circfill((cp[:x] + 8 - cx).to_i, (cp[:y] + 8 - cy).to_i, 36, 7, 0.85) if cp[:lit] }
      if @boss_active && @boss
        circfill((@boss[:x] + 16 - cx).to_i, (@boss[:y] + 16 - cy).to_i, 52, 7, 0.9)
      end
      blend(:normal)
    end
    camera(0, 0)
    draw_surface(@light_surf, 0, 0)
    camera(cx, cy)
  end

  def draw_player
    return if @inv_t > 0 && (@inv_t / 3) % 2 == 0

    # Parry shield glow
    if @parry_t > 0
      blend(:add)
      circfill(@px.to_i + 8, @py.to_i + 8, 12, 10, 0.42)
      circ(@px.to_i + 8, @py.to_i + 8, 12, 7, 0.85)
      blend(:normal)
    end

    if @shell_mode != :none
      rot = @shell_mode == :dash ? (@frame * 24 * @facing) % 360 : 0.0
      spr_ex(:hero_shell, @px.to_i, @py.to_i, rot, @sx, @sy, @facing < 0, false, 1)
    else
      spr_sym =
        if !@on_ground
          @wall_dir != 0 ? :hero_wall : :hero_jump
        elsif @vx.abs > 0.3
          :hero_run
        else
          :hero_idle
        end
      fr = spr_sym == :hero_run ? (@anim_t.to_i % 2) : 0
      spr_ex(spr_id(spr_sym, fr), @px.to_i, @py.to_i, 0.0, @sx, @sy, @facing < 0, false, 1)
    end

    # Additive crescent slash arc
    if @slash_t > 0 && @slash_box
      blend(:add)
      al = @slash_t.to_f / PHYS[:slash_dur]
      spr_ex(:fx_slash, @slash_box[:x].to_i + 4, @slash_box[:y].to_i, 0.0, 1.35, 1.15, @facing < 0, false, 1, al)
      blend(:normal)
    end
  end

  def draw_boss
    b = @boss
    spec = BOSS_SPECS[b[:id]]
    bpal = (b[:id] == 3 && b[:phase] == 2) ? spec[:pal_p2] : spec[:pal]
    flip = b[:facing] > 0

    # Telegraph visual cue
    if b[:state] == :telegraph
      blink = (@frame / 3) % 2 == 0
      blend(:add)
      circ(b[:x].to_i + 16, b[:y].to_i + 16, 20 + (b[:timer] % 6), blink ? 10 : 8, 0.7)
      if b[:atk] == :beam
        line(@boss_room_left.to_i, b[:beam_y].to_i, @boss_room_right.to_i, b[:beam_y].to_i, blink ? 14 : 7, 1, 0.85)
      elsif b[:atk] == :charge || b[:atk] == :dash_slash
        line(b[:x].to_i + 16, b[:y].to_i + 16, b[:x].to_i + 16 + b[:facing] * 120, b[:y].to_i + 16, 8, 1, 0.7)
      end
      blend(:normal)
    end

    # Active Prism Beam
    if b[:state] == :attack && b[:atk] == :beam
      blend(:add)
      rectfill(@boss_room_left.to_i, b[:beam_y].to_i - 7, (@boss_room_right - @boss_room_left).to_i, 14, 14, 0.75)
      rectfill(@boss_room_left.to_i, b[:beam_y].to_i - 3, (@boss_room_right - @boss_room_left).to_i, 6, 7, 0.95)
      blend(:normal)
    end

    # Boss sprite (flash white on hit)
    if b[:flash] > 0 && (b[:flash] / 2) % 2 == 0
      pal(5, 7); pal(6, 7); pal(8, 7); pal(9, 7); pal(12, 7); pal(14, 7)
    end
    fr = (b[:anim] / 14) % 2
    oy = b[:state] == :stunned ? 2 : 0
    spr(spr_id(spec[:spr], fr), b[:x].to_i, b[:y].to_i + oy, flip, bpal)
    pal()

    if b[:state] == :stunned
      print_text("STUN", b[:x].to_i + 16, b[:y].to_i - 10, 10, 8, 1.0, :center, 0)
    end
  end

  def draw_hud
    # Top semi-transparent bar
    rectfill(0, 0, SCREEN_W, 18, 0, 0.62)

    # HP Pips
    @max_hp.times do |i|
      hx = 6 + i * 11
      col = i < @hp ? 8 : 5
      rectfill(hx, 5, 8, 8, col)
      rectfill(hx + 1, 6, 3, 2, 7) if i < @hp
      rect(hx, 5, 8, 8, 0)
    end

    # Shell Dash cooldown mini-bar
    cd_ratio = 1.0 - (@dash_cd.to_f / PHYS[:shell_dash_cd]).clamp(0.0, 1.0)
    rectfill(64, 7, 28, 4, 1)
    rectfill(64, 7, (28 * cd_ratio).to_i, 4, cd_ratio >= 1.0 ? 11 : 12)
    rect(64, 7, 28, 4, 7, 1, 0.6)

    # Stage & Gems & Timer
    st_lbl = @boss_rush ? "RUSH #{@stage}/3" : "ST#{@stage}"
    print_text(st_lbl, 98, 5, 7, 8, 1.0, :left, 0)
    unless @boss_rush
      print_text("GEM:#{@gems_collected}/3", 132, 5, 10, 8, 1.0, :left, 0)
    end
    print_text(fmt_time(@total_frames), SCREEN_W - 6, 5, 7, 8, 1.0, :right, 0)

    # Boss HP Bar (top center below HUD, never obscures floor/feet)
    if @boss_active && @boss && @boss[:hp] > 0
      spec = BOSS_SPECS[@boss[:id]]
      bname = tr(spec[:name_en], spec[:name_ja])
      bw = 180
      bx = (SCREEN_W - bw) / 2
      by = 30
      rectfill(bx - 2, by - 10, bw + 4, 20, 0, 0.68)
      print_text(bname, SCREEN_W / 2, by - 9, @boss[:phase] == 2 ? 8 : 10, 8, 1.0, :center, 0)
      rectfill(bx, by + 1, bw, 6, 1)
      fill_w = (bw * @boss[:hp].to_f / @boss[:max_hp]).to_i
      bar_col = @boss[:phase] == 2 ? 8 : 9
      rectfill(bx, by + 1, fill_w, 6, bar_col)
      rectfill(bx, by + 1, fill_w, 2, 10, 0.7)
      rect(bx, by + 1, bw, 6, 7)
    elsif @banner_timer > 0
      # Stage intro banner + gamepad control hint
      info = STAGE_INFO[@stage]
      al = @banner_timer < 24 ? @banner_timer / 24.0 : 1.0
      rectfill(36, 30, SCREEN_W - 72, 26, 0, 0.72 * al)
      rect(36, 30, SCREEN_W - 72, 26, 12, 1, al)
      print_text(tr(info[:name_en], info[:name_ja]), SCREEN_W / 2, 34, 10, 8, al, :center, 0)
      hint = "[#{btn_label_1}] JUMP  [#{btn_label_2}] SLASH  [DN+#{btn_label_2}] SHELL"
      print_text(hint, SCREEN_W / 2, 45, 7, 8, al, :center, 0)
    end
  end
end

C_BLUE = 12

# ============================================================
# Pause Scene (Wrapper Scene)
# ============================================================
class PauseScene
  def initialize(prev_scene)
    @prev = prev_scene
    @idx = 0
    @vol_idx = 2
  end

  def update
    if btnp(:up)
      @idx = (@idx - 1) % 4
      sfx(:menu_move)
    elsif btnp(:down)
      @idx = (@idx + 1) % 4
      sfx(:menu_move)
    elsif btnp(:esc) || btnp(:key_p)
      sfx(:menu_ok)
      run @prev, reset_state: false
    elsif @idx == 2 && (btnp(:left) || btnp(:right))
      step = btnp(:right) ? 0.2 : -0.2
      v = (master_vol + step).clamp(0.0, 1.0)
      master_vol(v)
      sfx(:menu_move)
    elsif btnp(1) || btnp(:enter)
      sfx(:menu_ok)
      case @idx
      when 0
        run @prev, reset_state: false
      when 1
        run GameScene.new(@prev.stage, { boss_rush: @prev.boss_rush, boss: @prev.boss_rush })
      when 2
        v = master_vol > 0.05 ? 0.0 : 1.0
        master_vol(v)
      when 3
        stop_music
        run TitleScene.new
      end
    end
  end

  def draw
    @prev.draw
    camera(0, 0)
    rectfill(0, 0, SCREEN_W, SCREEN_H, 0, 0.55)
    bx = 84
    by = 44
    bw = 152
    bh = 92
    rectfill(bx, by, bw, bh, 1)
    rect(bx, by, bw, bh, 7, 2)
    print_text(tr("PAUSED", "ポーズ"), SCREEN_W / 2, by + 10, 10, 8, 1.0, :center, 0)

    vol_pct = (master_vol * 100).round
    items = [
      tr("RESUME", "ゲームに戻る"),
      tr("RETRY STAGE", "ステージやり直し"),
      tr("VOLUME: #{vol_pct}%", "オンリョウ: #{vol_pct}%"),
      tr("TITLE SCREEN", "タイトルへ戻る")
    ]
    items.each_with_index do |label, i|
      y = by + 28 + i * 14
      col = i == @idx ? 10 : 7
      prefix = i == @idx ? "> " : "  "
      print_text(prefix + label, bx + 14, y, col, 8, 1.0, :left, 0)
    end
  end
end

# ============================================================
# Title Scene (Story, Boss Rush Unlock, EN/JA Toggle, Records)
# ============================================================
class TitleScene
  def initialize
    @tick = 0
    @idx = 0
    @rush_unlocked = save_get(:cleared, false) || $cfg[:mode] == :rush
    music(:bgm_title, true, 0.72)
  end

  def update
    @tick += 1
    max_items = @rush_unlocked ? 3 : 2
    if btnp(:up)
      @idx = (@idx - 1) % max_items
      sfx(:menu_move)
    elsif btnp(:down)
      @idx = (@idx + 1) % max_items
      sfx(:menu_move)
    elsif btnp(1) || btnp(:enter)
      sfx(:menu_ok)
      if @idx == 0
        run GameScene.new($cfg[:stage], { boss: $cfg[:boss], boss_rush: false })
      elsif @rush_unlocked && @idx == 1
        run GameScene.new(1, { boss: true, boss_rush: true })
      else
        $lang = $lang == :en ? :ja : :en
      end
    end
  end

  def draw
    cls(0)
    bg(:sky, dim: 0.45, tint: "#2E4082", fit: :cover)
    bg(:mountain, dim: 0.35, scroll_x: @tick * 0.25, mirror_x: true, fit: :height)

    # Big glowing moon
    blend(:add)
    circfill(160, 44, 34, 10, 0.20)
    blend(:normal)
    circfill(160, 44, 22, 7)
    circfill(168, 39, 18, 1)

    # Hero & Shell preview sprites
    bob = (sin(@tick * 0.08) * 3).to_i
    spr_ex(:hero_idle, 118, 52 + bob, 0.0, 1.5, 1.5, false, false, 1)
    spr_ex(:hero_shell, 184, 54 - bob, (@tick * 4) % 360, 1.35, 1.35, false, false, 1)

    # Title Banner
    print_text("RABBIT & SHELL", SCREEN_W / 2, 16, 10, 16, 1.0, :center, 0)
    print_text(tr("RUINS OF THE MOON & SHELL", "ツキトコウラノイセキ"), SCREEN_W / 2, 36, 12, 8, 1.0, :center, 0)

    # Menu Box
    rectfill(76, 84, 168, 54, 0, 0.72)
    rect(76, 84, 168, 54, 12)

    items = [tr("START STORY", "ストーリー開始")]
    items << tr("BOSS RUSH", "ボスラッシュ") if @rush_unlocked
    items << ($lang == :en ? "LANG: ENGLISH" : "ゲンゴ: ニホンゴ")

    items.each_with_index do |lbl, i|
      y = 92 + i * 14
      sel = i == @idx
      col = sel ? ((@tick % 40) < 30 ? 10 : 7) : 6
      print_text((sel ? "> " : "  ") + lbl, 96, y, col, 8, 1.0, :left, 0)
    end

    # Best Record
    best_f = save_get(:best_frames, nil)
    if best_f
      rk = save_get(:best_rank, "C")
      gm = save_get(:best_gems, 0)
      print_text("BEST #{fmt_time(best_f)} RANK:#{rk} GEM:#{gm}/9", SCREEN_W / 2, 145, 7, 8, 1.0, :center, 0)
    end

    # Gamepad-first control guide
    guide = "[#{btn_label_1}] JUMP/OK  [#{btn_label_2}] SLASH  [DN+#{btn_label_2}] SHELL"
    print_text(guide, SCREEN_W / 2, 164, 12, 8, 1.0, :center, 0)
  end
end

# ============================================================
# Result Scene (Clear Rank, Time, Deaths, Moon Gems)
# ============================================================
class ResultScene
  def initialize(total_frames, deaths, gems, boss_rush)
    @frames = total_frames
    @deaths = deaths
    @gems = gems
    @boss_rush = boss_rush
    @rank = calc_rank(total_frames, deaths, gems, 9)
    @tick = 0
  end

  def update
    @tick += 1
    if @tick > 30 && (btnp(1) || btnp(:enter))
      sfx(:menu_ok)
      run TitleScene.new
    end
  end

  def draw
    cls(0)
    bg(:space, dim: 0.4, scroll_x: @tick * 0.2, loop_x: true, fit: :cover)
    rectfill(44, 18, SCREEN_W - 88, 144, 1, 0.88)
    rect(44, 18, SCREEN_W - 88, 144, 10, 2)

    title = @boss_rush ? tr("BOSS RUSH CLEAR!", "ボスラッシュ制覇!") : tr("MISSION COMPLETE!", "オールクリア!")
    print_text(title, SCREEN_W / 2, 28, 10, 8, 1.0, :center, 0)

    print_text(tr("CLEAR TIME: ", "クリアタイム: ") + fmt_time(@frames), 64, 52, 7, 8, 1.0, :left, 0)
    print_text(tr("DEATHS:     ", "デススウ:     ") + @deaths.to_s, 64, 66, 7, 8, 1.0, :left, 0)
    unless @boss_rush
      print_text(tr("MOON GEMS:  ", "ムーンジェム: ") + "#{@gems} / 9", 64, 80, 10, 8, 1.0, :left, 0)
    end

    rcol = @rank == "S" ? 10 : (@rank == "A" ? 11 : 12)
    print_text("RANK  #{@rank}", SCREEN_W / 2, 104, rcol, 16, 1.0, :center, 0)

    if !@boss_rush
      print_text(tr("BOSS RUSH UNLOCKED!", "ボスラッシュ解放!"), SCREEN_W / 2, 128, 14, 8, 1.0, :center, 0)
    end

    col = (@tick % 40) < 30 ? 7 : 6
    print_text("[#{btn_label_1}] " + tr("TITLE SCREEN", "タイトルへ"), SCREEN_W / 2, 146, col, 8, 1.0, :center, 0)
  end
end

# ============================================================
# Phase 1 Invariants & Balance Verification Hooks
# ============================================================
def uk_verify_once(scene)
  # 1. Verify Boss attack telegraphs are always readable (>= 24F)
  BOSS_SPECS.each do |bid, spec|
    spec[:attacks].each do |atk, info|
      raise "Boss #{bid} #{atk} telegraph too short: #{info[:telegraph]}" if info[:telegraph] < 24
    end
  end

  # 2. Verify physical jump height exceeds 3 tiles (48px)
  apex_h = (PHYS[:jump_vy] * PHYS[:jump_vy]) / (2.0 * PHYS[:grav_rise])
  raise "Jump apex too low: #{apex_h}" if apex_h < 48.0

  # 3. BFS Reachability & Integrity Solver for all 3 Stages
  ts = tile_sets
  [1, 2, 3].each do |st|
    mname = STAGE_INFO[st][:map]
    map_use(mname)
    map_reset(mname)
    sz = map_size(mname)
    w = sz[0]
    h = sz[1]
    raise "Stage #{st} map too small: #{w}x#{h}" if w < 40 || h < 10

    objs = map_objects(nil, mname)
    spawns = objs.select { |o| o[:type] == :spawn }
    cps    = objs.select { |o| o[:type] == :checkpoint }
    gems   = objs.select { |o| o[:type] == :gem }
    gates  = objs.select { |o| o[:type] == :boss_gate }
    bosses = objs.select { |o| o[:type] == :boss }

    raise "Stage #{st} missing :spawn" if spawns.empty?
    raise "Stage #{st} missing :checkpoint" if cps.empty?
    raise "Stage #{st} needs 3 :gem, got #{gems.size}" if gems.size != 3
    raise "Stage #{st} missing :boss_gate" if gates.empty?
    raise "Stage #{st} missing :boss" if bosses.empty?

    # Check no object overlaps a solid tile
    objs.each do |o|
      tx = (o[:x] / TILE).to_i
      ty = (o[:y] / TILE).to_i
      tid = mget(tx, ty)
      if tid && ts[:solid].include?(tid)
        raise "Stage #{st} object :#{o[:type]} at (#{tx},#{ty}) inside solid tile"
      end
    end

    # Collect crystal & crumble positions as traversable footholds
    footholds = {}
    objs.each do |o|
      if o[:type] == :crystal || o[:type] == :crumble
        footholds["#{(o[:x] / TILE).to_i},#{(o[:y] / TILE).to_i}"] = true
      end
    end

    solid_fn = lambda do |tx, ty|
      return true if tx < 0 || tx >= w
      return false if ty < 0 || ty >= h
      tid = mget(tx, ty)
      return false unless tid
      return false if tid == ts[:crack] # Cracked blocks are breakable by Shell Drop
      ts[:solid].include?(tid)
    end

    standable_fn = lambda do |tx, ty|
      return false if tx < 0 || tx >= w || ty < 0 || ty >= h
      return false if solid_fn.call(tx, ty)
      return false if mget(tx, ty) == ts[:spike]
      below = mget(tx, ty + 1)
      return true if ty + 1 < h && (solid_fn.call(tx, ty + 1) || below == ts[:plat] || below == ts[:crack])
      return true if footholds.key?("#{tx},#{ty}") || footholds.key?("#{tx},#{ty + 1}")
      false
    end

    # BFS from spawn across standable/reachable cells (models jump + wall-kick + crystal bounce)
    sx = (spawns[0][:x] / TILE).to_i
    sy = (spawns[0][:y] / TILE).to_i
    visited = {}
    queue = [[sx, sy]]
    visited["#{sx},#{sy}"] = true

    while !queue.empty?
      cur = queue.shift
      cx = cur[0]
      cy = cur[1]

      # Explore reachable neighbors within jump/fall/wall-kick envelope
      (-4..4).each do |dx|
        (-4..5).each do |dy|
          next if dx == 0 && dy == 0
          nx = cx + dx
          ny = cy + dy
          next if nx < 0 || nx >= w || ny < 0 || ny >= h
          key = "#{nx},#{ny}"
          next if visited.key?(key)
          next if solid_fn.call(nx, ny) || mget(nx, ny) == ts[:spike]

          # Can reach if target is standable OR adjacent to a wall (wall-kick climb) OR crystal bounce
          has_wall = solid_fn.call(nx - 1, ny) || solid_fn.call(nx + 1, ny)
          if standable_fn.call(nx, ny) || (has_wall && dx.abs <= 3 && dy >= -3)
            # Ensure no full solid barrier blocking simple horizontal step
            visited[key] = true
            queue << [nx, ny]
          end
        end
      end
    end

    # Assert every checkpoint and boss_gate is reachable
    cps.each do |cp|
      ctx = (cp[:x] / TILE).to_i
      cty = (cp[:y] / TILE).to_i
      raise "Stage #{st} checkpoint (#{ctx},#{cty}) unreachable!" unless visited.key?("#{ctx},#{cty}")
    end
    gtx = (gates[0][:x] / TILE).to_i
    gty = (gates[0][:y] / TILE).to_i
    gate_ok = visited.key?("#{gtx},#{gty}") || visited.key?("#{gtx - 1},#{gty}") || visited.key?("#{gtx - 1},#{gty + 1}")
    raise "Stage #{st} boss_gate (#{gtx},#{gty}) unreachable!" unless gate_ok
  end

  # Restore current scene's map if in GameScene
  if scene.is_a?(GameScene)
    map_use(STAGE_INFO[scene.stage][:map])
  end
  true
end

def uk_verify(scene)
  if scene.is_a?(GameScene)
    raise "Invalid HP: #{scene.hp}" if scene.hp < 0 || scene.hp > scene.max_hp
    raise "NaN player pos" if scene.px.nan? || scene.py.nan?
    if scene.boss && scene.boss[:hp] < 0
      raise "Negative boss HP: #{scene.boss[:hp]}"
    end
  end
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  {
    stage: scene.stage,
    hp: scene.hp,
    boss_hp: scene.boss ? scene.boss[:hp] : -1,
    boss_clear: scene.boss_cleared ? 1 : 0,
    deaths: scene.deaths,
    parries: scene.parry_count,
    shell_drops: scene.shell_drop_count,
    gems: scene.gems_collected,
    damage_dealt: scene.damage_dealt,
    damage_taken: scene.damage_taken,
    elapsed_frames: scene.frame
  }
end

# ============================================================
# Entry Point
# ============================================================
if $cfg[:scene] == :play || $cfg[:boss] || $cfg[:mode] == :rush
  run GameScene.new($cfg[:stage], { boss: $cfg[:boss], boss_rush: $cfg[:mode] == :rush })
elsif $cfg[:scene] == :result
  run ResultScene.new(12450, 1, 8, false)
else
  run TitleScene.new
end

__END__

# ============================================================
# CUSTOM PALETTES (1..7)
# ============================================================
@PALETTE 1
0: #100E1E
1: #1E2448
2: #901438
3: #0C6B42
5: #5A6484
6: #D0D8E8
7: #FFF8F0
8: #F02850
9: #FF9C20
A: #FFF068
B: #22D068
C: #40D0FF
D: #8894B8
E: #FF88B8
F: #FFD4B0

@PALETTE 2
0: #0C0E18
1: #161C34
2: #881030
3: #1E7454
4: #6A4434
5: #3E4A68
6: #7E92B4
7: #DCE8F8
8: #FF2058
9: #FF9818
A: #FFE838
B: #4AD880
C: #38C8FF
D: #584888
E: #FF66C4
F: #A8F0FF

@PALETTE 3
0: #100C18
1: #201838
2: #881838
3: #147840
5: #484C64
6: #9CA6BE
7: #FFF4EC
8: #FF2848
9: #FF9018
A: #FFE830
B: #38E868
C: #30B8FF
D: #7858B8
E: #FF68B8
F: #FFC8A0

@PALETTE 4
0: #101018
1: #1C2030
2: #802018
3: #1A6840
4: #644838
5: #4A4E5E
6: #8A92A4
7: #E8ECF4
8: #FF3020
9: #FF9010
A: #FFF050
B: #48C868
C: #48A8E0

@PALETTE 5
0: #0C0E20
1: #182048
2: #681868
5: #384880
6: #98F4FF
7: #FFFFFF
8: #FF2868
9: #FF9830
A: #FFEE30
C: #2898FF
D: #5858B8
E: #FF58C8
F: #FFC0F0

@PALETTE 6
0: #0C0E16
1: #181C2E
2: #781838
5: #464C64
6: #929CB8
7: #F0F6FF
8: #FF1848
9: #E89018
A: #FFE840
B: #50FFB8
C: #20C8FF
D: #687094

@PALETTE 7
0: #140810
1: #2C1020
2: #981030
5: #642038
6: #D04860
7: #FFF4F8
8: #FF1030
9: #FF8010
A: #FFF870
B: #FFA820
C: #FF3050
D: #903050

# ============================================================
# HERO SPRITES (Pal 1)
# ============================================================
@SPRITE :hero_idle 16x16 pal:1
....00...00.....
...0770.0770....
...07E0.07E0....
...0760.0760....
...077777770....
..07777777770...
..07707770770...
..06777777760...
..08888888880...
.082803BB0820...
..0003BABA00....
....03BB3070....
....0677760.....
....060.060.....
....010.010.....
....00...00.....

@SPRITE :hero_run 16x16 pal:1
....00...00.....
...0770.0770....
...07E0.07E0....
....07777770....
...0777777770...
...0770777070...
...0677777760...
..0888888880....
.088203BB00.....
.000.03BABA0....
.....03BB3070...
....06777600....
...060...060....
..010.....010...
..00.......00...
................
---
.....00...00....
....0770.0770...
....07E0.07E0...
....07777770....
...0777777770...
...0770777070...
...0677777760...
..0888888880....
.08203BB080.....
..0003BABA0.....
....03BB3070....
.....067760.....
.....06060......
.....01010......
.....00.00......
................

@SPRITE :hero_jump 16x16 pal:1
....00..00......
...07700770.....
...07E007E0.....
...07777770.....
..0777777770....
..0770777070....
..0677777760....
.08888888880....
082003BB0070....
00..03BABA0.....
....03BB30......
...0677760......
..060..060......
..010...010.....
..00.....00.....
................

@SPRITE :hero_wall 16x16 pal:1
.....00..00.....
....07700770....
....07E007E0....
....07777770....
...0777777770...
...0707770770...
...0677777760...
...088888880....
..08203BB070....
..00.03BABA0....
.....03BB30.....
....0677760.....
....060.060.....
....010.010.....
....00...00.....
................

@SPRITE :hero_shell 16x16 pal:1
................
....00000000....
..003BBBBBB300..
.03BBAAABBBBB30.
.03BA77ABBBBB30.
03BBAAAB3BBBB330
03BBBB333BBBB330
033BB33A33BB3330
033333AAA3333330
0666666666666660
.0999A999A99990.
.00666666666600.
...0000000000...
................
................
................

@SPRITE :fx_slash 16x16 pal:1
.......777......
.....77AAA7.....
....7AA99AA7....
...7A9....AA7...
..7A9......AA7..
..7A.......AAA7.
..7........AAA7.
............AA7.
............AA7.
............AA7.
...........AAA7.
..........AAA7..
.........AAA7...
.......7AAA7....
......7777......
................

# ============================================================
# STAGE TILES & GIMMICKS (Pal 2)
# ============================================================
@SPRITE :tile_stone 16x16 pal:2
1111111111111111
1666666116666661
1655555116555551
1555555115555551
1555555115555551
1555551115555511
1111111111111111
1666116666666116
1555116555555115
1555115555555115
1555115555555115
1551115555551115
1111111111111111
1666666116666661
1555555115555551
1111111111111111

@SPRITE :tile_moss 16x16 pal:2
3BBBB3BBBB3BBBB3
33BB333BB333BB33
1333113331133311
1666666116666661
1655555116555551
1555555115555551
1555551115555511
1111111111111111
1666116666666116
1555116555555115
1555115555555115
1551115555551115
1111111111111111
1666666116666661
1555555115555551
1111111111111111

@SPRITE :tile_crack 16x16 pal:2
1111111111111111
1666660666666661
1655505555555551
1555055550555551
1550555505555551
1555055055550551
1555500555505551
1666605555055551
1555055500555551
1550555055555551
1555550555055551
1555505555505551
1555055555550551
1666666666666661
1555555555555551
1111111111111111

@SPRITE :tile_spike 16x16 pal:2
................
................
................
................
...0........0...
..070......070..
..080......080..
.07880....07880.
.08820....08820.
.08820....08820.
0788220..0788220
0888220..0888220
0882220..0882220
0222220000222220
0111111111111110
1111111111111111

@SPRITE :tile_plat 16x16 pal:2
7777777777777777
6666666666666666
5551555555515555
1111111111111111
..151......151..
..111......111..
................
................
................
................
................
................
................
................
................
................

@SPRITE :tile_crumble 16x16 pal:2
0000000000000000
0999909999099990
0444044440444440
0440444444044440
0000000000000000
.040........040.
..0..........0..
................
................
................
................
................
................
................
................
................

@SPRITE :tile_crystal_wall 16x16 pal:2
1111111111111111
1DDDDDD11DDDDDD1
1D5555511D555551
155CC55115555551
155C755115555551
15555511155CC511
1111111111111111
1DDD11DDDDDDD11D
155511D555555115
155511555EE55115
155511555E755115
1551115555551115
1111111111111111
1DDDDDD11DDDDDD1
1555555115555551
1111111111111111

@SPRITE :tile_crystal_top 16x16 pal:2
CCFFCCFFCCFFCCFF
1CCCC11CCCC11CC1
1DDDDDD11DDDDDD1
1D5555511D555551
1555555115555551
1555551115555511
1111111111111111
1DDD11DDDDDDD11D
155511D555555115
1555115555555115
1555115555555115
1551115555551115
1111111111111111
1DDDDDD11DDDDDD1
1555555115555551
1111111111111111

@SPRITE :tile_cyber_wall 16x16 pal:2
1111111111111111
1666666666666661
1611111111111161
1615555555555161
1615CCCCCCCC5161
1615C111111C5161
1615C155551C5161
1615C15EE51C5161
1615C15EE51C5161
1615C155551C5161
1615C111111C5161
1615CCCCCCCC5161
1615555555555161
1611111111111161
1666666666666661
1111111111111111

@SPRITE :tile_cyber_top 16x16 pal:2
CCCCCCCCCCCCCCCC
7777777777777777
1666666666666661
1611111111111161
1615555555555161
1615558888555161
1615555555555161
1611111111111161
1666666666666661
1555555555555551
1555555555555551
1555555555555551
1555555555555551
1555555555555551
1666666666666661
1111111111111111

@SPRITE :tile_gate 16x16 pal:2
1161188888811611
1161182222811611
1161182222811611
1161188888811611
1161111881111611
1161111881111611
1161188888811611
1161182222811611
1161182222811611
1161188888811611
1161111881111611
1161111881111611
1161188888811611
1161182222811611
1161182222811611
1161188888811611

@SPRITE :crystal 16x16 pal:2
.......00.......
......07C0......
.....07FFC0.....
....07FFCCC0....
...07FFCCCCC0...
..07FFCCCCCCC0..
..07FCCCCCCCC0..
..0CCCCCCCCCC0..
..0CCDDDDDDCC0..
...0CDDDDDDC0...
....0CDDDDC0....
.....0CDDC0.....
......0CC0......
.......00.......
................
................

@SPRITE :checkpoint 16x16 pal:2
......0000......
.....067760.....
....06555560....
....05566550....
....05655650....
....05566550....
....05555550....
....06555560....
....05555550....
....05555550....
...0655555560...
...0555555550...
..066666666660..
..055555555550..
.01111111111110.
.00000000000000.

@SPRITE :checkpoint_lit 16x16 pal:2
......0000......
.....0CFFC0.....
....0CF77FC0....
....0C7CC7C0....
....0CF77FC0....
....0C7CC7C0....
....06CCCC60....
....065CC560....
....055CC550....
....055CC550....
...0655CC5560...
...0555CC5550...
..06666CC66660..
..055555555550..
.01111111111110.
.00000000000000.

@SPRITE :moon_gem 16x16 pal:2
................
......0000......
....007AAA00....
...07AA99AA00...
..07AA9...00....
..07A9..........
..0AA9..........
..0AA9..........
..0AA9..........
..0AA99...00....
...09AAA9AA00...
....009AAA00....
......0000......
................
................
................

# ============================================================
# ENEMY SPRITES (Pal 3)
# ============================================================
@SPRITE :enemy_slime 16x16 pal:3
................
................
................
.....000000.....
...00BBBBBB00...
..0BB77BBBBBB0..
..0B77BBBBBB30..
.0BBBBBBBBBBB30.
.0BBB0BBBB0BB30.
.0BBB0BBBB0BB30.
.0BBBBBBBBBBB30.
.033BBBBBBBB330.
..033333333330..
...0000000000...
................
................
---
................
................
................
................
....00000000....
..00BBBBBBBB00..
.0BB77BBBBBBBB0.
.0B77BBBBBBBB30.
0BBBBBBBBBBBBB30
0BBBB0BBBB0BBB30
0BBBB0BBBB0BBB30
033BBBBBBBBBB330
.03333333333330.
..000000000000..
................
................

@SPRITE :enemy_shield 16x16 pal:3
.....000000.....
....08888880....
...0877888820...
...0666666660...
..060066006660..
..066666666660..
.077088888200...
.07608888820....
.07608888820....
.07606666650....
.07608822820....
.06506600650....
.06506500550....
..0005500550....
.....00..00.....
................
---
.....000000.....
....08888880....
...0877888820...
...0666666660...
..060066006660..
..066666666660..
.077088888200...
.07608888820....
.07608888820....
.07606666650....
.07608822820....
.0650066650.....
.0650065550.....
..00..05050.....
......00.00.....
................

@SPRITE :enemy_turret 16x16 pal:3
................
.....000000.....
....06777660....
...0666666550...
0000555555550...
088855A88A550...
0878558778550...
088855A88A550...
0000555555550...
...0666666550...
..066555555560..
..055555555550..
.06666666666660.
.05555555555550.
.01111111111110.
.00000000000000.
---
................
.....000000.....
....06777660....
...0666666550...
0000555555550...
0AAA558AA8550...
0A7A55A77A550...
0AAA558AA8550...
0000555555550...
...0666666550...
..066555555560..
..055555555550..
.06666666666660.
.05555555555550.
.01111111111110.
.00000000000000.

@SPRITE :enemy_bat 16x16 pal:3
................
.00..........00.
0DD0..0..0..0DD0
0D1D00D00D00D1D0
0D11DDDDDDDD11D0
.011DD8DD8DD110.
..01DDDDDDDD10..
...0DDDDDDDD0...
....00D77D00....
......0DD0......
.......00.......
................
................
................
................
................
---
................
................
......0..0......
.....0D00D0.....
....0DDDDDD0....
...0DD8DD8DD0...
..0DDDDDDDDDD0..
.0D1DDDDDDDD1D0.
0D11D0D77D0D11D0
0DD0..0DD0..0DD0
.00....00....00.
................
................
................
................
................

@SPRITE :enemy_mage 16x16 pal:3
......0000......
.....0DDDD0.....
....0D7CCDD0....
...0DDDDDDDD0...
..001111111100..
....01A11A10....
....01111110....
...0DDDDDDDD0...
..0DDC77CCDDD0..
..0DDCCCCDDDD0..
..0DD111111DD0..
...0D1DDDD1D0...
...0D1DDDD1D0...
....0DDDDDD0....
.....00..00.....
................
---
......0000......
.....0DDDD0.....
....0DCC7DD0....
...0DDDDDDDD0...
..001111111100..
....01C11C10....
....01111110....
...0DDDDDDDD0...
..0DDCC77CDDD0..
..0DDCCCCDDDD0..
..0DD111111DD0..
...0D1DDDD1D0...
....0DDDDDD0....
.....0D..D0.....
.....00..00.....
................

# ============================================================
# 32x32 BOSS SPRITES (Pal 4, 5, 6/7)
# ============================================================
@SPRITE :boss_golem 32x32 pal:4
..........000000000000..........
........003BBBBBBBBBB300........
.......03BB6666666666BB30.......
......06666667777666666660......
.....0665555555555555555660.....
.....0655111111111111115560.....
....065511888811118888115560....
....0655118A7811118A78115560....
....065511888811118888115560....
....065551111111111111155560....
...00665555555555555555556600...
..0666666666666666666666666660..
.066555566555599995555665555660.
.0655555655559AAAA9555655555560.
0655555565559AA77AA9556555555560
0655555565559AA77AA9556555555560
06555555655559AAAA95556555555560
06555555655555999955556555555560
06555555665555555555566555555560
06665556066555555555660655556660
.0666660.0666666666660.06666660.
.0555550.0655555555560.05555550.
..00000..0655555555560..000000..
.........0655500055560..........
........0665550.0555660.........
........0655550.0555560.........
........0655550.0555560.........
.......06655550.05555660........
.......05555550.05555550........
.......01111110.01111110........
.......00000000.00000000........
................................
---
................................
..........000000000000..........
........003BBBBBBBBBB300........
.......03BB6666666666BB30.......
......06666667777666666660......
.....0665555555555555555660.....
.....0655111111111111115560.....
....065511888811118888115560....
....06551187A8111187A8115560....
....065511888811118888115560....
....065551111111111111155560....
...00665555555555555555556600...
..0666666666666666666666666660..
.066555566555999999555665555660.
.065555565559AAAAAA955655555560.
0655555565559A7777A9556555555560
0655555565559A7777A9556555555560
0655555565559AAAAAA9556555555560
06555555655559999995556555555560
06555555665555555555566555555560
06665556066555555555660655556660
.0666660.0666666666660.06666660.
.0555550.0655555555560.05555550.
..00000..0655555555560..000000..
.........0655500055560..........
........0665550.0555660.........
........0655550.0555560.........
.......06655550.05555660........
.......05555550.05555550........
.......01111110.01111110........
.......00000000.00000000........
................................

@SPRITE :boss_wyvern 32x32 pal:5
..000......................000..
.0EFF00..................00FFE0.
0EEFFCC00..............00CCFFEE0
0EEFFCCCC00..........00CCCCFFEE0
0EEEFFCCCCC00..0000..00CCCCCFFE0
.0EEEFFCCCCCC00677600CCCCCCFFE0.
.02EEEFFCCCCC06CCCC60CCCCCFFE20.
..02EEEFFCCCC0C6776C0CCCCFFE20..
...022EEFFCCC0CA00AC0CCCFFE220..
....022EEFFCC0CCCCCC0CCFFE220...
.....0222EFFC06CCCC60CFFE220....
......00222EC0CCCCCC0CE2200.....
........00000C677776C0000.......
..........00CCC6776CCC00........
.........0CCCC677776CCCC0.......
........0CCCCC677776CCCCC0......
........0CCCCCD6776DCCCCC0......
.........0CCCDDDDDDDDCCC0.......
..........0CCDDDDDDDDCC0........
...........0CDDDDDDDDC0.........
............0CDDDDDDC0..........
.............0CDDDDC0...........
............06CDDDDC60..........
...........0660CDDC0660.........
..........0760.0CC0.0670........
..........000...0C0..000........
.................0C0............
..................0C0...........
...................060..........
....................00..........
................................
................................
---
................................
................................
................................
.............000000.............
............06777760............
...........06CCCCCC60...........
...........0C677776C0...........
...........0CA0000AC0...........
..00000....0CCCCCCCC0....00000..
.0EEFFCC00006CCCCCC60000CCFFEE0.
0EEEFFCCCCC0CCCCCCCC0CCCCCFFEEE0
02EEEFFCCCC0C677776C0CCCCFFEE20.
022EEEFFCCC0CC6776CC0CCCFFEE220.
.0222EEFFCC0CC6776CC0CCFFEE220..
..00222EFFC0CD6776DC0CFFE2200...
....00022200CDDDDDDC0022000.....
........0000CDDDDDDC0000........
...........0CDDDDDDC0...........
............0CDDDDC0............
.............0CDDC0.............
............06CDDC60............
...........0660CC0660...........
..........0760.0C0.0670.........
..........000..0C0..000.........
................0C0.............
.................0C0............
..................060...........
...................00...........
................................
................................
................................
................................

@SPRITE :boss_mecha 32x32 pal:6
....0000................0000....
...0CCCC0....000000....0CCCC0...
..0C777CC0..06677660..0CC777C0..
..0CC55CC0.0655555560.0CC55CC0..
...05555500651111115600555550...
...05555506518888881560555550...
..065555506518A77A815605555560..
..0655555065188888815605555560..
.066555550655111111556055555660.
.065555550066666666660055555560.
06555555666655555555666655555560
06555555655555CCCC55555655555560
0655555565555CBBBB55555655555560
065555556555CB7777BC555655555560
065555556555CB7777BC555655555560
0655555565555CBBBB55555655555560
.0665556655555CCCC5555566555660.
..0666600665555555555660066660..
..099990.06666666666660.099990..
..09AA90.06555599555560.09AA90..
...0990..065559AA955560..0990...
....00...06555599555560...00....
.........06555000055560.........
........0665550..0555660........
........0655550..0555560........
........0655550..0555560........
.......06655550..05555660.......
.......09955550..05555990.......
.......06666660..06666660.......
.......01111110..01111110.......
.......00000000..00000000.......
................................
---
...0000..................0000...
..0CCCC0.....000000.....0CCCC0..
.0C777CC0...06677660...0CC777C0.
.0CC55CC0..0655555560..0CC55CC0.
..0555550.065111111560.0555550..
..0555550065188888815600555550..
.0655555065187AA7815605555560...
.0655555065188888815605555560...
066555550655111111556055555660..
065555550066666666660055555560..
06555555666655555555666655555560
0655555565555CCCCCCC555655555560
065555556555CBBBBBBBC55655555560
065555556555CB77777BC55655555560
065555556555CB77777BC55655555560
065555556555CBBBBBBBC55655555560
.066555665555CCCCCCC55566555660.
..0666600665555555555660066660..
..09AA90.06666666666660.09AA90..
..099990.06555599555560.099990..
...0990..065559AA955560..0990...
....00...06555599555560...00....
.........06555000055560.........
........0665550..0555660........
........0655550..0555560........
.......06655550..05555660.......
.......09955550..05555990.......
.......06666660..06666660.......
.......01111110..01111110.......
.......00000000..00000000.......
................................
................................

# ============================================================
# STAGE 1: MOONLIT RUINS (66 x 12)
# ============================================================
@MAP :stage1
W = :tile_stone
T = :tile_moss
K = :tile_crack
S = :tile_spike
P = :tile_plat
G = :tile_gate
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W..............................................W.................W
W..............................................W.................W
W...........................W......PPP.........W.................W
W......................W....W..................W.................W
W......................W....W..................W.................W
W................PPP...W....W..PPP.............W.................W
W........TKT...........W..PPW..........TTT.....G.................W
W...PPP..W.W...........W....W.........TWWW.....G.................W
W........W.W...TTT.....W....W..TTT....WWWW.....G.................W
W........W.....WWW.....W....W..WWW....WWWW.....G.................W
TTTTTTTTTWWWTTTW.WTTTTTWSSSSWTTWWWTTTTWWWWTTTTTWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage1
spawn       32  160
slime      112  160
gem        160  144
shield     256  128
checkpoint 320  160
turret     512  128
gem        416   32
slime      560  160
shield     640   96
gem        576   32
boss_gate  736  160
boss       944  144

# ============================================================
# STAGE 2: CRYSTAL CAVERN (68 x 12)
# ============================================================
@MAP :stage2
W = :tile_crystal_wall
T = :tile_crystal_top
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W................................................W.................W
W................................................W.................W
W..............................W.................W.................W
W..............................W......PPP........W.................W
W.........................W....W.................W.................W
W.........................W....W.................W.................W
W..................PPP....W..PPW........TKT......G.................W
W......PPP................W....W........W.W......G.................W
W..............TTT........W....W..TTT...W.W......G.................W
W..............WWW........W....W..WWW...W........G.................W
TTTTTTTSSSSSSSSTWWTTTSSSSSWTTTTWTTWWWTTTWWTTTTTTTWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage2
spawn       32  160
crystal    160  128
crystal    208  128
gem        160   80
bat        256   80
crumble    336  144
crumble    384  128
checkpoint 448  160
mage       544  128
gem        448   32
crystal    608  128
bat        688   64
gem        656  144
boss_gate  768  160
boss       976   80

# ============================================================
# STAGE 3: ECLIPSE CITADEL (70 x 12)
# ============================================================
@MAP :stage3
W = :tile_cyber_wall
T = :tile_cyber_top
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W..................................................W.................W
W..................................................W.................W
W...............W..................................W.................W
W...............W.....................W............W.................W
W..........W....W.....................W............W.................W
W..........W....W..........PPP........W....PPP.....W.................W
W..........W..PPW.....................W....TKT.....G.................W
W....PPP...W....W....TTT..............W....W.W.....G.................W
W..........W....W....WWW..............W....W.W.....G.................W
W..........W....W....WWW..............W....W.......G.................W
TTTTTSSSSSSWTTTTWTTTTWWWTTTTSSSSSSSSSSWTTTTWWTTTTTTWWWWWWWWWWWWWWWWWWW

@OBJECTS :stage3
spawn       32  160
crystal    128  128
gem        208   32
shield     352  112
turret     400  160
checkpoint 432  160
crystal    496  128
crystal    544  112
crystal    592  128
gem        544   64
mage       656   96
gem        704  144
boss_gate  800  160
boss      1008  144

# ============================================================
# SOUND EFFECTS (@SFX)
# ============================================================
@SFX :jump
wave:pulse12 freq:280->620 dur:0.11 env:decay vol:0.55

@SFX :wall_jump
wave:pulse12 freq:360->780 dur:0.10 env:decay vol:0.55

@SFX :land
wave:noise freq:180->90 dur:0.06 env:decay vol:0.35

@SFX :slash
wave:noise freq:1200->320 dur:0.08 env:decay vol:0.50

@SFX :shell_drop
wave:saw freq:520->180 dur:0.14 env:drop vol:0.60

@SFX :shell_bounce
wave:square freq:260->780 dur:0.12 env:punch vol:0.65

@SFX :shell_dash
wave:pulse freq:220->520 dur:0.12 env:decay vol:0.55

@SFX :parry
wave:square freq:880->1760 dur:0.18 env:punch vol:0.70

@SFX :clang
wave:triangle freq:960->720 dur:0.09 env:decay vol:0.55

@SFX :crack
wave:noise freq:420->110 dur:0.14 env:decay vol:0.60

@SFX :hit_enemy
wave:square freq:220->110 dur:0.09 env:punch vol:0.60

@SFX :enemy_die
wave:noise freq:600->80 dur:0.20 env:decay vol:0.60

@SFX :player_hit
wave:saw freq:240->75 dur:0.22 env:drop vol:0.70

@SFX :checkpoint
wave=pulse speed=2 O5 c8 e8 g8 > c4

@SFX :gem
wave=pulse12 speed=2 O5 e8 g8 b8 > e4

@SFX :boss_warn
wave:saw freq:440->660 dur:0.18 env:vibrato vol:0.55

@SFX :boss_slam
wave:noise freq:160->50 dur:0.28 env:drop vol:0.75

@SFX :boss_laser
wave:saw freq:880->220 dur:0.26 env:decay vol:0.65

@SFX :boss_phase2
wave:saw freq:180->880 dur:0.42 env:vibrato vol:0.70

@SFX :boss_die
wave:noise freq:480->60 dur:0.34 env:decay vol:0.75

@SFX :menu_move
wave:pulse12 freq:520->640 dur:0.05 env:decay vol:0.40

@SFX :menu_ok
wave:square freq:440->880 dur:0.10 env:decay vol:0.50

@SFX :pause
wave:triangle freq:660->440 dur:0.09 env:decay vol:0.45

# ============================================================
# 4ch CHIPTUNE MUSIC (@MUSIC) — Exact 4-bar (16-beat) loops
# ============================================================
@MUSIC :bgm_title
ch0 wave=pulse12  vol=4 T120 L8 O5 e4 g8 b8 > d4 c8 < b8 a4 g8 e8 f#4. r8
ch1 wave=square   vol=3 T120 L8 O4 e4 b4 g4 b4 d4 a4 b4. r8
ch2 wave=triangle vol=5 T120 L4 O3 e b g b d a b e
ch3 wave=noise    vol=2 T120 L8 O4 c r c r c r c r c r c r c r c r

@MUSIC :bgm_stage1
ch0 wave=pulse12  vol=4 T140 L8 O5 e8 g8 b8 > c8 < b8 g8 e4 d8 f#8 a8 b8 a8 f#8 d4 e8 g8 b8 > d8 c8 < b8 a8 g8 f#4 g8 a8 b4 r4
ch1 wave=square   vol=3 T140 L8 O4 e4 b4 g4 b4 d4 a4 f#4 a4 e4 b4 g4 e4 d4 f#4 b4 r4
ch2 wave=triangle vol=5 T140 L4 O3 e b g b d a f# a e b g e d f# b e
ch3 wave=noise    vol=2 T140 L8 O4 c r c r c r c r c r c r c r c r c r c r c r c r c r c r c r c r

@MUSIC :bgm_stage3
ch0 wave=pulse12  vol=4 T152 L8 O5 a8 > c8 e8 f8 e8 c8 < a4 g8 b8 > d8 e8 d8 < b8 g4 f8 a8 > c8 d8 c8 < a8 f4 e8 g#8 b8 > d8 e4 r4
ch1 wave=square   vol=3 T152 L8 O4 a4 e4 c4 e4 g4 d4 b4 d4 f4 c4 a4 c4 e4 b4 g#4 r4
ch2 wave=triangle vol=5 T152 L4 O3 a e c e g d b d f c a c e b g# e
ch3 wave=noise    vol=2 T152 L8 O4 c c r c c r c r c c r c c r c r c c r c c r c r c c r c c r c r

@MUSIC :bgm_boss
ch0 wave=pulse12  vol=4 T160 L8 O5 d8 d8 f8 a8 g8 f8 e8 d8 c8 c8 e8 g8 f8 e8 d8 c8 < b-8 b-8 > d8 f8 e8 d8 c8 < b-8 a8 > c#8 e8 g8 a4 r4
ch1 wave=square   vol=3 T160 L8 O4 d4 a4 f4 a4 c4 g4 e4 g4 < b-4 > f4 d4 f4 < a4 > e4 c#4 r4
ch2 wave=triangle vol=5 T160 L8 O3 d r d r f r a r c r c r e r g r < b- r b- r > d r f r < a r a r > c# r e r
ch3 wave=noise    vol=2 T160 L8 O4 c r c c r c c r c r c c r c c r c r c c r c c r c r c c r c c r

@MUSIC :bgm_clear
ch0 wave=pulse12  vol=4 T144 L8 O5 c8 e8 g8 > c4 < g8 > c8 d8 e4. d8 c2
ch1 wave=square   vol=3 T144 L8 O4 c4 g4 e4 g4 c4 g4 e2
ch2 wave=triangle vol=5 T144 L4 O3 c g e g c g c2
ch3 wave=noise    vol=2 T144 L8 O4 c r c r c r c r c r c r c4 r4
