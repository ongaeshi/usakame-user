config(
  title: "SHINOBI SCROLL",
  width: 320,
  height: 240,
  save_id: "shinobi_scroll",
  save_salt: "p5g61sh1"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  grav: 0.27,
  max_fall: 4.5,
  wall_slide_spd: 1.15,
  move_spd: 2.15,
  jump_vy: -4.95,
  wall_jump_vx: 2.85,
  wall_jump_vy: -4.75,
  shuriken_spd: 5.4,
  shuriken_cd: 14,
  hook_range: 78.0,
  hook_pull_spd: 4.4,
  max_hp: 4,
  inv_frames: 54
}

$acts = [
  { map: :act1, bg_map: :bg_castle, name: "ACT 1: OUTER MOAT", tint: "#2E4A7A" },
  { map: :act2, bg_map: :bg_castle, name: "ACT 2: SHOJI HALL", tint: "#4A3A78" },
  { map: :act3, bg_map: :bg_castle, name: "ACT 3: MOONLIT ROOF", tint: "#2A5868" },
  { map: :act4, bg_map: :bg_castle, name: "ACT 4: TENSHU KEEP", tint: "#6A2848" }
]

$enemies = {
  samurai: { hp: 2, spd: 0.65, range: 64.0, score: 150 },
  archer:  { hp: 1, spd: 0.0,  cd: 95,     score: 120 }
}

class TitleScene
  def initialize
    @best_sec = save_get("best_sec", 0)
    @best_scrolls = save_get("best_scrolls", 0)
    @clears = save_get("clears", 0)
    @tick = 0
    music(:shinobi_bgm, true, 0.72)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run ShinobiScene.new(0, 0, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:forest, dim: 0.55, tint: "#243C68", scroll_x: @tick * 0.25, mirror_x: true)
    # Full moon
    blend(:add)
    circfill(254, 48, 34, 10, 0.14)
    circfill(254, 48, 22, 7, 0.22)
    blend(:normal)
    circfill(254, 48, 16, 10, 0.9)

    map(:bg_castle, 0, 0, -((@tick * 0.3) % 160).to_i, 96)

    # Falling cherry/bamboo leaves
    i = 0
    while i < 14
      lx = (320 - ((@tick * (0.9 + (i % 3) * 0.3) + i * 37) % 340)).to_i
      ly = ((@tick * (0.5 + (i % 2) * 0.2) + i * 29) % 240).to_i
      pset(lx, ly, i % 2 == 0 ? 14 : 11, 0.8)
      pset(lx + 1, ly, 7, 0.5)
      i += 1
    end

    f = (@tick / 10) % 2
    spr(spr_id(:ninja, f), 42, 136, false, nil, 0.0, 2.0)
    spr(spr_id(:samurai, f), 248, 136, true, nil, 0.0, 2.0)
    spr(:scroll, 152, 148 + (sin(@tick * 0.08) * 3).to_i)

    print_text("SHINOBI SCROLL", 160, 24, 7, 16, 1.0, :center, 0, 1)
    print_text("MOONLIT CASTLE INFILTRATION", 160, 48, 10, 8, 1.0, :center, 0)

    rectfill(40, 72, 240, 56, 0, 0.78)
    rect(40, 72, 240, 56, 12, 1)
    print_text("LEFT/RIGHT : RUN & WALL SLIDE", 160, 80, 7, 8, 1.0, :center, 0)
    print_text("Z : JUMP / WALL JUMP   UP : GRAPPLE", 160, 94, 11, 8, 1.0, :center, 0)
    print_text("X : THROW SHURIKEN (BREAK SHOJI)", 160, 108, 10, 8, 1.0, :center, 0)

    best_s = @best_sec > 0 ? "#{@best_sec}s" : "--"
    rectfill(52, 174, 216, 20, 0, 0.78)
    rect(52, 174, 216, 20, 5, 1)
    print_text("CLEARS:#{@clears}  BEST:#{best_s}  SCROLLS:#{@best_scrolls}/12", 160, 180, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO START", 160, 208, 10, 8, pulse, :center, 0)
  end
end

class ShinobiScene
  def initialize(act_idx, score, scrolls_total, elapsed_frames)
    @act_idx = act_idx
    @score = score
    @scrolls_total = scrolls_total
    @elapsed = elapsed_frames
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @hitstop = 0
    @shake = 0.0
    @flash = 0.0
    @banner_t = 90
    @clear_t = 0
    @dead_t = 0
    load_act(@act_idx)
  end

  def load_act(idx)
    act = $acts[idx]
    map_use(act[:map])
    map_reset(act[:map])
    sz = map_size
    @mw = sz[0]
    @mh = sz[1]
    @ww = @mw * @ts
    @wh = @mh * @ts

    spawns = mfind(:spawn)
    if spawns.size > 0
      sp = spawns[0]
      @px = (sp[0] * @ts).to_f
      @py = (sp[1] * @ts).to_f
      mdel(sp[0], sp[1])
    else
      @px = 32.0
      @py = 160.0
    end

    @vx = 0.0
    @vy = 0.0
    @flip = false
    @on_ground = false
    @wall_dir = 0
    @coyote = 0
    @hp = $cfg[:max_hp]
    @inv = 0
    @shot_cd = 0
    @hook_target = nil
    @hook_active = false
    @hook_x = 0.0
    @hook_y = 0.0

    @shurikens = []
    @arrows = []
    @foes = []
    @scrolls = []
    @particles = []
    @popups = []
    @trails = []

    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      ot = o[:type].to_sym
      if ot == :samurai
        spec = $enemies[:samurai]
        @foes << {
          kind: :samurai, x: o[:x].to_f, y: o[:y].to_f,
          vx: spec[:spd], hp: spec[:hp], flip: false,
          flash: 0, home_x: o[:x].to_f, cd: 0
        }
      elsif ot == :archer
        spec = $enemies[:archer]
        @foes << {
          kind: :archer, x: o[:x].to_f, y: o[:y].to_f,
          vx: 0.0, hp: spec[:hp], flip: true,
          flash: 0, home_x: o[:x].to_f, cd: 30 + (i * 17) % 50
        }
      elsif ot == :scroll
        @scrolls << { x: o[:x].to_f, y: o[:y].to_f, taken: false }
      end
      i += 1
    end

    @hooks = mfind(:hook)
    @torches = mfind(:lantern)
    @cam_x = (@px - @w * 0.4).clamp(0.0, (@ww - @w).clamp(0, 9999).to_f)
    @cam_y = (@py - @h * 0.55).clamp(0.0, (@wh - @h).clamp(0, 9999).to_f)
    @banner_t = 90
  end

  def solid_tile?(cx, cy)
    return true if cx < 0 || cx >= @mw || cy < 0 || cy >= @mh
    t = mget(cx, cy)
    return false if t.nil?
    t == spr_id(:wall) || t == spr_id(:roof) || t == spr_id(:shoji)
  end

  def update
    @tick += 1
    @banner_t -= 1 if @banner_t > 0
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1
    @flash *= 0.82 if @flash > 0.02

    if @dead_t > 0
      @dead_t -= 1
      if @dead_t == 0
        load_act(@act_idx)
      end
      return
    end

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        if @act_idx + 1 < $acts.size
          run ShinobiScene.new(@act_idx + 1, @score, @scrolls_total, @elapsed)
        else
          sec = (@elapsed / 60.0).ceil
          best = save_get("best_sec", 0)
          save_set("best_sec", sec) if best == 0 || sec < best
          bs = save_get("best_scrolls", 0)
          save_set("best_scrolls", @scrolls_total) if @scrolls_total > bs
          save_set("clears", save_get("clears", 0) + 1)
          run ResultScene.new(@score, @scrolls_total, sec)
        end
      end
      return
    end

    @elapsed += 1
    if @hitstop > 0
      @hitstop -= 1
      return
    end

    update_player
    update_shurikens
    update_arrows
    update_foes
    update_scrolls
    update_particles
    update_popups

    target_cx = (@px + 8 - @w * 0.42).clamp(0.0, (@ww - @w).clamp(0, 9999).to_f)
    target_cy = (@py + 8 - @h * 0.55).clamp(0.0, (@wh - @h).clamp(0, 9999).to_f)
    @cam_x += (target_cx - @cam_x) * 0.16
    @cam_y += (target_cy - @cam_y) * 0.14
  end

  def find_nearest_hook
    pxc = @px + 8
    pyc = @py + 8
    best = nil
    best_d = $cfg[:hook_range]
    i = 0
    while i < @hooks.size
      cell = @hooks[i]
      hx = cell[0] * @ts + 8.0
      hy = cell[1] * @ts + 8.0
      dx = hx - pxc
      dy = hy - pyc
      d = sqrt(dx * dx + dy * dy)
      if d < best_d && hy < pyc + 12
        best_d = d
        best = [hx, hy]
      end
      i += 1
    end
    best
  end

  def update_player
    @inv -= 1 if @inv > 0
    @shot_cd -= 1 if @shot_cd > 0
    @coyote -= 1 if @coyote > 0

    move_spd = $cfg[:move_spd]
    dir = 0
    dir -= 1 if btn(:left)
    dir += 1 if btn(:right)
    @flip = (dir < 0) if dir != 0

    @hook_target = find_nearest_hook

    if btn(:up) && @hook_target && !@hook_active
      @hook_active = true
      @hook_x = @hook_target[0]
      @hook_y = @hook_target[1]
      sfx(:grapple)
    end

    if @hook_active
      if !btn(:up) || btnp(1)
        @hook_active = false
        @vy = $cfg[:jump_vy] * 0.85 if btnp(1)
      else
        dx = @hook_x - (@px + 8)
        dy = @hook_y - (@py + 8)
        dist = sqrt(dx * dx + dy * dy)
        if dist < 12.0
          @hook_active = false
          @vy = -3.4
        else
          pull = $cfg[:hook_pull_spd]
          @vx = (dx / dist) * pull
          @vy = (dy / dist) * pull
          if (@tick % 2) == 0
            @trails << { x: @px, y: @py, flip: @flip, t: 8 }
          end
        end
      end
    else
      if dir != 0
        @vx += (dir * move_spd - @vx) * 0.35
      else
        @vx *= @on_ground ? 0.65 : 0.85
      end

      @vy += $cfg[:grav]
      if @wall_dir != 0 && !@on_ground && @vy > $cfg[:wall_slide_spd]
        @vy = $cfg[:wall_slide_spd]
        if (@tick % 4) == 0
          @particles << { x: @px + (@wall_dir > 0 ? 14 : 2), y: @py + 12, vx: -@wall_dir * 0.4, vy: -0.4, col: 6, t: 10, max_t: 10 }
        end
      end
      @vy = $cfg[:max_fall] if @vy > $cfg[:max_fall]

      if btnp(1)
        if @on_ground || @coyote > 0
          @vy = $cfg[:jump_vy]
          @on_ground = false
          @coyote = 0
          spawn_dust(@px + 8, @py + 15, 4)
          sfx(:jump)
        elsif @wall_dir != 0
          @vx = -@wall_dir * $cfg[:wall_jump_vx]
          @vy = $cfg[:wall_jump_vy]
          @flip = (@wall_dir > 0)
          @wall_dir = 0
          spawn_dust(@px + 8, @py + 10, 5)
          sfx(:wall_jump)
        end
      end
    end

    if btnp(2) && @shot_cd == 0
      @shot_cd = $cfg[:shuriken_cd]
      svx = (@flip ? -1.0 : 1.0) * $cfg[:shuriken_spd]
      @shurikens << { x: @px + 8, y: @py + 7, vx: svx, vy: 0.0, t: 55 }
      sfx(:shuriken)
    end

    move_and_collide

    # Trail update
    i = @trails.size - 1
    while i >= 0
      @trails[i][:t] -= 1
      @trails.delete_at(i) if @trails[i][:t] <= 0
      i -= 1
    end

    # Check hazards & goal
    cx = ((@px + 8) / @ts).to_i
    cy = ((@py + 10) / @ts).to_i
    if cx >= 0 && cx < @mw && cy >= 0 && cy < @mh
      tile = mget(cx, cy)
      if tile == spr_id(:spike)
        hurt_player(1)
      elsif tile == spr_id(:goal)
        @clear_t = 55
        @score += 500
        sfx(:act_clear)
        @popups << { x: @px + 8, y: @py - 10, txt: "ACT CLEAR!", col: 10, t: 55 }
      end
    end
    if @py > @wh + 16
      hurt_player(99)
    end
  end

  def move_and_collide
    ts = @ts
    # Horizontal
    nx = @px + @vx
    x0 = (nx + 3).to_i / ts
    x1 = (nx + 12).to_i / ts
    y0 = (@py + 2).to_i / ts
    y1 = (@py + 14).to_i / ts
    hit_x = false
    ty = y0
    while ty <= y1
      tx = x0
      while tx <= x1
        if solid_tile?(tx, ty)
          hit_x = true
          break
        end
        tx += 1
      end
      break if hit_x
      ty += 1
    end

    @wall_dir = 0
    if hit_x
      if @vx > 0
        @px = (x1 * ts - 13).to_f
        @wall_dir = 1 if btn(:right)
      elsif @vx < 0
        @px = ((x0 + 1) * ts - 3).to_f
        @wall_dir = -1 if btn(:left)
      end
      @vx = 0.0
      @hook_active = false
    else
      @px = nx.clamp(0.0, (@ww - 16).to_f)
    end

    # Check adjacent wall for wall-slide even if vx == 0
    if !@on_ground && @wall_dir == 0
      if btn(:right) && (solid_tile?((@px + 14).to_i / ts, (@py + 4).to_i / ts) || solid_tile?((@px + 14).to_i / ts, (@py + 12).to_i / ts))
        @wall_dir = 1
      elsif btn(:left) && (solid_tile?((@px + 1).to_i / ts, (@py + 4).to_i / ts) || solid_tile?((@px + 1).to_i / ts, (@py + 12).to_i / ts))
        @wall_dir = -1
      end
    end

    # Vertical
    ny = @py + @vy
    x0 = (@px + 3).to_i / ts
    x1 = (@px + 12).to_i / ts
    y0 = (ny + 1).to_i / ts
    y1 = (ny + 15).to_i / ts
    hit_y = false
    was_ground = @on_ground
    @on_ground = false
    ty = y0
    while ty <= y1
      tx = x0
      while tx <= x1
        if solid_tile?(tx, ty)
          hit_y = true
          break
        end
        tx += 1
      end
      break if hit_y
      ty += 1
    end

    if hit_y
      if @vy > 0
        @py = (y1 * ts - 15).to_f
        @on_ground = true
        @coyote = 6
        spawn_dust(@px + 8, @py + 15, 3) if !was_ground && @vy > 2.2
      elsif @vy < 0
        @py = ((y0 + 1) * ts - 1).to_f
      end
      @vy = 0.0
      @hook_active = false
    else
      @py = ny
      @coyote = 6 if was_ground && @vy >= 0
    end
  end

  def hurt_player(dmg)
    return if @inv > 0 || @dead_t > 0 || @clear_t > 0
    @hp -= dmg
    @inv = $cfg[:inv_frames]
    @hitstop = 4
    @shake = 5.0
    @flash = 0.45
    @vy = -3.2
    sfx(:hit)
    if @hp <= 0
      @hp = 0
      @dead_t = 45
      spawn_sparks(@px + 8, @py + 8, 8, 12)
      sfx(:gameover)
    end
  end

  def update_shurikens
    ts = @ts
    i = @shurikens.size - 1
    while i >= 0
      s = @shurikens[i]
      s[:x] += s[:vx]
      s[:t] -= 1
      tx = (s[:x] / ts).to_i
      ty = (s[:y] / ts).to_i
      rm = s[:t] <= 0 || tx < 0 || tx >= @mw || ty < 0 || ty >= @mh
      if !rm
        tile = mget(tx, ty)
        if tile == spr_id(:shoji)
          mdel(tx, ty)
          spawn_sparks(tx * ts + 8, ty * ts + 8, 7, 8)
          sfx(:shoji_break)
          @shake = 2.5 if @shake < 2.5
          @score += 30
          rm = true
        elsif tile == spr_id(:wall) || tile == spr_id(:roof)
          spawn_sparks(s[:x], s[:y], 10, 4)
          sfx(:hit, -1, 0.35, 1.5)
          rm = true
        end
      end

      if !rm
        j = 0
        while j < @foes.size
          f = @foes[j]
          if f[:hp] > 0 && (s[:x] - (f[:x] + 8)).abs < 10 && (s[:y] - (f[:y] + 8)).abs < 10
            f[:hp] -= 1
            f[:flash] = 6
            @hitstop = 2
            @shake = 2.2 if @shake < 2.2
            spawn_sparks(s[:x], s[:y], 8, 6)
            sfx(:hit, -1, 0.85, 1.15)
            if f[:hp] <= 0
              pts = $enemies[f[:kind]][:score]
              @score += pts
              spawn_sparks(f[:x] + 8, f[:y] + 8, 8, 12)
              @popups << { x: f[:x] + 8, y: f[:y] - 4, txt: "+#{pts}", col: 10, t: 30 }
              sfx(:explode, -1, 0.7)
            end
            rm = true
            break
          end
          j += 1
        end
      end
      @shurikens.delete_at(i) if rm
      i -= 1
    end
  end

  def update_arrows
    ts = @ts
    i = @arrows.size - 1
    while i >= 0
      a = @arrows[i]
      a[:x] += a[:vx]
      a[:t] -= 1
      tx = (a[:x] / ts).to_i
      ty = (a[:y] / ts).to_i
      rm = a[:t] <= 0 || solid_tile?(tx, ty)
      if !rm && (a[:x] - (@px + 8)).abs < 8 && (a[:y] - (@py + 8)).abs < 9
        hurt_player(1)
        rm = true
      end
      @arrows.delete_at(i) if rm
      i -= 1
    end
  end

  def update_foes
    ts = @ts
    i = @foes.size - 1
    while i >= 0
      f = @foes[i]
      if f[:hp] <= 0
        @foes.delete_at(i)
        i -= 1
        next
      end
      f[:flash] -= 1 if f[:flash] > 0
      if f[:kind] == :samurai
        nx = f[:x] + f[:vx]
        ahead_x = (nx + (f[:vx] > 0 ? 14 : 2)).to_i / ts
        foot_y = (f[:y] + 17).to_i / ts
        body_y = (f[:y] + 8).to_i / ts
        if solid_tile?(ahead_x, body_y) || !solid_tile?(ahead_x, foot_y) || (nx - f[:home_x]).abs > $enemies[:samurai][:range]
          f[:vx] = -f[:vx]
        else
          f[:x] = nx
        end
        f[:flip] = (f[:vx] < 0)
      elsif f[:kind] == :archer
        f[:flip] = (@px < f[:x])
        f[:cd] -= 1
        if f[:cd] <= 0
          f[:cd] = $enemies[:archer][:cd]
          if (@px - f[:x]).abs < 180 && (@py - f[:y]).abs < 64
            dir = f[:flip] ? -1.0 : 1.0
            @arrows << { x: f[:x] + 8 + dir * 6, y: f[:y] + 8, vx: dir * 3.1, t: 90 }
            sfx(:arrow)
          end
        end
      end

      if (f[:x] - @px).abs < 11 && (f[:y] - @py).abs < 12
        hurt_player(1)
      end
      i -= 1
    end
  end

  def update_scrolls
    i = 0
    while i < @scrolls.size
      sc = @scrolls[i]
      if !sc[:taken] && (sc[:x] - @px).abs < 13 && (sc[:y] - @py).abs < 13
        sc[:taken] = true
        @scrolls_total += 1
        @score += 300
        @hp = (@hp + 1).clamp(0, $cfg[:max_hp])
        spawn_sparks(sc[:x] + 8, sc[:y] + 8, 10, 10)
        @popups << { x: sc[:x] + 8, y: sc[:y] - 6, txt: "SCROLL +300", col: 10, t: 36 }
        sfx(:scroll_get)
      end
      i += 1
    end
  end

  def spawn_dust(x, y, n)
    i = 0
    while i < n
      @particles << { x: x + (rand - 0.5) * 6, y: y, vx: (rand - 0.5) * 1.2, vy: -rand * 0.9, col: 6, t: 12, max_t: 12 }
      i += 1
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.8 + rand * 2.2
      @particles << { x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 16, max_t: 16 }
      i += 1
    end
  end

  def update_particles
    i = @particles.size - 1
    while i >= 0
      p = @particles[i]
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:t] -= 1
      @particles.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def update_popups
    i = @popups.size - 1
    while i >= 0
      p = @popups[i]
      p[:y] -= 0.45
      p[:t] -= 1
      @popups.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def draw
    act = $acts[@act_idx]
    cls(0)
    bg(:forest, dim: 0.62, tint: act[:tint], scroll_x: @cam_x * 0.2, mirror_x: true)

    # Parallax castle silhouette background layer
    map(act[:bg_map], 0, 0, -(@cam_x * 0.45).to_i % 320, 48)
    map(act[:bg_map], 0, 0, (-(@cam_x * 0.45).to_i % 320) + 320, 48)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    cx = @cam_x.to_i + sx_off
    cy = @cam_y.to_i + sy_off

    camera(cx, cy)
    map(act[:map], 0, 0, 0, 0)

    # Hook target indicator
    if @hook_target && !@hook_active
      circ(@hook_target[0], @hook_target[1], 7 + (sin(@tick * 0.2) * 2).to_i, 10, 0.85)
    end
    if @hook_active
      line(@px + 8, @py + 8, @hook_x, @hook_y, 7, 2)
    end

    # Scrolls
    i = 0
    while i < @scrolls.size
      sc = @scrolls[i]
      if !sc[:taken]
        bob = (sin(@tick * 0.1 + i) * 2.5).to_i
        spr(:scroll, sc[:x], sc[:y] + bob)
      end
      i += 1
    end

    # Foes
    ef = (@tick / 12) % 2
    i = 0
    while i < @foes.size
      f = @foes[i]
      if f[:flash] > 0 && (f[:flash] % 2) == 0
        spr(spr_id(f[:kind], ef), f[:x], f[:y], f[:flip], 2)
      else
        spr(spr_id(f[:kind], ef), f[:x], f[:y], f[:flip])
      end
      i += 1
    end

    # Trails
    i = 0
    while i < @trails.size
      tr = @trails[i]
      spr(spr_id(:ninja, 0), tr[:x], tr[:y], tr[:flip], nil, 0.0, 1.0, tr[:t] / 12.0)
      i += 1
    end

    # Player
    if @dead_t == 0 && (@inv == 0 || (@inv % 4) < 2)
      pf = @on_ground ? ((@vx.abs > 0.2) ? ((@tick / 6) % 2) : 0) : 1
      spr(spr_id(:ninja, pf), @px, @py, @flip)
    end

    # Shurikens & Arrows
    i = 0
    while i < @shurikens.size
      s = @shurikens[i]
      spr(:shuriken, s[:x] - 4, s[:y] - 4, false, nil, (@tick * 28) % 360)
      i += 1
    end
    i = 0
    while i < @arrows.size
      a = @arrows[i]
      spr(:arrow, a[:x] - 4, a[:y] - 4, a[:vx] < 0)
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
    camera()

    # Moonlit :gpu lightmap
    render_to(@light_surf) do
      cls(1, 0.42)
      blend(:erase)
      circfill(@px + 8 - cx, @py + 8 - cy, 56, 7, 0.92)
      i = 0
      while i < @torches.size
        tc = @torches[i]
        tx = tc[0] * @ts + 8 - cx
        ty = tc[1] * @ts + 8 - cy
        if tx > -60 && tx < @w + 60
          r = 38 + (sin(@tick * 0.15 + i) * 3).to_i
          circfill(tx, ty, r, 7, 0.85)
        end
        i += 1
      end
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0, 1.0, :mul)

    if @flash > 0.02
      rectfill(0, 0, @w, @h, 8, @flash)
    end

    # HUD
    rectfill(0, 0, @w, 18, 0, 0.72)
    i = 0
    while i < $cfg[:max_hp]
      spr(i < @hp ? :heart_on : :heart_off, 6 + i * 11, 5)
      i += 1
    end
    print_text(act[:name], 160, 5, 7, 8, 1.0, :center, 0)
    print_text("SCR:#{@scrolls_total}  #{@score}", 314, 5, 10, 8, 1.0, :right, 0)

    if @banner_t > 0
      a = (@banner_t / 25.0).clamp(0.0, 1.0)
      rectfill(50, 96, 220, 28, 0, 0.8 * a)
      rect(50, 96, 220, 28, 10, 1, a)
      print_text(act[:name], 160, 106, 10, 8, a, :center, 0)
    end
  end
end

class ResultScene
  def initialize(score, scrolls, sec)
    @score = score
    @scrolls = scrolls
    @sec = sec
    @tick = 0
    music(:shinobi_bgm, true, 0.6)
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
    bg(:city, dim: 0.55, tint: "#304880", scroll_x: @tick * 0.2, mirror_x: true)
    print_text("MISSION COMPLETE!", 160, 42, 10, 16, 1.0, :center, 0, 1)
    rectfill(54, 80, 212, 86, 0, 0.82)
    rect(54, 80, 212, 86, 10, 1)
    print_text("SCORE       : #{@score}", 160, 94, 7, 8, 1.0, :center, 0)
    print_text("SCROLLS     : #{@scrolls} / 12", 160, 114, 11, 8, 1.0, :center, 0)
    print_text("CLEAR TIME  : #{@sec} SEC", 160, 134, 12, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 192, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #121528  # Night outline
3: #1E463A  # Pine shadow
B: #38885C  # Pine mid
8: #D82848  # Crimson scarf
C: #3A68B8  # Moonlit steel
D: #689CE8  # Steel highlight

@PALETTE 2
1: #181426
4: #6A442C  # Castle wood
9: #B87848  # Wood highlight
5: #404458  # Stone shadow
6: #7A829C  # Stone mid
7: #D0D8E8  # Stone highlight

@SPRITE :ninja 16x16 pal:1
.....111111.....
....11111111....
...111FFFF111...
...111F0F0111...
...1888888881...
..88111111118...
.8..111CC111....
....11CCCC11....
...1111111111...
....111..111....
....11....11....
...11......11...
................
................
................
................
---
.....111111.....
....11111111....
...111FFFF111...
...111F0F0111...
...1888888881...
.88.111111118...
....111CC111....
....11CCCC11....
...1111111111...
.....11..11.....
....11....11....
....11.....11...
................
................
................
................

@SPRITE :samurai 16x16 pal:1
....A.1111.A....
...AA188881AA...
....11111111....
...111FFFF111...
...1110FF0111...
...1888888881...
..1881CCCC1881..
..181CCCCCC181..
...1111111111...
....111..111....
....11....11....
...11......11...
................
................
................
................
---
....A.1111.A....
...AA188881AA...
....11111111....
...111FFFF111...
...1110FF0111...
...1888888881...
..1881CCCC1881..
..181CCCCCC181..
...1111111111...
.....11..11.....
....11....11....
....11.....11...
................
................
................
................

@SPRITE :archer 16x16 pal:1
....11111111....
...111CCCC111...
...111FFFF111...
...1110FF0111...
...1333333331...
..41333333331...
.4..13333331....
.4..11111111....
..4..11..11.....
.....11..11.....
....11....11....
................
................
................
................
................

@SPRITE :wall 16x16 pal:2
1111111111111111
1777776177777761
1666665166666651
1555555155555551
1111111111111111
1777177777617771
1666166666516661
1555155555515551
1111111111111111
1777776177777761
1666665166666651
1555555155555551
1111111111111111
1666166666516661
1555155555515551
1111111111111111

@SPRITE :roof 16x16 pal:2
1111111111111111
1777177717771771
1CCC1CCC1CCC1CC1
1111111111111111
1999999999999991
1444444444444441
1111111111111111
................
................
................
................
................
................
................
................
................

@SPRITE :shoji 16x16 pal:2
1444444444444441
1477774777747741
1477774777747741
1444444444444441
1477774777747741
1477774777747741
1444444444444441
1477774777747741
1477774777747741
1444444444444441
1477774777747741
1477774777747741
1444444444444441
1477774777747741
1477774777747741
1444444444444441

@SPRITE :spike 16x16 pal:2
................
................
................
................
................
................
..1..........1..
..17........17..
.1761..1...1761.
.1761..17..1761.
17651.176117651.
17651.176117651.
176511765117651.
1444444444444441
1444444444444441
1111111111111111

@SPRITE :hook 16x16 pal:2
.....111111.....
....1AAAAAA1....
...1AA7777AA1...
...1A711117A1...
...1A71..17A1...
...1AA1111AA1...
....1AAAAAA1....
.....111111.....
................
................
................
................
................
................
................
................

@SPRITE :lantern 16x16 pal:2
......1111......
.....144441.....
....14AAAA41....
....14A77A41....
....14A99A41....
....14AAAA41....
.....144441.....
......1111......
.......11.......
.......11.......
................
................
................
................
................
................

@SPRITE :goal 16x16 pal:2
1888888888888881
1877777777777781
.18888888888881.
..1441....1441..
..1441....1441..
.18888888888881.
..1441....1441..
..1441....1441..
..1441....1441..
..1441....1441..
..1441....1441..
..1441....1441..
..1441....1441..
..1441....1441..
.111111..111111.
................

@SPRITE :bg_tower 16x16 pal:2
.....111111.....
....15555551....
...1556666551...
..155555555551..
.11111111111111.
...1555115551...
...1555115551...
...1555555551...
..111111111111..
..155555555551..
..155115511551..
..155555555551..
..155555555551..
..155555555551..
..155555555551..
..111111111111..

@SPRITE :scroll 16x16 pal:1
....11111111....
...1AAAAAAAA1...
...1A777777A1...
....11111111....
....1FFFFFF1....
....1F1111F1....
....1FFFFFF1....
....1F1111F1....
....1FFFFFF1....
....11111111....
...1AAAAAAAA1...
...1A999999A1...
....11111111....
................
................
................

@SPRITE :shuriken 8x8
...11...
..1761..
11166111
17611671
16611661
11166111
..1671..
...11...

@SPRITE :arrow 8x8
........
.....1..
1111111.
17777771
1111111.
.....1..
........
........

@SPRITE :heart_on 8x8
.11..11.
18811881
18788881
18888881
.188881.
..1881..
...11...
........

@SPRITE :heart_off 8x8
.11..11.
15511551
15555551
15555551
.155551.
..1551..
...11...
........

@SPRITE :spawn 8x8
........
........
........
........
........
........
........
........

@MAP :bg_castle 0 0
B = :bg_tower
....................
..B.....B.......B...
..B.....B.......B...
..B..B..B...B...B...
..B..B..B...B...B...
BBBBBBBBBBBBBBBBBBBB

@MAP :act1 0 0
W = :wall
R = :roof
S = :shoji
^ = :spike
H = :hook
L = :lantern
G = :goal
P = :spawn

WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
W.........H........H.........H.........W
W......................................W
W..............L.......L...............W
W........RRRR.....RRRR.....RRRR........W
W........S.....................S.......W
W........S.....................S.......W
W....P...S....L........H.......S....G..W
WWWWWW...WWWWWW.......WWWWWW...WWWWWWWWW
W......................................W
W.....^^^......^^^.........^^^.........W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :act1
samurai 224 128
archer 400 64
scroll 192 64
scroll 384 64
scroll 544 128

@MAP :act2 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
W.....H........H........H........H.....W
W......................................W
W..........S.......S.......S...........W
W......RRRRRRRRRRRRRRRRRRRRRRRR........W
W..........S.......S.......S...........W
W..L.......S..L....S...L...S........L..W
W..P.......S.......S.......S........G..W
WWWWWWW....WWWW....WWWW....WWWW..WWWWWWW
W..........S.......S.......S...........W
W.......^^^.....^^^.....^^^............W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :act2
samurai 240 128
samurai 368 128
archer 304 64
scroll 208 64
scroll 336 64
scroll 464 64

@MAP :act3 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
W.....H.......H.......H.......H........W
W......................................W
W.........RRRR....RRRR....RRRR.........W
W....L.................................W
W..RRRR.......................L........W
W.............................S.....G..W
W..P..........................S..WWWWWWW
WWWWWW....^^^^........^^^^....S........W
W........WWWWWW......WWWWWW............W
W......................................W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :act3
archer 192 48
samurai 320 48
archer 416 48
scroll 176 48
scroll 336 48
scroll 480 48

@MAP :act4 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
W....H......H......H......H......H.....W
W......................................W
W.......S.......RRRR.......S...........W
W.......S..................S...........W
W...L...S...L........L.....S...L.......W
W.......S..................S........G..W
W..P....S..................S.....WWWWWWW
WWWWWW..WWWW....WWWW....WWWW...........W
W...............S......................W
W......^^^^.....S.....^^^^.............W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW
W......................................W
WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :act4
samurai 160 128
archer 272 48
samurai 368 128
archer 480 48
scroll 272 112
scroll 416 48
scroll 544 112

@SFX :select
wave:pulse12 freq:660->880 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:pulse12 freq:587->880->1175 dur:0.14 env:decay vol:0.65

@SFX :jump
wave:pulse12 freq:294->587 dur:0.12 env:decay vol:0.55

@SFX :wall_jump
wave:pulse12 freq:392->784 dur:0.11 env:decay vol:0.55

@SFX :grapple
wave:phaser freq:440->988 dur:0.14 env:attack vol:0.55

@SFX :shuriken
wave:noise freq:1800->600 dur:0.07 env:decay vol:0.45

@SFX :shoji_break
wave:noise freq:700->180 dur:0.14 env:drop vol:0.6

@SFX :arrow
wave:pulse freq:880->440 dur:0.08 env:decay vol:0.4

@SFX :scroll_get
wave:organ freq:587->784->1175 dur:0.22 env:arp vol:0.65

@SFX :hit
wave:saw freq:220->90 dur:0.16 env:drop vol:0.7

@SFX :explode
wave:noise freq:360->65 dur:0.26 env:drop vol:0.75

@SFX :act_clear
wave:organ freq:523->659->784->1046 dur:0.35 env:arp vol:0.7

@SFX :gameover
wave:saw freq:330->165->110 dur:0.45 env:drop vol:0.7

@MUSIC :shinobi_bgm
# Japanese Miyako-bushi / Yo-nuki scale (E, F, A, B, C, E) - 8 bars @ T156 (64 eighth notes)
ch0 wave=pulse12 vol=4 T156 L8 O5 e4. f8 e4 r4 a4. b8 c4 b4 a4. f8 e4 r4 f8 e8 c8 b8 O4 a2 O5 e4. f8 e4 a4 b4. c8 b4 a4 f8 e8 c8 e8 f4 a4 b4. r8 e2
ch1 wave=tri vol=3 T156 L8 O3 a4 e4 a4 e4 a4 e4 a4 e4 f4 c4 f4 c4 e4 b4 e4 b4 a4 e4 a4 e4 f4 c4 d4 a4 e4 b4 e4 b4 a4 e4 a2
ch2 wave=organ vol=2 T156 L8 O4 r2 c4 r4 e4. r8 a4 e4 r2 c4 r4 d4 r4 c2 r2 c4 r4 f4. r8 e4 r4 d4 r4 c4 r4 e4. r8 c2
ch3 wave=noise vol=1 T156 L16 O4 c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r c r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r c r c r c r c r r r
