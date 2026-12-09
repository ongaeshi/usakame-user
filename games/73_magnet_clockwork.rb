config(
  title: "MAGNET CLOCKWORK",
  width: 320,
  height: 240,
  save_id: "magnet_clockwork",
  save_salt: "p6g73mcw"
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
  ts: 16,
  ox: 64,
  oy: 30,
  mw: 12,
  mh: 10,
  slide_step_frames: 2,
  hitstop_pulse: 3,
  hitstop_clear: 5,
  shake_pulse: 2.5,
  shake_clear: 4.0,
  bot_think_min: 12,
  bot_think_max: 22,
  bot_miss_pct: 16,
  bfs_limit: 6000
}

$stages = [
  { map: :stage01, name: "1. FIRST POLARITY",   par: 4,  min_par: 3 },
  { map: :stage02, name: "2. IRON BRIDGE",      par: 5,  min_par: 4 },
  { map: :stage03, name: "3. OPPOSITE FORCES",  par: 5,  min_par: 3 },
  { map: :stage04, name: "4. BRASS GATE",       par: 7,  min_par: 5 },
  { map: :stage05, name: "5. DOUBLE BRIDGE",    par: 8,  min_par: 5 },
  { map: :stage06, name: "6. TWIN AUTOMATA",    par: 7,  min_par: 5 },
  { map: :stage07, name: "7. GATEKEEPER",       par: 9,  min_par: 6 },
  { map: :stage08, name: "8. CLOCKWORK CROSS",  par: 10, min_par: 6 },
  { map: :stage09, name: "9. POLARITY DANCE",   par: 11, min_par: 7 },
  { map: :stage10, name: "10. GRAND CHRONO",    par: 14, min_par: 8 }
]

# --- Global Runtime State (for uk_verify / check_balance) ---
$scene = :title
$frame = 0
$score = 0
$best_score = save_get("best_score", 0).to_i
$stages_cleared = 0
$total_moves = 0
$total_pulses = 0
$total_undos = 0
$survived_frames = 0
$current_stage = 1
$px = 1
$py = 1
$game_inst = nil

# --- Shared Simulation Engine (used by both Gameplay and BFS Solver) ---
def pack_pos(x, y)
  (y << 4) | x
end

def unpack_x(p)
  p & 15
end

def unpack_y(p)
  p >> 4
end

def load_stage_static(map_sym)
  map_use(map_sym)
  map_reset(map_sym)
  sz = map_size
  mw = sz[0]
  mh = sz[1]
  walls = {}
  pits = {}
  goals = []
  plates = []
  gates = {}
  crates = []
  autos = []
  sx = 1
  sy = 1

  mfind(:wall).each { |c| walls[pack_pos(c[0], c[1])] = true }
  mfind(:pit).each { |c| pits[pack_pos(c[0], c[1])] = true }
  mfind(:goal).each { |c| goals << pack_pos(c[0], c[1]) }
  mfind(:plate).each { |c| plates << pack_pos(c[0], c[1]) }
  mfind(:gate).each { |c| gates[pack_pos(c[0], c[1])] = true }
  mfind(:crate).each { |c| crates << pack_pos(c[0], c[1]) }
  mfind(:automaton).each { |c| autos << pack_pos(c[0], c[1]) }
  sp = mfind(:spawn)
  if sp.size > 0
    sx = sp[0][0]
    sy = sp[0][1]
  end

  crates.sort!
  autos.sort!
  goals.sort!
  plates.sort!

  {
    mw: mw,
    mh: mh,
    walls: walls,
    pits: pits,
    goals: goals,
    plates: plates,
    gates: gates,
    init_state: {
      px: sx,
      py: sy,
      crates: crates,
      autos: autos,
      bridges: []
    }
  }
end

def gate_open?(static, crates, autos)
  plates = static[:plates]
  return false if plates.empty?
  i = 0
  while i < plates.size
    pl = plates[i]
    unless crates.index(pl) || autos.index(pl)
      return false
    end
    i += 1
  end
  true
end

def tile_solid_for_player?(static, state, x, y)
  return true if x < 0 || y < 0 || x >= static[:mw] || y >= static[:mh]
  p = pack_pos(x, y)
  return true if static[:walls].has_key?(p)
  if static[:pits].has_key?(p) && !state[:bridges].index(p)
    return true
  end
  if static[:gates].has_key?(p) && !gate_open?(static, state[:crates], state[:autos])
    return true
  end
  return true if state[:crates].index(p)
  return true if state[:autos].index(p)
  false
end

def sim_move_dir(dir)
  return [0, -1] if dir == :up
  return [0, 1]  if dir == :down
  return [-1, 0] if dir == :left
  return [1, 0]  if dir == :right
  [0, 0]
end

def sim_step(static, state, action)
  px = state[:px]
  py = state[:py]
  crates = state[:crates]
  autos = state[:autos]
  bridges = state[:bridges]

  if action == :up || action == :down || action == :left || action == :right
    d = sim_move_dir(action)
    nx = px + d[0]
    ny = py + d[1]
    return nil if tile_solid_for_player?(static, state, nx, ny)
    return {
      px: nx,
      py: ny,
      crates: crates,
      autos: autos,
      bridges: bridges
    }
  end

  # Magnetic Pulse (:N or :S)
  # :N => crates pulled toward player (-dir), autos pushed away (+dir)
  # :S => crates pushed away (+dir), autos pulled toward player (-dir)
  is_n = (action == :N)
  nc = crates.dup
  na = autos.dup
  nb = bridges.dup

  # Build moving entities: { kind: :crate/:auto, idx: i, x: x, y: y, vx: vx, vy: vy, active: true }
  movers = []
  dirs = [[0, -1], [0, 1], [-1, 0], [1, 0]]
  di = 0
  while di < 4
    dx = dirs[di][0]
    dy = dirs[di][1]
    rx = px + dx
    ry = py + dy
    while rx >= 0 && ry >= 0 && rx < static[:mw] && ry < static[:mh]
      rp = pack_pos(rx, ry)
      break if static[:walls].has_key?(rp)
      if static[:gates].has_key?(rp) && !gate_open?(static, nc, na)
        break
      end
      ci = nc.index(rp)
      if ci
        vx = is_n ? -dx : dx
        vy = is_n ? -dy : dy
        movers << { kind: :crate, idx: ci, x: rx, y: ry, vx: vx, vy: vy, active: true }
      else
        ai = na.index(rp)
        if ai
          vx = is_n ? dx : -dx
          vy = is_n ? dy : -dy
          movers << { kind: :auto, idx: ai, x: rx, y: ry, vx: vx, vy: vy, active: true }
        end
      end
      rx += dx
      ry += dy
    end
    di += 1
  end

  return nil if movers.empty?

  changed = false
  step_limit = 12
  step = 0
  while step < step_limit
    any_moved = false
    open_now = gate_open?(static, nc, na)

    mi = 0
    while mi < movers.size
      m = movers[mi]
      if m[:active]
        nx = m[:x] + m[:vx]
        ny = m[:y] + m[:vy]
        if nx < 0 || ny < 0 || nx >= static[:mw] || ny >= static[:mh]
          m[:active] = false
        else
          np = pack_pos(nx, ny)
          blocked = false
          if static[:walls].has_key?(np)
            blocked = true
          elsif static[:gates].has_key?(np) && !open_now
            blocked = true
          elsif nx == px && ny == py
            blocked = true
          elsif nc.index(np) || na.index(np)
            blocked = true
          elsif static[:pits].has_key?(np) && !nb.index(np)
            if m[:kind] == :crate
              # Crate falls into pit -> becomes bridge!
              nc[m[:idx]] = -1
              nb << np
              m[:active] = false
              any_moved = true
              changed = true
            else
              # Automaton hovers / stops at pit edge
              blocked = true
            end
          end

          if m[:active] && !blocked
            m[:x] = nx
            m[:y] = ny
            if m[:kind] == :crate
              nc[m[:idx]] = np
            else
              na[m[:idx]] = np
            end
            any_moved = true
            changed = true
          elsif m[:active] && blocked
            m[:active] = false
          end
        end
      end
      mi += 1
    end

    break unless any_moved
    step += 1
  end

  return nil unless changed

  final_c = []
  i = 0
  while i < nc.size
    final_c << nc[i] if nc[i] >= 0
    i += 1
  end
  final_c.sort!
  na.sort!
  nb.sort!

  {
    px: px,
    py: py,
    crates: final_c,
    autos: na,
    bridges: nb
  }
end

def state_solved?(static, state)
  goals = static[:goals]
  autos = state[:autos]
  return false if autos.empty? || autos.size != goals.size
  i = 0
  while i < autos.size
    return false unless goals.index(autos[i])
    i += 1
  end
  true
end

def state_key(state)
  k = (state[:px] << 4) | state[:py]
  cs = state[:crates]
  as = state[:autos]
  bs = state[:bridges]
  k = (k << 3) | cs.size
  i = 0
  while i < cs.size
    k = (k << 8) | cs[i]
    i += 1
  end
  k = (k << 3) | as.size
  i = 0
  while i < as.size
    k = (k << 8) | as[i]
    i += 1
  end
  k = (k << 3) | bs.size
  i = 0
  while i < bs.size
    k = (k << 8) | bs[i]
    i += 1
  end
  k
end

def solve_stage_bfs(map_sym, limit)
  static = load_stage_static(map_sym)
  init = static[:init_state]
  return [0, []] if state_solved?(static, init)

  actions = [:up, :down, :left, :right, :N, :S]
  visited = {}
  visited[state_key(init)] = true
  queue = [{ state: init, moves: 0, parent: -1, act: nil }]
  head = 0

  while head < queue.size && queue.size < limit
    cur = queue[head]
    st = cur[:state]
    mv = cur[:moves]

    ai = 0
    while ai < 6
      act = actions[ai]
      nxt = sim_step(static, st, act)
      if nxt
        k = state_key(nxt)
        unless visited.has_key?(k)
          visited[k] = true
          if state_solved?(static, nxt)
            # Reconstruct path
            path = [act]
            pidx = head
            while pidx > 0
              path << queue[pidx][:act]
              pidx = queue[pidx][:parent]
            end
            # Reverse path manually (mrubyedge has no Array#reverse)
            rev = []
            ri = path.size - 1
            while ri >= 0
              rev << path[ri]
              ri -= 1
            end
            return [mv + 1, rev]
          end
          queue << { state: nxt, moves: mv + 1, parent: head, act: act }
        end
      end
      ai += 1
    end
    head += 1
  end

  [nil, nil]
end

# --- Verification & Balance Hooks ---
def uk_verify
  raise "Invalid stage list" if $stages.empty?
  cur_map = $stages[($current_stage - 1).clamp(0, $stages.size - 1)][:map]

  si = 0
  while si < $stages.size
    st_info = $stages[si]
    static = load_stage_static(st_info[:map])
    init = static[:init_state]
    raise "#{st_info[:map]}: missing :automaton" if init[:autos].empty?
    raise "#{st_info[:map]}: goals(#{static[:goals].size}) != autos(#{init[:autos].size})" if static[:goals].size != init[:autos].size

    res = solve_stage_bfs(st_info[:map], $cfg[:bfs_limit])
    min_moves = res[0]
    raise "#{st_info[:map]}: unsolvable within #{$cfg[:bfs_limit]} states!" unless min_moves
    if min_moves < st_info[:min_par]
      raise "#{st_info[:map]}: shortcut detected! min_moves=#{min_moves} < min_par=#{st_info[:min_par]}"
    end
    si += 1
  end

  # Restore current runtime map if in play
  map_use(cur_map)
  raise "Player out of bounds: (#{$px}, #{$py})" if $px < 0 || $px >= $cfg[:mw] || $py < 0 || $py >= $cfg[:mh]
  true
end

def check_balance
  {
    score: $score,
    stages_cleared: $stages_cleared,
    total_moves: $total_moves,
    pulses: $total_pulses,
    undos: $total_undos,
    survived_frames: $survived_frames
  }
end

# --- Helper ---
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
    music(:toybox_bgm, true, 0.65)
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
    if mx >= 88 && mx <= 232
      if my >= 150 && my <= 172
        @cursor = 0
        if btnp(:mouse_l)
          sfx(:confirm)
          start_play(:none)
          return
        end
      elsif my >= 178 && my <= 200
        @cursor = 1
        if btnp(:mouse_l)
          sfx(:confirm)
          start_play(:human)
          return
        end
      end
    end

    if btnp(1) || btnp(2)
      sfx(:confirm)
      mode = @cursor == 0 ? :none : :human
      start_play(mode)
    end
  end

  def start_play(mode)
    $bot_mode = mode
    idx = clamp_val($stage_arg - 1, 0, $stages.size - 1)
    run ClockworkScene.new(idx)
  end

  def draw
    cls(0)
    bg(:castle, dim: 0.35, tint: "#2A385C", scroll_x: @tick * 0.15)

    # Decorative background gears
    circ(46, 52, 26, 5, 0.45)
    circ(274, 62, 32, 5, 0.45)
    circ(46, 52, 10, 4, 0.5)
    circ(274, 62, 12, 4, 0.5)

    # Animated sprites
    bob = (sin(@tick * 0.08) * 2).to_i
    f = (@tick / 14) % 2
    spr(spr_id(:tinker, f), 72, 114 + bob, false, nil, 0.0, 2.0)
    spr(spr_id(:crate, 0), 144, 118, false, nil, 0.0, 2.0)
    spr(spr_id(:automaton, f), 216, 114 - bob, true, nil, 0.0, 2.0)

    print_text("MAGNET CLOCKWORK", 160, 24, 10, 16, 1.0, :center, 1, 0)
    print_text("N/S POLARITY TACTICS", 160, 46, 12, 8, 1.0, :center, 0)

    rectfill(44, 62, 232, 42, 0, 0.78)
    rect(44, 62, 232, 42, 5, 1)
    print_text("N-PULSE (Z): PULL IRON / PUSH BOT", 160, 70, 12, 8, 1.0, :center, 0)
    print_text("S-PULSE (X): PUSH IRON / PULL BOT", 160, 82, 8, 8, 1.0, :center, 0)
    print_text("TAP OR ARROWS + Z/X + UNDO", 160, 94, 7, 8, 1.0, :center, 0)

    # [ PLAY ]
    c0 = @cursor == 0 ? 10 : 6
    rectfill(88, 150, 144, 22, @cursor == 0 ? 1 : 0, 0.9)
    rect(88, 150, 144, 22, c0, 1)
    print_text("PLAY GAME", 160, 157, c0, 8, 1.0, :center, 0)

    # [ AUTO DEMO ]
    c1 = @cursor == 1 ? 12 : 6
    rectfill(88, 178, 144, 22, @cursor == 1 ? 1 : 0, 0.9)
    rect(88, 178, 144, 22, c1, 1)
    print_text("AUTO DEMO", 160, 185, c1, 8, 1.0, :center, 0)

    print_text("BEST SCORE: #{$best_score}  STAGES: 10", 160, 214, 6, 8, 1.0, :center, 0)
  end
end

# --- Main Puzzle Scene ---
class ClockworkScene
  def initialize(stage_idx)
    $scene = :play
    $game_inst = self
    @stage_idx = stage_idx
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @light_surf = create_surface(@w, @h, :gpu)

    $score = 0
    $stages_cleared = 0
    $total_moves = 0
    $total_pulses = 0
    $total_undos = 0
    $survived_frames = 0

    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @clear_t = 0
    @all_clear = false
    @pulse_fx = []
    @beam_fx = []
    @particles = []
    @popups = []

    @bot_timer = 0
    @bot_plan = nil
    @bot_plan_stage = -1
    @bot_need_undo = false
    @bot_need_undo = false

    load_stage(@stage_idx)
  end

  def load_stage(idx)
    @stage_idx = idx
    $current_stage = idx + 1
    st_info = $stages[idx]
    @static = load_stage_static(st_info[:map])
    @state = @static[:init_state]
    $px = @state[:px]
    $py = @state[:py]
    @moves = 0
    @stage_undos = 0
    @undo_stack = []
    @clear_t = 0
    @pulse_fx = []
    @beam_fx = []
    @bot_plan = nil
    @bot_plan_stage = -1
    @bot_need_undo = false

    # Visual positions for smooth interpolation
    @vis_px = (@state[:px] * @ts).to_f
    @vis_py = (@state[:py] * @ts).to_f
  end

  def apply_action(act)
    return false if @clear_t > 0 || @all_clear
    nxt = sim_step(@static, @state, act)
    if nxt.nil?
      if act == :N || act == :S
        sfx(:buzz)
        @popups << { x: @ox + @state[:px] * @ts + 8, y: @oy + @state[:py] * @ts - 4, txt: "NO EFFECT", col: 8, t: 24 }
      end
      return false
    end

    @undo_stack << {
      px: @state[:px],
      py: @state[:py],
      crates: @state[:crates].dup,
      autos: @state[:autos].dup,
      bridges: @state[:bridges].dup
    }
    prev_bridges = @state[:bridges].size
    prev_gate = gate_open?(@static, @state[:crates], @state[:autos])

    @state = nxt
    $px = @state[:px]
    $py = @state[:py]
    @moves += 1
    $total_moves += 1

    if act == :N || act == :S
      $total_pulses += 1
      @hitstop = $cfg[:hitstop_pulse]
      @shake = $cfg[:shake_pulse]
      sfx(act == :N ? :pulse_n : :pulse_s)
      @pulse_fx << {
        x: @ox + @state[:px] * @ts + 8,
        y: @oy + @state[:py] * @ts + 8,
        col: act == :N ? 12 : 8,
        r: 4.0,
        t: 18
      }
      @beam_fx << {
        x: @ox + @state[:px] * @ts + 8,
        y: @oy + @state[:py] * @ts + 8,
        col: act == :N ? 12 : 8,
        t: 14
      }
      spawn_particles(@ox + @state[:px] * @ts + 8, @oy + @state[:py] * @ts + 8, act == :N ? 12 : 8, 8)
      trace_event(:pulse, { kind: act, stage: $current_stage })
    else
      sfx(:step)
    end

    if @state[:bridges].size > prev_bridges
      sfx(:bridge)
      @shake = 3.5
    end
    now_gate = gate_open?(@static, @state[:crates], @state[:autos])
    if now_gate && !prev_gate
      sfx(:switch_on)
    end

    if state_solved?(@static, @state)
      @clear_t = 55
      @hitstop = $cfg[:hitstop_clear]
      @shake = $cfg[:shake_clear]
      sfx(:clear)
      $stages_cleared += 1
      par = $stages[@stage_idx][:par]
      bonus = @moves <= par ? 300 : 100
      bonus += 100 if @stage_undos == 0
      $score += 500 + bonus
      if $score > $best_score
        $best_score = $score
        save_set("best_score", $best_score)
      end
      trace_event(:clear, { stage: $current_stage, moves: @moves, par: par })
      i = 0
      while i < @state[:autos].size
        ap = @state[:autos][i]
        spawn_particles(@ox + unpack_x(ap) * @ts + 8, @oy + unpack_y(ap) * @ts + 8, 10, 14)
        i += 1
      end
    end
    true
  end

  def do_undo
    return false if @undo_stack.empty? || @clear_t > 0
    @state = @undo_stack.pop
    $px = @state[:px]
    $py = @state[:py]
    @moves -= 1 if @moves > 0
    @stage_undos += 1
    $total_undos += 1
    sfx(:undo)
    true
  end

  def spawn_particles(x, y, col, n)
    i = 0
    while i < n
      ang = (i.to_f / n) * 6.28 + rand() * 0.4
      spd = 0.8 + rand() * 1.8
      @particles << { x: x.to_f, y: y.to_f, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 14 + rand(10) }
      i += 1
    end
  end

  def update_bot
    return if $bot_mode == :none || @clear_t > 0 || @all_clear
    if $bot_mode == :idle
      return
    end
    if $bot_mode == :mash
      if @tick % 8 == 0
        acts = [:right, :N, :down, :S, :left, :up]
        apply_action(acts[(@tick / 8) % 6])
      end
      return
    end

    # :human bot: uses BFS solution plan but with human think cadence, delay, and occasional misclick + undo
    @bot_timer -= 1
    return if @bot_timer > 0

    @bot_timer = $cfg[:bot_think_min] + rand($cfg[:bot_think_max] - $cfg[:bot_think_min] + 1)

    if @bot_need_undo
      @bot_need_undo = false
      do_undo
      return
    end

    if @bot_plan_stage != @stage_idx || @bot_plan.nil?
      res = solve_stage_bfs($stages[@stage_idx][:map], $cfg[:bfs_limit])
      @bot_plan = res[1] ? res[1].dup : []
      @bot_plan_stage = @stage_idx
    end

    # Human miss chance: make a wrong move, then notice and undo on next beat
    if rand(100) < $cfg[:bot_miss_pct]
      dirs = [:up, :down, :left, :right, :N, :S]
      if apply_action(dirs[rand(6)])
        @bot_need_undo = true unless state_solved?(@static, @state)
      end
      return
    end

    if @bot_plan && !@bot_plan.empty?
      act = @bot_plan.shift
      ok = apply_action(act)
      @bot_plan = nil unless ok
    end
  end

  def handle_mouse_input
    return unless btnp(:mouse_l)
    mx = mouse_x
    my = mouse_y

    # Top-right [TITLE] button
    if mx >= 268 && mx <= 316 && my >= 2 && my <= 20
      sfx(:select)
      $bot_mode = :none
      run TitleScene.new
      return
    end

    # Bottom command bar (y: 198..232)
    if my >= 198 && my <= 232
      if mx >= 12 && mx <= 86
        apply_action(:N)
        return
      elsif mx >= 92 && mx <= 166
        apply_action(:S)
        return
      elsif mx >= 172 && mx <= 238
        do_undo
        return
      elsif mx >= 244 && mx <= 308
        sfx(:select)
        load_stage(@stage_idx)
        return
      end
    end

    # Grid tap: step toward tapped cell
    if mx >= @ox && mx < @ox + @static[:mw] * @ts && my >= @oy && my < @oy + @static[:mh] * @ts
      gx = ((mx - @ox) / @ts).to_i
      gy = ((my - @oy) / @ts).to_i
      dx = gx - @state[:px]
      dy = gy - @state[:py]
      return if dx == 0 && dy == 0
      if dx.abs >= dy.abs
        apply_action(dx > 0 ? :right : :left)
      else
        apply_action(dy > 0 ? :down : :up)
      end
    end
  end

  def update
    @tick += 1
    $frame += 1
    $survived_frames += 1

    if @hitstop > 0
      @hitstop -= 1
      @shake *= 0.82
      return
    end
    @shake *= 0.78

    # Update particles & fx
    i = @particles.size - 1
    while i >= 0
      p = @particles[i]
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:t] -= 1
      @particles.delete_at(i) if p[:t] <= 0
      i -= 1
    end

    i = @pulse_fx.size - 1
    while i >= 0
      fx = @pulse_fx[i]
      fx[:r] += 3.5
      fx[:t] -= 1
      @pulse_fx.delete_at(i) if fx[:t] <= 0
      i -= 1
    end

    i = @beam_fx.size - 1
    while i >= 0
      bf = @beam_fx[i]
      bf[:t] -= 1
      @beam_fx.delete_at(i) if bf[:t] <= 0
      i -= 1
    end

    i = @popups.size - 1
    while i >= 0
      pp = @popups[i]
      pp[:y] -= 0.4
      pp[:t] -= 1
      @popups.delete_at(i) if pp[:t] <= 0
      i -= 1
    end

    # Smooth player visual interpolation
    tx = (@state[:px] * @ts).to_f
    ty = (@state[:py] * @ts).to_f
    @vis_px += (tx - @vis_px) * 0.45
    @vis_py += (ty - @vis_py) * 0.45

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        if @stage_idx + 1 < $stages.size
          load_stage(@stage_idx + 1)
        else
          @all_clear = true
        end
      end
      return
    end

    if @all_clear
      if btnp(1) || btnp(:mouse_l)
        $bot_mode = :none
        run TitleScene.new
      end
      return
    end

    if $bot_mode != :none
      # Allow tapping top-right TITLE even during AUTO DEMO
      if btnp(:mouse_l) && mouse_x >= 268 && mouse_x <= 316 && mouse_y >= 2 && mouse_y <= 20
        sfx(:select)
        $bot_mode = :none
        run TitleScene.new
        return
      end
      update_bot
    else
      if btnp(:up)
        apply_action(:up)
      elsif btnp(:down)
        apply_action(:down)
      elsif btnp(:left)
        apply_action(:left)
      elsif btnp(:right)
        apply_action(:right)
      elsif btnp(1)
        apply_action(:N)
      elsif btnp(2)
        apply_action(:S)
      elsif btnp(:key_u) || btnp(:mouse_r)
        do_undo
      elsif btnp(:key_r)
        sfx(:select)
        load_stage(@stage_idx)
      else
        handle_mouse_input
      end
    end

    trace({
      scene: $scene,
      stage: $current_stage,
      px: @state[:px],
      py: @state[:py],
      moves: @moves,
      score: $score,
      cleared: $stages_cleared
    })
  end

  def draw
    cls(0)
    bg(:castle, dim: 0.25, tint: "#1D2B53")

    if @shake > 0.3
      sx = (rand() * 2 - 1) * @shake
      sy = (rand() * 2 - 1) * @shake
      camera(sx.to_i, sy.to_i)
    else
      camera(0, 0)
    end

    # Board frame
    bw = @static[:mw] * @ts
    bh = @static[:mh] * @ts
    rectfill(@ox - 2, @oy - 2, bw + 4, bh + 4, 1, 0.9)
    rect(@ox - 2, @oy - 2, bw + 4, bh + 4, 5, 1)

    open_now = gate_open?(@static, @state[:crates], @state[:autos])

    # Draw floor & static tiles
    y = 0
    while y < @static[:mh]
      x = 0
      while x < @static[:mw]
        p = pack_pos(x, y)
        dx = @ox + x * @ts
        dy = @oy + y * @ts
        rectfill(dx, dy, @ts, @ts, (x + y) % 2 == 0 ? 1 : 0, 0.55)
        if @static[:walls].has_key?(p)
          spr(:wall, dx, dy)
        elsif @static[:pits].has_key?(p)
          if @state[:bridges].index(p)
            spr(:bridge, dx, dy)
          else
            spr(:pit, dx, dy)
          end
        elsif @static[:goals].index(p)
          spr(:goal, dx, dy)
        elsif @static[:plates].index(p)
          on = @state[:crates].index(p) || @state[:autos].index(p)
          spr(on ? :plate_on : :plate, dx, dy)
        elsif @static[:gates].has_key?(p)
          spr(open_now ? :gate_open : :gate, dx, dy)
        end
        x += 1
      end
      y += 1
    end

    # Draw magnetic crosshairs from player
    pcx = @ox + @vis_px.to_i + 8
    pcy = @oy + @vis_py.to_i + 8
    line(@ox + 16, pcy, @ox + bw - 16, pcy, 12, 0.16)
    line(pcx, @oy + 16, pcx, @oy + bh - 16, 12, 0.16)

    # Draw crates
    i = 0
    while i < @state[:crates].size
      cp = @state[:crates][i]
      spr(:crate, @ox + unpack_x(cp) * @ts, @oy + unpack_y(cp) * @ts)
      i += 1
    end

    # Draw automata
    af = (@tick / 16) % 2
    i = 0
    while i < @state[:autos].size
      ap = @state[:autos][i]
      spr(spr_id(:automaton, af), @ox + unpack_x(ap) * @ts, @oy + unpack_y(ap) * @ts)
      i += 1
    end

    # Draw player
    pf = (@tick / 18) % 2
    spr(spr_id(:tinker, pf), @ox + @vis_px.to_i, @oy + @vis_py.to_i)

    # Pulse FX rings & cross beams (additive)
    blend(:add)
    i = 0
    while i < @beam_fx.size
      bf = @beam_fx[i]
      ba = bf[:t] / 14.0
      line(@ox + 8, bf[:y], @ox + bw - 8, bf[:y], bf[:col], ba * 0.7, 3)
      line(bf[:x], @oy + 8, bf[:x], @oy + bh - 8, bf[:col], ba * 0.7, 3)
      i += 1
    end
    i = 0
    while i < @pulse_fx.size
      fx = @pulse_fx[i]
      circ(fx[:x], fx[:y], fx[:r], fx[:col], fx[:t] / 18.0)
      i += 1
    end
    i = 0
    while i < @particles.size
      pt = @particles[i]
      rectfill(pt[:x].to_i, pt[:y].to_i, 2, 2, pt[:col], pt[:t] / 24.0)
      i += 1
    end
    blend(:normal)

    # Subtle :gpu lightmap around player & goals
    set_target(@light_surf)
    cls(0)
    rectfill(0, 0, @w, @h, 0, 0.16)
    blend(:erase)
    circfill(pcx, pcy, 78, 7, 1.0)
    i = 0
    while i < @static[:goals].size
      gp = @static[:goals][i]
      circfill(@ox + unpack_x(gp) * @ts + 8, @oy + unpack_y(gp) * @ts + 8, 36, 7, 0.85)
      i += 1
    end
    blend(:normal)
    set_target(nil)
    draw_surface(@light_surf, 0, 0)

    # Popups
    i = 0
    while i < @popups.size
      pp = @popups[i]
      print_text(pp[:txt], pp[:x], pp[:y], pp[:col], 8, 1.0, :center, 0)
      i += 1
    end

    # --- HUD (reset camera/blend/clip) ---
    camera(0, 0)
    clip()
    blend(:normal)
    pal()

    # Top bar
    rectfill(0, 0, @w, 24, 0, 0.85)
    line(0, 24, @w, 24, 5, 1.0)
    st_info = $stages[@stage_idx]
    print_text(st_info[:name], 8, 8, 10, 8, 1.0, :left, 0)
    print_text("MOVES:#{@moves}/#{st_info[:par]}", 180, 8, 7, 8, 1.0, :left, 0)

    # [TITLE] button
    rectfill(268, 3, 48, 18, 1, 0.9)
    rect(268, 3, 48, 18, 6, 1)
    print_text("TITLE", 292, 8, 7, 8, 1.0, :center, 0)

    # Left legend
    print_text("N:PULL", 6, 36, 12, 8, 1.0, :left, 0)
    print_text("IRON", 12, 46, 6, 8, 1.0, :left, 0)
    print_text("PUSH", 12, 56, 12, 8, 1.0, :left, 0)
    print_text("BOT", 12, 66, 12, 8, 1.0, :left, 0)

    print_text("S:PUSH", 6, 90, 8, 8, 1.0, :left, 0)
    print_text("IRON", 12, 100, 6, 8, 1.0, :left, 0)
    print_text("PULL", 12, 110, 12, 8, 1.0, :left, 0)
    print_text("BOT", 12, 120, 12, 8, 1.0, :left, 0)

    # Right stats
    print_text("SCORE", 264, 36, 10, 8, 1.0, :left, 0)
    print_text("#{$score}", 264, 48, 7, 8, 1.0, :left, 0)
    if $bot_mode != :none
      print_text("DEMO", 264, 72, 12, 8, 1.0, :left, 0)
    end

    # Bottom Tap Command Bar
    rectfill(12, 198, 74, 34, 1, 0.9)
    rect(12, 198, 74, 34, 12, 1)
    print_text("N:PULL", 49, 206, 12, 8, 1.0, :center, 0)
    print_text("(Z)", 49, 218, 6, 8, 1.0, :center, 0)

    rectfill(92, 198, 74, 34, 2, 0.9)
    rect(92, 198, 74, 34, 8, 1)
    print_text("S:PUSH", 129, 206, 8, 8, 1.0, :center, 0)
    print_text("(X)", 129, 218, 6, 8, 1.0, :center, 0)

    rectfill(172, 198, 66, 34, 0, 0.9)
    rect(172, 198, 66, 34, 10, 1)
    print_text("UNDO", 205, 206, 10, 8, 1.0, :center, 0)
    print_text("(U)", 205, 218, 6, 8, 1.0, :center, 0)

    rectfill(244, 198, 64, 34, 0, 0.9)
    rect(244, 198, 64, 34, 6, 1)
    print_text("RETRY", 276, 206, 7, 8, 1.0, :center, 0)
    print_text("(R)", 276, 218, 6, 8, 1.0, :center, 0)

    if @clear_t > 0
      rectfill(70, 94, 180, 36, 0, 0.88)
      rect(70, 94, 180, 36, 10, 1)
      print_text("STAGE CLEAR!", 160, 106, 10, 16, 1.0, :center, 0)
    elsif @all_clear
      rectfill(44, 78, 232, 72, 0, 0.92)
      rect(44, 78, 232, 72, 10, 1)
      print_text("ALL CLOCKWORKS ALIGNED!", 160, 92, 10, 8, 1.0, :center, 0)
      print_text("FINAL SCORE: #{$score}", 160, 112, 7, 8, 1.0, :center, 0)
      print_text("TAP OR Z FOR TITLE", 160, 130, 12, 8, 1.0, :center, 0)
    end
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #182038
4: #8B4A2B
5: #4D5368
6: #B8C0D0
9: #E89624
A: #FFD84D
C: #38B6FF
8: #FF3B5C

@SPRITE :tinker 16x16 pal:1
....00000000....
...0444444440...
..049999999940..
..00CCCCCCCC00..
..0C7C0000C7C0..
...0FFFFFFFF0...
....00000000....
...0119999110...
..0F119AA911F0..
..001199991100..
....01100110....
....04400440....
....000..000....
................
................
................
---
....00000000....
...0444444440...
..049999999940..
..00CCCCCCCC00..
..0C7C0000C7C0..
...0FFFFFFFF0...
....00000000....
...0119999110...
..0F119AA911F0..
..001199991100..
....01100110....
....00440440....
.....000.000....
................
................
................

@SPRITE :crate 16x16 pal:1
.00000000000000.
0666666666666650
0677555555556650
0675666666656650
0656676666656650
0656667666656650
0656666766656650
0656666676656650
0656666667656650
0656666666656650
0655555555556650
0666666666666650
0555555555555550
.00000000000000.
................
................

@SPRITE :automaton 16x16 pal:1
......0000......
.....0CCCC0.....
......0CC0......
....00000000....
...0CCCCCCCC0...
..0CC7C00C7CC0..
..0CCCCCCCCCC0..
...0000000000...
..099CCCCCC990..
..0A9CC77CC9A0..
...00CCCCCC00...
....05500550....
....06600660....
....000..000....
................
................
---
......0000......
.....0C7CC0.....
......0CC0......
....00000000....
...0CCCCCCCC0...
..0CC7C00C7CC0..
..0CCCCCCCCCC0..
...0000000000...
..099CCCCCC990..
..0A9CC77CC9A0..
...00CCCCCC00...
....05500550....
....00660660....
.....000.000....
................
................

@SPRITE :wall 16x16 pal:1
0000000000000000
0999999009999990
0944449009444490
0444444004444440
0000000000000000
0999009999990090
0944009444490040
0444004444440040
0000000000000000
0999999009999990
0944449009444490
0444444004444440
0000000000000000
0555555555555550
0555555555555550
0000000000000000

@SPRITE :pit 16x16 pal:1
0000000000000000
0111111111111110
0100550000550010
0105665005665010
0156556556556510
0156505665056510
0105556556555010
0100565005650010
0100565005650010
0105556556555010
0156505665056510
0156556556556510
0105665005665010
0100550000550010
0111111111111110
0000000000000000

@SPRITE :bridge 16x16 pal:1
0000000000000000
0555555555555550
0566666666666650
0565555555555650
0565666666665650
0565655555565650
0565656666565650
0565656666565650
0565655555565650
0565666666665650
0565555555555650
0566666666666650
0555555555555550
0000000000000000
................
................

@SPRITE :goal 16x16 pal:1
................
....00000000....
...0AAAAAAAA0...
..0AA777777AA0..
.0AA79999997AA0.
.0A79AA77AA97A0.
.0A79A7AA7A97A0.
.0A79A7AA7A97A0.
.0A79AA77AA97A0.
.0AA79999997AA0.
..0AA777777AA0..
...0AAAAAAAA0...
....00000000....
................
................
................

@SPRITE :plate 16x16 pal:1
................
................
...0000000000...
..088888888880..
..089999999980..
..089888888980..
..089888888980..
..089999999980..
..088888888880..
...0000000000...
................
................
................
................
................
................

@SPRITE :plate_on 16x16 pal:1
................
................
................
...0000000000...
..0BBBBBBBBBB0..
..0B77777777B0..
..0B7BBBBBB7B0..
..0B77777777B0..
..0BBBBBBBBBB0..
...0000000000...
................
................
................
................
................
................

@SPRITE :gate 16x16 pal:1
0000000000000000
0990550990550990
0990550990550990
0990550990550990
0000000000000000
0888888888888880
0990550990550990
0990550990550990
0990550990550990
0990550990550990
0888888888888880
0000000000000000
0990550990550990
0990550990550990
0990550990550990
0000000000000000

@SPRITE :gate_open 16x16 pal:1
0000........0000
0990........0990
0990........0990
0990........0990
0000........0000
................
................
................
................
................
................
0000........0000
0990........0990
0990........0990
0990........0990
0000........0000

@SPRITE :spawn 8x8
........
...CC...
..CCCC..
...CC...
........
........
........
........

@MAP :stage01 0 0
W = :wall
O = :pit
B = :crate
A = :automaton
G = :goal
K = :plate
D = :gate
P = :spawn

WWWWWWWWWWWW
WWWWWWWWWWWW
WW..P.W...WW
WW....B...WW
WW.A.....GWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage02 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW...A..WWWW
WW.P....WWWW
WW...B..OGWW
WW......WWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage03 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW....W.P.WW
WW........WW
WW..B.A..GWW
WW..W.....WW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage04 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P..B.WWWW
WW......D.GW
WW.WK...WWWW
WW.A.W..WWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage05 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P.B..O.WW
WW......WWWW
WW..B...OGWW
WW...A..WWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage06 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P..A..GWW
WW.W..W...WW
WW....A..GWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage07 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P.A..W.WW
WW......D.GW
WW..K...W.WW
WW.B....W.WW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage08 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P.B..W.WW
WW...O..D.GW
WW.A.KB.W.WW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage09 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW.P.A..D.GW
WW.WB...W.WW
WW..K...O.WW
WW.A..B.OGWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@MAP :stage10 0 0
WWWWWWWWWWWW
WWWWWWWWWWWW
WW..ABO.GWWW
WW..A.D.GWWW
WW..KBW.WWWW
WWP.WWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW
WWWWWWWWWWWW

@SFX :select
wave:pulse12 freq:520->680 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:pulse12 freq:523->784->1046 dur:0.15 env:arp vol:0.65

@SFX :step
wave:triangle freq:220->310 dur:0.04 env:decay vol:0.35

@SFX :pulse_n
wave:sine freq:440->880->1100 dur:0.16 env:attack vol:0.7

@SFX :pulse_s
wave:saw freq:620->240->160 dur:0.16 env:drop vol:0.65

@SFX :bridge
wave:noise freq:340->120 dur:0.14 env:drop vol:0.55

@SFX :switch_on
wave:organ freq:523->659->784 dur:0.18 env:arp vol:0.6

@SFX :undo
wave:triangle freq:480->280 dur:0.08 env:drop vol:0.5

@SFX :clear
wave:pulse12 freq:523->659->784->1046 dur:0.36 env:arp vol:0.75

@SFX :buzz
wave:saw freq:160->110 dur:0.10 env:drop vol:0.45

@MUSIC :toybox_bgm
ch0 wave=pulse12 vol=4 T126 L8 O5 e g O6 c r c d e d c O5 b a g r e g O6 c r e d c O5 b a4. O5 e g O6 c r c d e d c O5 b g e f a O6 c O5 b O6 d c O5 b a g c4.
ch1 wave=organ vol=3 T126 L8 O4 c e g c e g O3 b O4 d g O3 b O4 d g c e g a O5 c e O4 d f a g4. c e g c e g O3 b O4 d g e g b f a O5 c O4 g b O5 d O4 g f d c4.
ch2 wave=tri vol=4 T126 L8 O3 c4. g4. g4. d4. a4. e4. f4. g4. c4. g4. g4. e4. f4. g4. g4 g8 c4.
ch3 wave=noise vol=1 T126 L16 O4 c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r c r c r c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r r r c r c r c r c r
