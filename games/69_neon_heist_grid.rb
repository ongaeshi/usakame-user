config(
  title: "NEON HEIST GRID",
  width: 320,
  height: 240,
  save_id: "neon_heist_grid",
  save_salt: "p5g69nh9"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  ox: 16,
  oy: 24,
  cols: 18,
  rows: 12,
  move_spd: 1.55,
  dash_spd: 3.4,
  dash_frames: 10,
  dash_cd: 38,
  vision_len: 68.0,
  vision_fov: 0.42
}

$floors = [
  { map: :floor1, name: "F1: LOBBY ACCESS",    tint: "#284878" },
  { map: :floor2, name: "F2: VENTILATION",     tint: "#285868" },
  { map: :floor3, name: "F3: LASER ARCHIVE",   tint: "#583068" },
  { map: :floor4, name: "F4: CAMERA HUB",      tint: "#384878" },
  { map: :floor5, name: "F5: SERVER WING",     tint: "#286058" },
  { map: :floor6, name: "F6: TWIN TERMINALS",  tint: "#683058" },
  { map: :floor7, name: "F7: SECURITY CORE",   tint: "#702848" },
  { map: :floor8, name: "F8: MASTER VAULT",    tint: "#882038" }
]

class TitleScene
  def initialize
    @ghosts = save_get("ghosts", 0)
    @intel = save_get("best_intel", 0)
    @clears = save_get("clears", 0)
    @tick = 0
    music(:jazz_bgm, true, 0.7)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run HeistScene.new(0, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:cyber, dim: 0.52, tint: "#3068A8", scroll_x: @tick * 0.25, mirror_x: true)

    f = (@tick / 12) % 2
    spr(spr_id(:thief, f), 54, 144, false, nil, 0.0, 2.0)
    spr(:terminal, 152, 148)
    spr(spr_id(:guard, f), 240, 144, true, nil, 0.0, 2.0)

    print_text("NEON HEIST GRID", 160, 20, 12, 16, 1.0, :center, 0, 1)
    print_text("CYBER STEALTH & TERMINAL HACK", 160, 44, 10, 8, 1.0, :center, 0)

    rectfill(32, 66, 256, 56, 0, 0.8)
    rect(32, 66, 256, 56, 12, 1)
    print_text("ARROWS : SNEAK (USE DUCTS TO HIDE)", 160, 74, 7, 8, 1.0, :center, 0)
    print_text("Z : HACK TERMINAL / OPEN VAULT", 160, 88, 11, 8, 1.0, :center, 0)
    print_text("X : PHASE DASH   R : RETRY FLOOR", 160, 102, 14, 8, 1.0, :center, 0)

    rectfill(44, 174, 232, 20, 0, 0.8)
    rect(44, 174, 232, 20, 5, 1)
    print_text("CLEARS:#{@clears}  GHOST:#{@ghosts}/8  INTEL:#{@intel}/8", 160, 180, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO INFILTRATE", 160, 208, 10, 8, pulse, :center, 0)
  end
end

class HeistScene
  def initialize(floor_idx, intel_total, ghosts)
    @floor_idx = floor_idx
    @intel_total = intel_total
    @ghosts = ghosts
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @cols = $cfg[:cols]
    @rows = $cfg[:rows]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @alert_t = 0
    @clear_t = 0
    @caught_t = 0
    @particles = []
    @popups = []
    load_floor(@floor_idx)
  end

  def load_floor(idx)
    fl = $floors[idx]
    map_use(fl[:map])
    map_reset(fl[:map])
    music(:jazz_bgm, true, 0.7)

    sp = mfind(:spawn)
    if sp.size > 0
      @px = (sp[0][0] * @ts).to_f
      @py = (sp[0][1] * @ts).to_f
      mdel(sp[0][0], sp[0][1])
    else
      @px = 16.0
      @py = 16.0
    end

    @flip = false
    @dir_x = 1
    @dir_y = 0
    @dash_t = 0
    @dash_cd = 0
    @alerted = false
    @alert_t = 0

    @guards = []
    @cameras = []
    @intels = []
    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      ot = o[:type].to_sym
      if ot == :guard
        @guards << {
          x: o[:x].to_f, y: o[:y].to_f,
          ang: 0.0, dir: i % 4, spd: 0.75, turn_t: 0
        }
      elsif ot == :camera
        @cameras << {
          x: o[:x].to_f, y: o[:y].to_f,
          base_ang: (i % 2 == 0) ? 1.57 : 3.14, phase: i * 0.9, ang: 1.57
        }
      elsif ot == :data
        @intels << { x: o[:x].to_f, y: o[:y].to_f, taken: false }
      end
      i += 1
    end
  end

  def solid_for_player?(cx, cy)
    return true if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    t == spr_id(:wall) || t == spr_id(:terminal) || t == spr_id(:terminal_off)
  end

  def solid_for_guard?(cx, cy)
    return true if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    t == spr_id(:wall) || t == spr_id(:duct) || t == spr_id(:laser) || t == spr_id(:terminal)
  end

  def wall_for_vision?(wx, wy)
    cx = (wx / @ts).to_i
    cy = (wy / @ts).to_i
    return true if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    t == spr_id(:wall)
  end

  def build_cone(ox_w, oy_w, ang, len, fov)
    pts = [[@ox + ox_w, @oy + oy_w]]
    steps = 8
    i = 0
    while i <= steps
      a = ang - fov + (fov * 2.0 * i / steps)
      d = 4.0
      hx = ox_w
      hy = oy_w
      while d <= len
        tx = ox_w + cos(a) * d
        ty = oy_w + sin(a) * d
        break if wall_for_vision?(tx, ty)
        hx = tx
        hy = ty
        d += 6.0
      end
      pts << [@ox + hx, @oy + hy]
      i += 1
    end
    pts
  end

  def in_cone?(ox_w, oy_w, ang, len, fov, tx, ty)
    dx = tx - ox_w
    dy = ty - oy_w
    dist = sqrt(dx * dx + dy * dy)
    return false if dist > len
    ta = atan2(dy, dx)
    diff = (ta - ang)
    diff -= Math::PI * 2 while diff > Math::PI
    diff += Math::PI * 2 while diff < -Math::PI
    return false if diff.abs > fov
    # Raycheck wall occlusion
    d = 6.0
    while d < dist
      return false if wall_for_vision?(ox_w + cos(ta) * d, oy_w + sin(ta) * d)
      d += 6.0
    end
    true
  end

  def update
    @tick += 1
    update_particles
    update_popups

    if @caught_t > 0
      @caught_t -= 1
      load_floor(@floor_idx) if @caught_t == 0
      return
    end

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        @ghosts += 1 unless @alerted
        if @floor_idx + 1 < $floors.size
          run HeistScene.new(@floor_idx + 1, @intel_total, @ghosts)
        else
          save_set("clears", save_get("clears", 0) + 1)
          bg_g = save_get("ghosts", 0)
          save_set("ghosts", @ghosts) if @ghosts > bg_g
          bi = save_get("best_intel", 0)
          save_set("best_intel", @intel_total) if @intel_total > bi
          run ResultScene.new(@intel_total, @ghosts)
        end
      end
      return
    end

    if btnp(:key_r)
      load_floor(@floor_idx)
      return
    end

    update_player
    update_guards
    update_cameras
    update_intels
  end

  def trigger_alert
    return if @caught_t > 0 || @clear_t > 0
    if !@alerted
      @alerted = true
      music(:alert_bgm, true, 0.72)
    end
    @caught_t = 45
    sfx(:alert)
    @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "DETECTED!", col: 8, t: 45 }
  end

  def update_player
    @dash_cd -= 1 if @dash_cd > 0
    dx = 0.0
    dy = 0.0
    dx -= 1.0 if btn(:left)
    dx += 1.0 if btn(:right)
    dy -= 1.0 if btn(:up)
    dy += 1.0 if btn(:down)
    if dx != 0.0 || dy != 0.0
      @dir_x = dx.to_i
      @dir_y = dy.to_i
      @flip = (dx < 0.0) if dx != 0.0
    end

    if btnp(2) && @dash_cd == 0 && (dx != 0.0 || dy != 0.0)
      @dash_t = $cfg[:dash_frames]
      @dash_cd = $cfg[:dash_cd]
      sfx(:dash)
    end

    spd = @dash_t > 0 ? $cfg[:dash_spd] : $cfg[:move_spd]
    @dash_t -= 1 if @dash_t > 0

    if dx != 0.0
      nx = @px + dx * spd
      gx = ((nx + (dx > 0 ? 13 : 2)) / @ts).to_i
      gy0 = ((@py + 3) / @ts).to_i
      gy1 = ((@py + 12) / @ts).to_i
      @px = nx if !solid_for_player?(gx, gy0) && !solid_for_player?(gx, gy1)
    end
    if dy != 0.0
      ny = @py + dy * spd
      gy = ((ny + (dy > 0 ? 13 : 2)) / @ts).to_i
      gx0 = ((@px + 3) / @ts).to_i
      gx1 = ((@px + 12) / @ts).to_i
      @py = ny if !solid_for_player?(gx0, gy) && !solid_for_player?(gx1, gy)
    end

    pcx = ((@px + 8) / @ts).to_i
    pcy = ((@py + 8) / @ts).to_i
    if pcx >= 0 && pcx < @cols && pcy >= 0 && pcy < @rows
      t = mget(pcx, pcy)
      if t == spr_id(:laser) && @dash_t == 0
        trigger_alert
        return
      elsif t == spr_id(:vault)
        @clear_t = 45
        sfx(:clear)
        @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "FLOOR CLEAR!", col: 11, t: 45 }
        return
      end
    end

    # Hack adjacent terminal with Z (1)
    if btnp(1)
      dirs = [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]
      di = 0
      while di < 5
        tx = pcx + dirs[di][0]
        ty = pcy + dirs[di][1]
        if tx >= 0 && tx < @cols && ty >= 0 && ty < @rows && mget(tx, ty) == spr_id(:terminal)
          mset(tx, ty, :terminal_off)
          sfx(:hack)
          spawn_sparks(@ox + tx * @ts + 8, @oy + ty * @ts + 8, 11, 10)
          if mfind(:terminal).empty?
            lasers = mfind(:laser)
            li = 0
            while li < lasers.size
              lc = lasers[li]
              mdel(lc[0], lc[1])
              spawn_sparks(@ox + lc[0] * @ts + 8, @oy + lc[1] * @ts + 8, 12, 6)
              li += 1
            end
            sfx(:laser_off)
            @popups << { x: @ox + tx * @ts + 8, y: @oy + ty * @ts - 6, txt: "LASERS OFF!", col: 11, t: 36 }
          end
          break
        end
        di += 1
      end
    end
  end

  def update_guards
    dirs = [[1, 0], [0, 1], [-1, 0], [0, -1]]
    angs = [0.0, 1.57, 3.14, -1.57]
    i = 0
    while i < @guards.size
      g = @guards[i]
      d = dirs[g[:dir]]
      nx = g[:x] + d[0] * g[:spd]
      ny = g[:y] + d[1] * g[:spd]
      cx = ((nx + 8 + d[0] * 7) / @ts).to_i
      cy = ((ny + 8 + d[1] * 7) / @ts).to_i
      if solid_for_guard?(cx, cy)
        g[:dir] = (g[:dir] + 1) % 4
      else
        g[:x] = nx
        g[:y] = ny
      end
      g[:ang] = angs[g[:dir]]

      # Player hidden if inside :duct
      pcx = ((@px + 8) / @ts).to_i
      pcy = ((@py + 8) / @ts).to_i
      in_duct = (pcx >= 0 && pcx < @cols && pcy >= 0 && pcy < @rows && mget(pcx, pcy) == spr_id(:duct))
      if !in_duct && in_cone?(g[:x] + 8, g[:y] + 8, g[:ang], $cfg[:vision_len], $cfg[:vision_fov], @px + 8, @py + 8)
        trigger_alert
      end
      i += 1
    end
  end

  def update_cameras
    pcx = ((@px + 8) / @ts).to_i
    pcy = ((@py + 8) / @ts).to_i
    in_duct = (pcx >= 0 && pcx < @cols && pcy >= 0 && pcy < @rows && mget(pcx, pcy) == spr_id(:duct))
    i = 0
    while i < @cameras.size
      c = @cameras[i]
      c[:ang] = c[:base_ang] + sin(@tick * 0.03 + c[:phase]) * 0.65
      if !in_duct && in_cone?(c[:x] + 8, c[:y] + 8, c[:ang], $cfg[:vision_len], $cfg[:vision_fov], @px + 8, @py + 8)
        trigger_alert
      end
      i += 1
    end
  end

  def update_intels
    i = 0
    while i < @intels.size
      d = @intels[i]
      if !d[:taken] && (d[:x] - @px).abs < 12 && (d[:y] - @py).abs < 12
        d[:taken] = true
        @intel_total += 1
        spawn_sparks(@ox + d[:x] + 8, @oy + d[:y] + 8, 10, 10)
        @popups << { x: @ox + d[:x] + 8, y: @oy + d[:y], txt: "INTEL!", col: 10, t: 28 }
        sfx(:intel)
      end
      i += 1
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.8 + rand * 2.0
      @particles << { x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 14, max_t: 14 }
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
    fl = $floors[@floor_idx]
    cls(0)
    bg(:cyber, dim: 0.62, tint: fl[:tint], scroll_x: @tick * 0.12, mirror_x: true)

    rectfill(@ox, @oy, @cols * @ts, @rows * @ts, 1, 0.72)
    map(fl[:map], 0, 0, @ox, @oy)

    # Vision cones
    cone_col = @alerted ? 8 : 9
    i = 0
    while i < @guards.size
      g = @guards[i]
      pts = build_cone(g[:x] + 8, g[:y] + 8, g[:ang], $cfg[:vision_len], $cfg[:vision_fov])
      polygonfill(pts, cone_col, 0.28)
      i += 1
    end
    i = 0
    while i < @cameras.size
      c = @cameras[i]
      pts = build_cone(c[:x] + 8, c[:y] + 8, c[:ang], $cfg[:vision_len], $cfg[:vision_fov])
      polygonfill(pts, cone_col, 0.28)
      i += 1
    end

    # Intels
    i = 0
    while i < @intels.size
      d = @intels[i]
      spr(:data, @ox + d[:x], @oy + d[:y] + (sin(@tick * 0.1) * 2).to_i) unless d[:taken]
      i += 1
    end

    # Guards & Cameras
    gf = (@tick / 12) % 2
    i = 0
    while i < @guards.size
      g = @guards[i]
      spr(spr_id(:guard, gf), @ox + g[:x], @oy + g[:y], g[:dir] == 2)
      i += 1
    end
    i = 0
    while i < @cameras.size
      c = @cameras[i]
      spr(:camera, @ox + c[:x], @oy + c[:y])
      i += 1
    end

    # Player
    pf = (@tick / 10) % 2
    spr(spr_id(:thief, pf), @ox + @px, @oy + @py, @flip)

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

    # Stealth :gpu lightmap
    render_to(@light_surf) do
      cls(1, 0.45)
      blend(:erase)
      circfill(@ox + @px + 8, @oy + @py + 8, 56, 7, 0.95)
      gi = 0
      while gi < @guards.size
        g = @guards[gi]
        circfill(@ox + g[:x] + 8, @oy + g[:y] + 8, 34, 7, 0.85)
        gi += 1
      end
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0, 1.0, :mul)

    # HUD
    rectfill(0, 0, @w, 20, 0, 0.82)
    print_text(fl[:name], 8, 6, 12, 8, 1.0, :left, 0)
    terms = mfind(:terminal).size
    print_text("TERM:#{terms}  INTEL:#{@intel_total}  GHOST:#{@ghosts}", 312, 6, terms == 0 ? 11 : 10, 8, 1.0, :right, 0)

    rectfill(0, 222, @w, 18, 0, 0.8)
    print_text("Z:HACK TERMINAL  X:DASH  R:RETRY  (DUCT=HIDE)", 160, 227, 7, 8, 1.0, :center, 0)
  end
end

class ResultScene
  def initialize(intel, ghosts)
    @intel = intel
    @ghosts = ghosts
    @tick = 0
    music(:jazz_bgm, true, 0.6)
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
    bg(:cyber, dim: 0.55, tint: "#3068A8", scroll_x: @tick * 0.2, mirror_x: true)
    print_text("HEIST COMPLETE!", 160, 48, 12, 16, 1.0, :center, 0, 1)
    rectfill(58, 90, 204, 62, 0, 0.82)
    rect(58, 90, 204, 62, 12, 1)
    print_text("INTEL STOLEN : #{@intel} / 8", 160, 104, 10, 8, 1.0, :center, 0)
    print_text("GHOST FLOORS : #{@ghosts} / 8", 160, 124, 11, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 184, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #121424
C: #38B8FF  # Cyber Thief / Terminal
B: #38E878  # Hacked / Ghost
8: #FF2858  # Laser / Guard / Alert
A: #FFE448  # Gold Vault / Intel
5: #40485C  # Wall shadow
6: #7884A0  # Wall highlight / Duct

@SPRITE :thief 16x16 pal:1
....11111111....
...1111111111...
..111CCCCCC111..
..111C7777C111..
...1111111111...
...1111111111...
..111CCCCCC111..
...1111111111...
....111..111....
....11....11....
...11......11...
................
................
................
................
................
---
....11111111....
...1111111111...
..111CCCCCC111..
..111C7777C111..
...1111111111...
...1111111111...
..111CCCCCC111..
...1111111111...
.....11..11.....
....11....11....
....11.....11...
................
................
................
................
................

@SPRITE :guard 16x16 pal:1
....11111111....
...1888888881...
..187788888881..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1111111111...
...1555555551...
..155158851551..
...1555555551...
....15511551....
...111....111...
................
................
................
................
................
---
....11111111....
...1888888881...
..187788888881..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1111111111...
...1555555551...
..155158851551..
...1555555551...
.....151151.....
....111..111....
................
................
................
................
................

@SPRITE :camera 16x16 pal:1
................
....11111111....
...1666666661...
...1655588561...
....11166111....
......1661......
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

@SPRITE :wall 16x16 pal:1
1111111111111111
1666665166666651
155C5551555C5551
1555555155555551
1111111111111111
1551666665155551
155155555515C551
1111111111111111
1666665166666651
1555555155555551
1111111111111111
1551666665155551
1551555555155551
1111111111111111
1666665166666651
1111111111111111

@SPRITE :duct 16x16 pal:1
1111111111111111
1666666666666661
1611111111111161
1666666666666661
1611111111111161
1666666666666661
1611111111111161
1666666666666661
1611111111111161
1666666666666661
1611111111111161
1666666666666661
1611111111111161
1666666666666661
1666666666666661
1111111111111111

@SPRITE :terminal 16x16 pal:1
................
...1111111111...
..155555555551..
..15CCCCCCCC51..
..15C77CCCCC51..
..15CCCCCCCC51..
..155555555551..
...1155555511...
....15555551....
....11111111....
................
................
................
................
................
................

@SPRITE :terminal_off 16x16 pal:1
................
...1111111111...
..155555555551..
..15BBBBBBBB51..
..15B77BBBBB51..
..15BBBBBBBB51..
..155555555551..
...1155555511...
....15555551....
....11111111....
................
................
................
................
................
................

@SPRITE :laser 16x16 pal:1
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......
......1881......
......1771......

@SPRITE :vault 16x16 pal:1
1111111111111111
1AAAAAAAAAAAAAA1
1A777777777777A1
1A711111111117A1
1A71AAAAAAAA17A1
1A71A111111A17A1
1A71A177771A17A1
1A71A177771A17A1
1A71A111111A17A1
1A71AAAAAAAA17A1
1A711111111117A1
1A777777777777A1
1AAAAAAAAAAAAAA1
1111111111111111
................
................

@SPRITE :data 16x16 pal:1
................
....11111111....
...1CCCCCCCC1...
...1C77CC77C1...
...1CCCCCCCC1...
...1CAAAAAAAC1..
...1CCCCCCCC1...
....11111111....
................
................
................
................
................
................
................
................

@SPRITE :spawn 8x8
........
........
........
........
........
........
........
........

@MAP :floor1 0 0
W = :wall
D = :duct
T = :terminal
L = :laser
V = :vault
P = :spawn

WWWWWWWWWWWWWWWWWW
W................W
W.P...W....W..T..W
W.....W....W.....W
W.....W....WWWWLWW
W..DDDDD.........W
W.....W....WWWWWWW
W.....W..........W
W.....W........V.W
W................W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor1
guard 144 48
data 144 144

@MAP :floor2 0 0
WWWWWWWWWWWWWWWWWW
W................W
W.P..W..T..W.....W
W....W.....W..L..W
W....WWWDWWW..L..W
W.............L..W
W..DDDDD...WWWWWWW
W..........W.....W
W..........L...V.W
W..........W.....W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor2
guard 112 96
camera 208 32
data 32 144

@MAP :floor3 0 0
WWWWWWWWWWWWWWWWWW
W.......W........W
W.P..T..W....T...W
W.......W........W
WWWWWLWWWWWWWWLWWW
W................W
W..DDDDDDDDDD....W
W................W
WWWWWWWWW....L.V.W
W............W...W
W............W...W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor3
guard 160 80
camera 144 32
data 32 144

@MAP :floor4 0 0
WWWWWWWWWWWWWWWWWW
W........W.......W
W.P..W...W...T...W
W....W...........W
W....WWWWWWW..L..W
W.............L..W
W..DDDD....WWWWWWW
W..........L.....W
W..........L...V.W
W..........W.....W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor4
camera 96 32
camera 176 32
guard 128 128
data 32 144

@MAP :floor5 0 0
WWWWWWWWWWWWWWWWWW
W......W.........W
W.P.T..W....W..T.W
W......W....W....W
WWWWLWWW....WWLWWW
W................W
W..DDDD....DDDD..W
W................W
W..........WWWWLWW
W..............V.W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor5
guard 128 48
guard 128 112
camera 224 32
data 32 144

@MAP :floor6 0 0
WWWWWWWWWWWWWWWWWW
W.....W..........W
W.P.T.W.....T....W
W.....W..........W
WWWLWWWWWWWWW..L.W
W..............L.W
W..DDDDD....WWWWWW
W...........L....W
W...........L..V.W
W...........W....W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor6
guard 128 80
camera 160 32
guard 96 144
data 32 144

@MAP :floor7 0 0
WWWWWWWWWWWWWWWWWW
W.....W.....W....W
W.P.T.W.....W..T.W
W.....W.....W....W
WWWLWWW..L..WWWLWW
W........L.......W
W..DDDD..L..DDDD.W
W........L.......W
W........WWWWWLWWW
W..............V.W
W................W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor7
guard 112 48
guard 112 112
camera 192 32
data 32 144

@MAP :floor8 0 0
WWWWWWWWWWWWWWWWWW
W.....W.....W....W
W.P.T.W..T..W....W
W.....W.....W....W
WWWLWWWWWLWWWWWLWW
W................W
W..DDDDDDDDDDDD..W
W................W
W..........WWWWLWW
W..........L...V.W
W..........W.....W
WWWWWWWWWWWWWWWWWW

@OBJECTS :floor8
guard 112 80
guard 160 112
camera 176 32
camera 240 32
data 32 144

@SFX :select
wave:sine freq:440->587 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:sine freq:523->784 dur:0.12 env:arp vol:0.6

@SFX :hack
wave:phaser freq:440->880->1320 dur:0.18 env:arp vol:0.65

@SFX :laser_off
wave:pulse12 freq:988->330 dur:0.22 env:drop vol:0.65

@SFX :intel
wave:organ freq:587->880->1175 dur:0.22 env:arp vol:0.65

@SFX :dash
wave:noise freq:900->300 dur:0.10 env:decay vol:0.5

@SFX :alert
wave:saw freq:660->880->660->880 dur:0.35 env:vibrato vol:0.75

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.36 env:arp vol:0.7

@MUSIC :jazz_bgm
# Cool Jazz Walking Bass in F minor (T124, 8 bars = 32 beats)
ch0 wave=sine vol=3 T124 L8 O5 c4. e-8 f4 r4 g4. a-8 g4 f4 e-4. c8 O4 b-4 O5 c4 e-2 r2 f4. g8 a-4 f4 g4. f8 e-4 c4 d4 e-8 f8 g4 c4 f2 r2
ch1 wave=tri vol=3 T124 L4 O2 f4 a-4 c4 e-4 d-4 f4 c4 g4 c4 e-4 g4 c4 f4 c4 a-4 c4 b-4 d-4 f4 a-4 e-4 g4 b-4 e-4 d-4 f4 c4 g4 f4 c4 f4 r4
ch2 wave=pulse12 vol=1 T124 L8 O4 r2 a-4 r4 b-4 r4 b-4 r4 g4 r4 g4 r4 a-4 r4 r2 r2 a-4 r4 b-4 r4 g4 r4 f4 r4 g4 r4 a-4 r4 r2
ch3 wave=noise vol=1 T124 L16 O4 c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r
@MUSIC :alert_bgm
# High-Tension Alarm Chase @ T172 (8 bars = 32 beats)
ch0 wave=saw vol=3 T172 L8 O5 f4 r8 f8 g8 a-8 g8 f8 e-8 f4 r8 f8 g8 a-8 b-8 O6 c8 O5 f4 r8 f8 g8 a-8 g8 f8 e4 c4 e4 g4 f4 r8 f8 g8 a-8 g8 f8 e-4 g4 b-4 g4 f8 g8 a-8 b-8 O6 c4 O5 g4 f4. r2
ch1 wave=pulse vol=3 T172 L8 O3 f8 f8 r8 f8 f8 f8 e-8 e-8 f8 f8 r8 f8 f8 f8 c8 c8 f8 f8 r8 f8 f8 f8 e-8 e-8 c8 c8 g8 g8 c4 r4 f8 f8 r8 f8 f8 f8 e-8 e-8 e-8 e-8 b-8 b-8 e-4 g4 f8 f8 c8 c8 f4 c4 f4 c4 f4 r4
ch2 wave=pulse12 vol=2 T172 L8 O4 r2 c4 r4 r2 c4 r4 r2 c4 r4 b-4 r4 b-4 r4 r2 c4 r4 b-4 r4 b-4 r4 a-4 r4 g4 r4 a-4 r4 r2
ch3 wave=noise vol=1 T172 L16 O4 c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r c r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r c r c r c r c r r r
