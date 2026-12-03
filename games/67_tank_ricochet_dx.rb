config(
  title: "TANK RICOCHET DX",
  width: 480,
  height: 270,
  save_id: "tank_ricochet_dx",
  save_salt: "p5g67tr7"
)

$cfg = {
  w: 480,
  h: 270,
  ts: 16,
  ox: 16,
  oy: 24,
  cols: 28,
  rows: 15,
  tank_spd: 1.55,
  shell_spd: 4.2,
  max_bounces: 2,
  fire_cd: 22
}

$enemy_specs = {
  turret:  { spr: :tank_turret,  hp: 1, spd: 0.0,  cd: 110, col: 9,  score: 120 },
  heavy:   { spr: :tank_heavy,   hp: 2, spd: 0.65, cd: 95,  col: 8,  score: 220 },
  stealth: { spr: :tank_stealth, hp: 1, spd: 1.15, cd: 85,  col: 14, score: 200 },
  sniper:  { spr: :tank_sniper,  hp: 1, spd: 0.75, cd: 105, col: 12, score: 250 }
}

$missions = [
  { map: :mission01, name: "M01: FIRST BOUNCE",    tint: "#587058" },
  { map: :mission02, name: "M02: BRICK BASTION",   tint: "#786048" },
  { map: :mission03, name: "M03: WATER MOAT",      tint: "#486888" },
  { map: :mission04, name: "M04: MINEFIELD",       tint: "#885848" },
  { map: :mission05, name: "M05: TWIN TURRETS",    tint: "#606878" },
  { map: :mission06, name: "M06: HEAVY ARMOR",     tint: "#785058" },
  { map: :mission07, name: "M07: STEALTH OPS",     tint: "#485078" },
  { map: :mission08, name: "M08: CROSSFIRE",       tint: "#786848" },
  { map: :mission09, name: "M09: IRON CORRIDOR",   tint: "#506878" },
  { map: :mission10, name: "M10: SNIPER ALLEY",    tint: "#685078" },
  { map: :mission11, name: "M11: FORTRESS SIEGE",  tint: "#884848" },
  { map: :mission12, name: "M12: GRAND CITADEL",   tint: "#A03838" }
]

class TitleScene
  def initialize
    @mode = 0 # 0: 1P, 1: 2P Co-op, 2: 2P Versus
    @best_mission = save_get("best_mission", 1)
    @best_score = save_get("best_score", 0)
    @tick = 0
    music(:march_bgm, true, 0.7)
  end

  def update
    @tick += 1
    if btnp(:up) || btnp(:left)
      @mode = (@mode + 2) % 3
      sfx(:select)
    elsif btnp(:down) || btnp(:right)
      @mode = (@mode + 1) % 3
      sfx(:select)
    end
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      mode_sym = @mode == 0 ? :coop1 : (@mode == 1 ? :coop2 : :versus)
      run TankDXScene.new(mode_sym, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:training, dim: 0.52, tint: "#688098", scroll_x: @tick * 0.15, mirror_x: true)

    # Demo ricochet line
    line(110, 178, 240, 134, 10, 2, 0.7)
    line(240, 134, 370, 178, 10, 2, 0.7)
    spr(:tank_p1, 98, 170, false, nil, 0.0, 2.0)
    spr(:tank_heavy, 366, 170, true, nil, 0.0, 2.0)

    print_text("TANK RICOCHET DX", 240, 20, 10, 16, 1.0, :center, 0, 1)
    print_text("BREAKABLE BRICKS, MOATS & 2-BOUNCE SHELLS", 240, 44, 7, 8, 1.0, :center, 0)

    labels = ["1P CAMPAIGN (12 MISSIONS)", "2P CO-OP CAMPAIGN", "2P VERSUS ARENA"]
    i = 0
    while i < 3
      y = 66 + i * 24
      sel = (@mode == i)
      rectfill(130, y, 220, 20, 0, 0.82)
      rect(130, y, 220, 20, sel ? 10 : 5, sel ? 2 : 1)
      print_text(sel ? "> #{labels[i]} <" : labels[i], 240, y + 6, sel ? 10 : 7, 8, 1.0, :center, 0)
      i += 1
    end

    rectfill(116, 202, 248, 20, 0, 0.8)
    rect(116, 202, 248, 20, 5, 1)
    print_text("BEST: M#{@best_mission}  HIGH SCORE: #{@best_score}", 240, 208, 11, 8, 1.0, :center, 0)

    print_text("ARROWS: MOVE  MOUSE: AIM  Z/CLICK: FIRE  X: MINE", 240, 238, 7, 8, 1.0, :center, 0)
  end
end

class TankDXScene
  def initialize(mode, m_idx, score)
    @mode = mode
    @m_idx = m_idx
    @score = score
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @cols = $cfg[:cols]
    @rows = $cfg[:rows]
    @decal_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @end_t = 0
    @win = false
    load_mission(@m_idx)
  end

  def load_mission(idx)
    render_to(@decal_surf) { cls(nil) }
    if @mode == :versus
      @map_name = :versus_arena
      @title_str = "2P VERSUS ARENA"
      @tint = "#687890"
    else
      ms = $missions[idx]
      @map_name = ms[:map]
      @title_str = ms[:name]
      @tint = ms[:tint]
    end
    map_use(@map_name)
    map_reset(@map_name)

    @players = []
    @foes = []
    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      ot = o[:type].to_sym
      if ot == :p1
        @players << {
          id: 0, spr: :tank_p1, x: o[:x].to_f, y: o[:y].to_f,
          ang: 0.0, cd: 0, mine_cd: 0, hp: 3, alive: true
        }
      elsif ot == :p2
        if @mode != :coop1
          @players << {
            id: 1, spr: :tank_p2, x: o[:x].to_f, y: o[:y].to_f,
            ang: Math::PI, cd: 0, mine_cd: 0, hp: 3, alive: true
          }
        end
      elsif $enemy_specs.has_key?(ot)
        sp = $enemy_specs[ot]
        @foes << {
          kind: ot, x: o[:x].to_f, y: o[:y].to_f,
          ang: Math::PI, vx: sp[:spd], vy: 0.0,
          hp: sp[:hp], cd: 40 + (i * 19) % 50, flash: 0, alive: true
        }
      end
      i += 1
    end

    if @mode == :coop2 && @players.size == 1
      p1 = @players[0]
      @players << {
        id: 1, spr: :tank_p2, x: p1[:x], y: p1[:y] + 24.0,
        ang: 0.0, cd: 0, mine_cd: 0, hp: 3, alive: true
      }
    end

    @shells = []
    @mines = []
    @particles = []
    @popups = []
  end

  def tank_blocked?(x, y)
    cx0 = ((x + 2) / @ts).to_i
    cx1 = ((x + 13) / @ts).to_i
    cy0 = ((y + 2) / @ts).to_i
    cy1 = ((y + 13) / @ts).to_i
    ty = cy0
    while ty <= cy1
      tx = cx0
      while tx <= cx1
        return true if tx < 0 || tx >= @cols || ty < 0 || ty >= @rows
        t = mget(tx, ty)
        return true if t == spr_id(:steel) || t == spr_id(:brick) || t == spr_id(:water)
        tx += 1
      end
      ty += 1
    end
    false
  end

  def shell_wall_at?(wx, wy)
    cx = (wx / @ts).to_i
    cy = (wy / @ts).to_i
    return :steel if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    return :brick if t == spr_id(:brick)
    return :steel if t == spr_id(:steel)
    nil
  end

  def compute_preview(sx, sy, ang)
    pts = [[@ox + sx, @oy + sy]]
    vx = cos(ang) * 4.0
    vy = sin(ang) * 4.0
    x = sx
    y = sy
    bounces = 0
    steps = 0
    while steps < 70 && bounces <= 1
      nx = x + vx
      ny = y + vy
      if shell_wall_at?(nx, y)
        pts << [@ox + x, @oy + y]
        vx = -vx
        bounces += 1
      elsif shell_wall_at?(x, ny)
        pts << [@ox + x, @oy + y]
        vy = -vy
        bounces += 1
      else
        x = nx
        y = ny
      end
      steps += 1
    end
    pts << [@ox + x, @oy + y]
    pts
  end

  def update
    @tick += 1
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1

    if @end_t > 0
      @end_t -= 1
      if @end_t == 0
        if @mode == :versus
          run TitleScene.new
        elsif @win
          if @m_idx + 1 < $missions.size
            run TankDXScene.new(@mode, @m_idx + 1, @score)
          else
            bm = save_get("best_mission", 1)
            save_set("best_mission", 12) if 12 > bm
            bs = save_get("best_score", 0)
            save_set("best_score", @score) if @score > bs
            run ResultScene.new(@score, 12)
          end
        else
          bm = save_get("best_mission", 1)
          save_set("best_mission", @m_idx + 1) if (@m_idx + 1) > bm
          bs = save_get("best_score", 0)
          save_set("best_score", @score) if @score > bs
          load_mission(@m_idx)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    update_players
    update_foes
    update_shells
    update_particles
    update_popups
  end

  def update_players
    spd = $cfg[:tank_spd]
    i = 0
    while i < @players.size
      p = @players[i]
      if !p[:alive]
        i += 1
        next
      end
      pid = p[:id]
      p[:cd] -= 1 if p[:cd] > 0
      p[:mine_cd] -= 1 if p[:mine_cd] > 0

      dx = 0.0
      dy = 0.0
      dx -= 1.0 if btn(:left, pid)
      dx += 1.0 if btn(:right, pid)
      dy -= 1.0 if btn(:up, pid)
      dy += 1.0 if btn(:down, pid)

      if dx != 0.0 || dy != 0.0
        len = sqrt(dx * dx + dy * dy)
        mx = (dx / len) * spd
        my = (dy / len) * spd
        p[:x] += mx unless tank_blocked?(p[:x] + mx, p[:y])
        p[:y] += my unless tank_blocked?(p[:x], p[:y] + my)
        p[:ang] = atan2(dy, dx) if pid == 1
        if (@tick % 6) == 0
          render_to(@decal_surf) do
            rectfill(@ox + p[:x] + 3, @oy + p[:y] + 12, 3, 2, 0, 0.25)
            rectfill(@ox + p[:x] + 10, @oy + p[:y] + 12, 3, 2, 0, 0.25)
          end
        end
      end

      if pid == 0
        mdx = (mouse_x - (@ox + p[:x] + 8)).to_f
        mdy = (mouse_y - (@oy + p[:y] + 8)).to_f
        if mdx * mdx + mdy * mdy > 16.0
          p[:ang] = atan2(mdy, mdx)
        elsif dx != 0.0 || dy != 0.0
          p[:ang] = atan2(dy, dx)
        end
      end

      fire_pressed = btnp(1, pid) || (pid == 0 && btnp(:mouse_l))
      if fire_pressed && p[:cd] == 0
        p[:cd] = $cfg[:fire_cd]
        @shells << {
          x: p[:x] + 8 + cos(p[:ang]) * 10,
          y: p[:y] + 8 + sin(p[:ang]) * 10,
          vx: cos(p[:ang]) * $cfg[:shell_spd],
          vy: sin(p[:ang]) * $cfg[:shell_spd],
          bounces: 0, owner: pid, t: 220
        }
        sfx(:fire)
      end

      mine_pressed = btnp(2, pid) || (pid == 0 && btnp(:mouse_r))
      if mine_pressed && p[:mine_cd] == 0 && @mines.size < 6
        p[:mine_cd] = 45
        @mines << { x: p[:x] + 8, y: p[:y] + 8, arm: 35, owner: pid }
        sfx(:mine_set)
      end
      i += 1
    end
  end

  def update_foes
    i = 0
    while i < @foes.size
      f = @foes[i]
      if !f[:alive]
        i += 1
        next
      end
      f[:flash] -= 1 if f[:flash] > 0
      sp = $enemy_specs[f[:kind]]

      if sp[:spd] > 0
        nx = f[:x] + f[:vx]
        ny = f[:y] + f[:vy]
        if tank_blocked?(nx, ny) || (@tick % 75) == (i * 13) % 75
          ang = rand * Math::PI * 2
          f[:vx] = cos(ang) * sp[:spd]
          f[:vy] = sin(ang) * sp[:spd]
        else
          f[:x] = nx
          f[:y] = ny
        end
      end

      # Aim at nearest alive player
      target = @players.find { |p| p[:alive] }
      if target
        f[:ang] = atan2((target[:y] - f[:y]).to_f, (target[:x] - f[:x]).to_f)
        f[:cd] -= 1
        if f[:cd] <= 0
          f[:cd] = sp[:cd]
          @shells << {
            x: f[:x] + 8 + cos(f[:ang]) * 10,
            y: f[:y] + 8 + sin(f[:ang]) * 10,
            vx: cos(f[:ang]) * ($cfg[:shell_spd] * 0.78),
            vy: sin(f[:ang]) * ($cfg[:shell_spd] * 0.78),
            bounces: 0, owner: -1, t: 200
          }
          sfx(:fire, -1, 0.5, 0.8)
        end
      end
      i += 1
    end
  end

  def update_shells
    i = @shells.size - 1
    while i >= 0
      s = @shells[i]
      s[:t] -= 1
      nx = s[:x] + s[:vx]
      ny = s[:y] + s[:vy]
      rm = s[:t] <= 0

      wx = shell_wall_at?(nx, s[:y])
      wy = shell_wall_at?(s[:x], ny)
      if wx == :brick
        cx = (nx / @ts).to_i; cy = (s[:y] / @ts).to_i
        mdel(cx, cy)
        spawn_sparks(@ox + cx * @ts + 8, @oy + cy * @ts + 8, 9, 8)
        sfx(:brick_break)
        rm = true
      elsif wy == :brick
        cx = (s[:x] / @ts).to_i; cy = (ny / @ts).to_i
        mdel(cx, cy)
        spawn_sparks(@ox + cx * @ts + 8, @oy + cy * @ts + 8, 9, 8)
        sfx(:brick_break)
        rm = true
      elsif wx == :steel || wy == :steel
        if s[:bounces] >= $cfg[:max_bounces]
          rm = true
        else
          s[:vx] = -s[:vx] if wx == :steel
          s[:vy] = -s[:vy] if wy == :steel
          s[:bounces] += 1
          sfx(:ricochet, -1, 0.7, 0.9 + s[:bounces] * 0.28)
          spawn_sparks(@ox + s[:x], @oy + s[:y], 10, 4)
        end
      else
        s[:x] = nx
        s[:y] = ny
      end

      # Hit foes
      if !rm && s[:owner] >= 0
        fi = 0
        while fi < @foes.size
          f = @foes[fi]
          if f[:alive] && (s[:x] - (f[:x] + 8)).abs < 9 && (s[:y] - (f[:y] + 8)).abs < 9
            f[:hp] -= 1
            f[:flash] = 6
            @hitstop = 2
            @shake = 3.5
            spawn_sparks(@ox + s[:x], @oy + s[:y], 10, 10)
            if f[:hp] <= 0
              f[:alive] = false
              pts = $enemy_specs[f[:kind]][:score] * (s[:bounces] > 0 ? 2 : 1)
              @score += pts
              sfx(:explode)
              render_to(@decal_surf) { circfill(@ox + f[:x] + 8, @oy + f[:y] + 8, 8, 0, 0.35) }
              @popups << { x: @ox + f[:x] + 8, y: @oy + f[:y], txt: s[:bounces] > 0 ? "BANK +#{pts}" : "+#{pts}", col: 10, t: 30 }
              check_end
            else
              sfx(:hit)
            end
            rm = true
            break
          end
          fi += 1
        end
      end

      # Hit players
      if !rm
        pi = 0
        while pi < @players.size
          p = @players[pi]
          can_hit = (@mode == :versus && s[:owner] != p[:id]) || (s[:owner] == -1)
          if p[:alive] && can_hit && (s[:x] - (p[:x] + 8)).abs < 8 && (s[:y] - (p[:y] + 8)).abs < 8
            p[:hp] -= 1
            @shake = 5.0
            sfx(:explode)
            spawn_sparks(@ox + p[:x] + 8, @oy + p[:y] + 8, 8, 12)
            if p[:hp] <= 0
              p[:alive] = false
              check_end
            end
            rm = true
            break
          end
          pi += 1
        end
      end

      @shells.delete_at(i) if rm
      i -= 1
    end

    # Mines
    mi = @mines.size - 1
    while mi >= 0
      m = @mines[mi]
      m[:arm] -= 1 if m[:arm] > 0
      trig = false
      if m[:arm] == 0
        fi = 0
        while fi < @foes.size
          f = @foes[fi]
          if f[:alive] && (f[:x] + 8 - m[:x]).abs < 14 && (f[:y] + 8 - m[:y]).abs < 14
            f[:hp] -= 2
            f[:alive] = false if f[:hp] <= 0
            trig = true
          end
          fi += 1
        end
      end
      if trig
        @shake = 6.0
        sfx(:explode)
        spawn_sparks(@ox + m[:x], @oy + m[:y], 9, 14)
        render_to(@decal_surf) { circfill(@ox + m[:x], @oy + m[:y], 10, 0, 0.4) }
        @mines.delete_at(mi)
        check_end
      end
      mi -= 1
    end
  end

  def check_end
    if @mode == :versus
      p1_ok = @players[0] && @players[0][:alive]
      p2_ok = @players[1] && @players[1][:alive]
      if !p1_ok || !p2_ok
        @end_t = 55
        @popups << { x: 240, y: 120, txt: p1_ok ? "P1 WINS!" : "P2 WINS!", col: 10, t: 55 }
      end
    else
      if @foes.all? { |f| !f[:alive] }
        @win = true
        @end_t = 55
        sfx(:clear)
        @popups << { x: 240, y: 120, txt: "MISSION CLEAR!", col: 10, t: 55 }
      elsif @players.all? { |p| !p[:alive] }
        @win = false
        @end_t = 55
      end
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.9 + rand * 2.4
      @particles << { x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 15, max_t: 15 }
      i += 1
    end
  end

  def update_particles
    i = @particles.size - 1
    while i >= 0
      p = @particles[i]
      p[:x] += p[:vx]; p[:y] += p[:vy]; p[:t] -= 1
      @particles.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def update_popups
    i = @popups.size - 1
    while i >= 0
      p = @popups[i]
      p[:y] -= 0.4; p[:t] -= 1
      @popups.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def draw
    cls(0)
    bg(:training, dim: 0.55, tint: @tint, scroll_x: @tick * 0.06, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    rectfill(ox, oy, @cols * @ts, @rows * @ts, 1, 0.35)
    draw_surface(@decal_surf, sx_off, sy_off, 1.0)
    map(@map_name, 0, 0, ox, oy)

    # Mines
    i = 0
    while i < @mines.size
      m = @mines[i]
      circfill(ox + m[:x], oy + m[:y], 4, (@tick / 10) % 2 == 0 ? 8 : 10)
      i += 1
    end

    # Preview laser for P1
    if @players[0] && @players[0][:alive]
      p1 = @players[0]
      pts = compute_preview(p1[:x] + 8, p1[:y] + 8, p1[:ang])
      polyline(pts, 10, 1, 0.45)
    end

    # Foes
    i = 0
    while i < @foes.size
      f = @foes[i]
      if f[:alive]
        espr = $enemy_specs[f[:kind]][:spr]
        if f[:kind] == :stealth && (@tick % 50) > 38
          spr(espr, ox + f[:x], oy + f[:y], false, nil, f[:ang] * 180.0 / Math::PI, 1.0, 0.25)
        else
          spr(espr, ox + f[:x], oy + f[:y], false, nil, f[:ang] * 180.0 / Math::PI)
        end
      end
      i += 1
    end

    # Players
    i = 0
    while i < @players.size
      p = @players[i]
      if p[:alive]
        spr(p[:spr], ox + p[:x], oy + p[:y], false, nil, p[:ang] * 180.0 / Math::PI)
      end
      i += 1
    end

    # Shells
    i = 0
    while i < @shells.size
      s = @shells[i]
      circfill(ox + s[:x], oy + s[:y], 3, s[:owner] >= 0 ? 10 : 8)
      pset(ox + s[:x], oy + s[:y], 7)
      i += 1
    end

    # Particles & Popups
    i = 0
    while i < @particles.size
      p = @particles[i]
      rectfill(p[:x], p[:y], 2, 2, p[:col], p[:t].to_f / p[:max_t])
      i += 1
    end
    i = 0
    while i < @popups.size
      p = @popups[i]
      print_text(p[:txt], p[:x], p[:y], p[:col], 8, 1.0, :center, 0)
      i += 1
    end

    # HUD
    rectfill(0, 0, @w, 20, 0, 0.8)
    print_text(@title_str, 10, 6, 10, 8, 1.0, :left, 0)
    p1hp = @players[0] ? @players[0][:hp] : 0
    print_text("P1 HP:#{p1hp}  SCORE:#{@score}", 470, 6, 7, 8, 1.0, :right, 0)
  end
end

class ResultScene
  def initialize(score, missions)
    @score = score
    @missions = missions
    @tick = 0
    music(:march_bgm, true, 0.6)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run TitleScene.new
    end
  end

  def draw
    cls(0)
    bg(:training, dim: 0.55, tint: "#688098", scroll_x: @tick * 0.15, mirror_x: true)
    print_text("CAMPAIGN COMPLETE!", 240, 64, 10, 16, 1.0, :center, 0, 1)
    print_text("FINAL SCORE : #{@score}", 240, 120, 7, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 240, 184, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #161822
C: #3898E8  # P1 Blue
B: #38C860  # P2 Green
8: #E83848  # Enemy Red
9: #E88828  # Brick / Turret
A: #FFE048  # Gold / Shell
5: #505868  # Steel dark
6: #98A4B8  # Steel light

@SPRITE :tank_p1 16x16 pal:1
..111111111111..
..155555555551..
..111111111111..
...1CCCCCCCC1...
...1C77CC1111111
...1CCCCC1666661
...1CCCCCCCC1111
...1CCCCCCCC1...
..111111111111..
..155555555551..
..111111111111..
................
................
................
................
................

@SPRITE :tank_p2 16x16 pal:1
..111111111111..
..155555555551..
..111111111111..
...1BBBBBBBB1...
...1B77BB1111111
...1BBBBB1666661
...1BBBBBBBB1111
...1BBBBBBBB1...
..111111111111..
..155555555551..
..111111111111..
................
................
................
................
................

@SPRITE :tank_turret 16x16 pal:1
....11111111....
...1555555551...
..155999999551..
..1599771111111.
..1599991666661.
..1559991111111.
...1555555551...
....11111111....
................
................
................
................
................
................
................
................

@SPRITE :tank_heavy 16x16 pal:1
.11111111111111.
.15555555555551.
.11111111111111.
..188888888881..
..1877881111111.
..1888881666661.
..1888881111111.
..188888888881..
.11111111111111.
.15555555555551.
.11111111111111.
................
................
................
................
................

@SPRITE :tank_stealth 16x16 pal:1
..111111111111..
..1DDDDDDDDDD1..
...1DD771111111.
...1DDDD1666661.
...1DDDD1111111.
..1DDDDDDDDDD1..
..111111111111..
................
................
................
................
................
................
................
................
................

@SPRITE :tank_sniper 16x16 pal:1
..111111111111..
..166666666661..
...1CCCCCCCC1...
...1C7711111111.
...1CCC16666661.
...1CCC11111111.
...1CCCCCCCC1...
..166666666661..
..111111111111..
................
................
................
................
................
................
................

@SPRITE :steel 16x16 pal:1
1111111111111111
1777777666666651
1766666666666551
1761111111116551
1761666666616551
1761666666616551
1761111111116551
1766666666666551
1655555555555551
1111111111111111
................
................
................
................
................
................

@SPRITE :brick 16x16 pal:1
1111111111111111
1999994199999941
1444444144444441
1111111111111111
1441999994144441
1441444444144441
1111111111111111
1999994199999941
1444444144444441
1111111111111111
1441999994144441
1441444444144441
1111111111111111
1999994199999941
1444444144444441
1111111111111111

@SPRITE :water 16x16 pal:1
CCCCCCCCCCCCCCCC
CC77CCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCC77CCCCCCCCC
CCCCCCCCCCCCCCCC
CC77CCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCC77CCCCCCCCC
CCCCCCCCCCCCCCCC
CC77CCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCC77CCCCCCCCC
CCCCCCCCCCCCCCCC
CC77CCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCC

@MAP :mission01 0 0
S = :steel
B = :brick
~ = :water

SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S..........................S
S.......S..........S.......S
S.......S..........S.......S
S.......S..........S.......S
S.......B..........B.......S
S.......B..........B.......S
S.......B..........B.......S
S.......S..........S.......S
S.......S..........S.......S
S.......S..........S.......S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission01
p1 48 112
turret 368 64
turret 368 160

@MAP :mission02 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S.....B..............B.....S
S.....B......SS......B.....S
S.....B......BB......B.....S
S............BB............S
S...BBBB............BBBB...S
S............BB............S
S.....B......BB......B.....S
S.....B......SS......B.....S
S.....B..............B.....S
S..........................S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission02
p1 48 112
heavy 368 112
turret 336 48

@MAP :mission03 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S............~~............S
S............~~............S
S.....S......~~......S.....S
S.....S......~~......S.....S
S............~~............S
S............~~............S
S............~~............S
S............~~............S
S.....S......~~......S.....S
S.....S......~~......S.....S
S............~~............S
S............~~............S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission03
p1 48 112
sniper 368 64
turret 368 160

@MAP :mission04 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S....BBB............BBB....S
S....B.B............B.B....S
S.......S..........S.......S
S.......S..........S.......S
S............BB............S
S............BB............S
S.......S..........S.......S
S.......S..........S.......S
S....B.B............B.B....S
S....BBB............BBB....S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission04
p1 48 112
heavy 352 64
stealth 352 160

@MAP :mission05 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S......SS..........SS......S
S......BB..........BB......S
S..........................S
S...SSSS............SSSS...S
S..........................S
S..........................S
S...SSSS............SSSS...S
S..........................S
S......BB..........BB......S
S......SS..........SS......S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission05
p1 48 112
turret 224 48
turret 224 176
heavy 384 112

@MAP :mission06 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S....S.....BBBB.....S......S
S....S.....B..B.....S......S
S....B..............B......S
S....B..............B......S
S.......SS......SS.........S
S.......SS......SS.........S
S....B..............B......S
S....B..............B......S
S....S.....B..B.....S......S
S....S.....BBBB.....S......S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission06
p1 48 112
heavy 352 48
heavy 352 176
sniper 384 112

@MAP :mission07 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S...BBBB...~~~~...BBBB.....S
S..........~~~~............S
S..........~~~~............S
S....SS............SS......S
S..........................S
S..........................S
S....SS............SS......S
S..........~~~~............S
S..........~~~~............S
S...BBBB...~~~~...BBBB.....S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission07
p1 48 112
stealth 336 48
stealth 336 176
turret 384 112

@MAP :mission08 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S.....S..............S.....S
S.....S......SS......S.....S
S.....B..............B.....S
S............BB............S
S...SSSS............SSSS...S
S............BB............S
S.....B..............B.....S
S.....S......SS......S.....S
S.....S..............S.....S
S..........................S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission08
p1 48 112
sniper 368 48
heavy 368 112
stealth 368 176

@MAP :mission09 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S...SSSSSS........SSSSSS...S
S..........................S
S........B........B........S
S........B........B........S
S....~~~~..........~~~~....S
S....~~~~..........~~~~....S
S........B........B........S
S........B........B........S
S..........................S
S...SSSSSS........SSSSSS...S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission09
p1 48 112
turret 224 48
turret 224 176
heavy 384 80
sniper 384 144

@MAP :mission10 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S....B....S......S....B....S
S....B....S......S....B....S
S....B................B....S
S.........B......B.........S
S...SS....B......B....SS...S
S.........B......B.........S
S....B................B....S
S....B....S......S....B....S
S....B....S......S....B....S
S..........................S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission10
p1 48 112
sniper 384 48
sniper 384 176
stealth 320 112

@MAP :mission11 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S....SS....BBBB....SS......S
S....SS....B..B....SS......S
S..........~~~~............S
S..........~~~~............S
S...BBBB..........BBBB.....S
S..........~~~~............S
S..........~~~~............S
S....SS....B..B....SS......S
S....SS....BBBB....SS......S
S..........................S
S..........................S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission11
p1 48 112
heavy 352 48
heavy 352 176
sniper 384 112
stealth 256 112

@MAP :mission12 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S...SS...B..~~..B...SS.....S
S...SS...B..~~..B...SS.....S
S........B..~~..B..........S
S....BB............BB......S
S....BB....SSSS....BB......S
S..........SSSS............S
S....BB....SSSS....BB......S
S....BB............BB......S
S........B..~~..B..........S
S...SS...B..~~..B...SS.....S
S...SS...B..~~..B...SS.....S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :mission12
p1 48 112
heavy 368 48
heavy 368 176
sniper 384 112
stealth 288 64
turret 288 160

@MAP :versus_arena 0 0
SSSSSSSSSSSSSSSSSSSSSSSSSSSS
S..........................S
S....S.....BBBB.....S......S
S....S..............S......S
S..........~~~~............S
S....B..............B......S
S....B......SS......B......S
S...........SS.............S
S....B......SS......B......S
S....B..............B......S
S..........~~~~............S
S....S..............S......S
S....S.....BBBB.....S......S
S..........................S
SSSSSSSSSSSSSSSSSSSSSSSSSSSS

@OBJECTS :versus_arena
p1 48 112
p2 384 112

@SFX :select
wave:pulse freq:440->587 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:pulse freq:440->659->880 dur:0.14 env:arp vol:0.6

@SFX :fire
wave:noise freq:500->120 dur:0.12 env:drop vol:0.65

@SFX :ricochet
wave:pulse12 freq:880->1320 dur:0.08 env:decay vol:0.6

@SFX :brick_break
wave:noise freq:420->90 dur:0.16 env:drop vol:0.65

@SFX :mine_set
wave:triangle freq:330->220 dur:0.08 env:decay vol:0.5

@SFX :hit
wave:saw freq:220->90 dur:0.15 env:drop vol:0.7

@SFX :explode
wave:noise freq:360->55 dur:0.30 env:drop vol:0.75

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.38 env:arp vol:0.7

@MUSIC :march_bgm
# Military Brass March in Bb major (T140, 8 bars = 32 beats)
ch0 wave=pulse vol=3 T140 L8 O4 b-4. O5 c8 d4 b-4 f4. e-8 d4 c4 b-4. c8 d8 e-8 f8 d8 c2 r2 d4. e-8 f4 d4 g4. f8 e-4 d4 c8 d8 e-8 f8 g4 c4 b-2 r2
ch1 wave=saw vol=2 T140 L8 O3 b-4 f4 b-4 f4 f4 c4 f4 c4 b-4 f4 g4 d4 f4 c4 f4 c4 b-4 f4 b-4 f4 e-4 b-4 g4 d4 c4 g4 f4 c4 b-4 f4 b-2
ch2 wave=organ vol=2 T140 L8 O4 r2 f4 r4 a4 r4 f4 r4 f4 r4 b-4 r4 a4 r4 a4 r4 f4 r4 f4 r4 b-4 r4 g4 r4 e-4 r4 a4 r4 f4 r4 r2
ch3 wave=noise vol=1 T140 L16 O4 c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r c r c r c r c r c r c r r r
