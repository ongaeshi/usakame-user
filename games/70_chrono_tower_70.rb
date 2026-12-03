config(
  title: "CHRONO TOWER 70",
  width: 480,
  height: 270,
  save_id: "chrono_tower_70",
  save_salt: "p5g70ct0"
)

$cfg = {
  w: 480,
  h: 270,
  ts: 16,
  ox: 32,
  oy: 24,
  cols: 26,
  rows: 14,
  move_spd: 1.75,
  slash_cd: 16,
  max_hp: 5,
  inv_frames: 55
}

$floors = [
  { past: :past_1, future: :future_1, name: "1F: SEED OF TIME",    boss: false },
  { past: :past_2, future: :future_2, name: "2F: SUNKEN SLUICE",   boss: false },
  { past: :past_3, future: :future_3, name: "3F: TWIN PENDULUMS",  boss: false },
  { past: :past_4, future: :future_4, name: "4F: CHRONO SANCTUM",  boss: true }
]

$enemy_specs = {
  automaton: { hp: 2, spd: 0.75, score: 150 },
  gargoyle:  { hp: 3, spd: 1.05, score: 220 },
  guardian:  { hp: 14, spd: 1.25, score: 1500 }
}

class TitleScene
  def initialize
    @clears = save_get("clears", 0)
    @best_stones = save_get("best_stones", 0)
    @tick = 0
    music(:past_bgm, true, 0.7)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run ChronoScene.new(0, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.55, tint: "#906838", scroll_x: @tick * 0.2, mirror_x: true)
    map(:bg_gears, 0, 0, -((@tick * 0.3) % 160).to_i, 40)

    f = (@tick / 12) % 2
    spr(spr_id(:hero, f), 116, 152, false, nil, 0.0, 2.0)
    spr(:chrono_stone, 232, 158 + (sin(@tick * 0.09) * 3).to_i)
    spr(spr_id(:guardian, f), 328, 144, true, nil, 0.0, 2.0)

    print_text("CHRONO TOWER 70", 240, 22, 10, 16, 1.0, :center, 0, 1)
    print_text("70TH MILESTONE - TWIN-ERA CLOCKTOWER ARPG", 240, 48, 12, 8, 1.0, :center, 0)

    rectfill(66, 70, 348, 60, 0, 0.8)
    rect(66, 70, 348, 60, 10, 1)
    print_text("ARROWS : MOVE   Z : CHRONO BLADE (SLASH / ACTIVATE)", 240, 80, 7, 8, 1.0, :center, 0)
    print_text("X : TIME SHIFT (PAST <-> FUTURE TWIN MAPS!)", 240, 96, 12, 8, 1.0, :center, 0)
    print_text("WATER SAPLINGS & OPEN SLUICES IN PAST TO CHANGE FUTURE!", 240, 112, 10, 8, 1.0, :center, 0)

    rectfill(116, 198, 248, 22, 0, 0.8)
    rect(116, 198, 248, 22, 5, 1)
    print_text("CLEARS:#{@clears}  CHRONO STONES:#{@best_stones}/8", 240, 205, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO ASCEND", 240, 236, 10, 8, pulse, :center, 0)
  end
end

class ChronoScene
  def initialize(floor_idx, score, stones_total)
    @floor_idx = floor_idx
    @score = score
    @stones_total = stones_total
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @cols = $cfg[:cols]
    @rows = $cfg[:rows]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @warp_flash = 0.0
    @clear_t = 0
    @dead_t = 0
    load_floor(@floor_idx)
  end

  def load_floor(idx)
    fl = $floors[idx]
    map_reset(fl[:past])
    map_reset(fl[:future])
    @era = :past
    map_use(fl[:past])
    music(:past_bgm, true, 0.7)

    sp = mfind(:spawn)
    if sp.size > 0
      @px = (sp[0][0] * @ts).to_f
      @py = (sp[0][1] * @ts).to_f
      mdel(sp[0][0], sp[0][1])
    else
      @px = 32.0
      @py = 112.0
    end

    @dir_x = 1
    @dir_y = 0
    @flip = false
    @hp = $cfg[:max_hp]
    @inv = 0
    @slash_cd = 0
    @slash_t = 0

    @foes = []
    @stones = []
    objs = map_objects(nil, fl[:past])
    i = 0
    while i < objs.size
      o = objs[i]
      ot = o[:type].to_sym
      if $enemy_specs.has_key?(ot)
        sp_e = $enemy_specs[ot]
        @foes << {
          kind: ot, x: o[:x].to_f, y: o[:y].to_f,
          dir: i % 4, spd: sp_e[:spd], hp: sp_e[:hp], max_hp: sp_e[:hp],
          flash: 0, cd: 60, alive: true
        }
      elsif ot == :chrono_stone
        @stones << { x: o[:x].to_f, y: o[:y].to_f, taken: false }
      end
      i += 1
    end

    @bolts = []
    @particles = []
    @popups = []
  end

  def cur_map
    fl = $floors[@floor_idx]
    @era == :past ? fl[:past] : fl[:future]
  end

  def toggle_era
    fl = $floors[@floor_idx]
    next_era = (@era == :past) ? :future : :past
    next_map = (next_era == :past) ? fl[:past] : fl[:future]

    # Check if destination tile in next era is solid!
    cx = ((@px + 8) / @ts).to_i
    cy = ((@py + 8) / @ts).to_i
    map_use(next_map)
    if solid?(cx, cy)
      map_use(cur_map)
      sfx(:select)
      @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "BLOCKED!", col: 8, t: 24 }
      return
    end

    @era = next_era
    @warp_flash = 0.55
    @shake = 3.5
    sfx(:time_shift)
    music(@era == :past ? :past_bgm : :future_bgm, true, 0.7)
    spawn_sparks(@ox + @px + 8, @oy + @py + 8, @era == :past ? 10 : 12, 12)
    @popups << { x: @ox + @px + 8, y: @oy + @py - 8, txt: @era == :past ? "ERA: PAST" : "ERA: FUTURE", col: @era == :past ? 10 : 12, t: 30 }
  end

  def solid?(cx, cy)
    return true if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    t == spr_id(:wall) || t == spr_id(:water) || t == spr_id(:chasm) || t == spr_id(:sapling) || t == spr_id(:sapling_lit) || t == spr_id(:sluice) || t == spr_id(:sluice_open)
  end

  def update
    @tick += 1
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1
    @warp_flash *= 0.85 if @warp_flash > 0.02

    if @dead_t > 0
      @dead_t -= 1
      load_floor(@floor_idx) if @dead_t == 0
      return
    end

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        if @floor_idx + 1 < $floors.size
          run ChronoScene.new(@floor_idx + 1, @score, @stones_total)
        else
          save_set("clears", save_get("clears", 0) + 1)
          bs = save_get("best_stones", 0)
          save_set("best_stones", @stones_total) if @stones_total > bs
          run ResultScene.new(@score, @stones_total)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    if btnp(2)
      toggle_era
    end

    update_player
    update_foes
    update_bolts
    update_stones
    update_particles
    update_popups
  end

  def update_player
    @inv -= 1 if @inv > 0
    @slash_cd -= 1 if @slash_cd > 0
    @slash_t -= 1 if @slash_t > 0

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

    spd = $cfg[:move_spd]
    if dx != 0.0
      nx = @px + dx * spd
      gx = ((nx + (dx > 0 ? 13 : 2)) / @ts).to_i
      gy0 = ((@py + 3) / @ts).to_i
      gy1 = ((@py + 12) / @ts).to_i
      @px = nx if !solid?(gx, gy0) && !solid?(gx, gy1)
    end
    if dy != 0.0
      ny = @py + dy * spd
      gy = ((ny + (dy > 0 ? 13 : 2)) / @ts).to_i
      gx0 = ((@px + 3) / @ts).to_i
      gx1 = ((@px + 12) / @ts).to_i
      @py = ny if !solid?(gx0, gy) && !solid?(gx1, gy)
    end

    # Slash & Past-to-Future Ripple!
    if btnp(1) && @slash_cd == 0
      @slash_cd = $cfg[:slash_cd]
      @slash_t = 8
      sfx(:slash)
      sx = @px + 8 + @dir_x * 16
      sy = @py + 8 + @dir_y * 16

      # Hit foes
      fi = 0
      while fi < @foes.size
        f = @foes[fi]
        if f[:alive] && (sx - (f[:x] + 8)).abs < 18 && (sy - (f[:y] + 8)).abs < 18
          f[:hp] -= 1
          f[:flash] = 6
          @hitstop = 2
          @shake = 3.5
          spawn_sparks(@ox + f[:x] + 8, @oy + f[:y] + 8, 10, 8)
          if f[:hp] <= 0
            f[:alive] = false
            pts = $enemy_specs[f[:kind]][:score]
            @score += pts
            sfx(f[:kind] == :guardian ? :boss_defeat : :hit)
            @popups << { x: @ox + f[:x] + 8, y: @oy + f[:y], txt: "+#{pts}", col: 10, t: 30 }
          else
            sfx(:hit)
          end
        end
        fi += 1
      end

      # Activate Past gimmicks!
      tx = (sx / @ts).to_i
      ty = (sy / @ts).to_i
      if tx >= 0 && tx < @cols && ty >= 0 && ty < @rows
        t = mget(tx, ty)
        fl = $floors[@floor_idx]
        if t == spr_id(:sapling)
          mset(tx, ty, :sapling_lit)
          map_use(fl[:future])
          chasms = mfind(:chasm)
          ci = 0
          while ci < chasms.size
            c = chasms[ci]
            mset(c[0], c[1], :vine)
            ci += 1
          end
          map_use(cur_map)
          sfx(:sprout_grow)
          @popups << { x: @ox + tx * @ts + 8, y: @oy + ty * @ts - 6, txt: "FUTURE VINES GREW!", col: 11, t: 40 }
        elsif t == spr_id(:sluice)
          mset(tx, ty, :sluice_open)
          map_use(fl[:future])
          waters = mfind(:water)
          wi = 0
          while wi < waters.size
            w = waters[wi]
            mdel(w[0], w[1])
            wi += 1
          end
          map_use(cur_map)
          sfx(:sluice_open)
          @popups << { x: @ox + tx * @ts + 8, y: @oy + ty * @ts - 6, txt: "FUTURE WATER DRAINED!", col: 12, t: 40 }
        end
      end
    end

    # Goal check
    pcx = ((@px + 8) / @ts).to_i
    pcy = ((@py + 8) / @ts).to_i
    if pcx >= 0 && pcx < @cols && pcy >= 0 && pcy < @rows && mget(pcx, pcy) == spr_id(:goal)
      boss_alive = @foes.any? { |f| f[:kind] == :guardian && f[:alive] }
      if !boss_alive
        @clear_t = 50
        @score += 500
        sfx(:clear)
        @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "FLOOR CLEAR!", col: 10, t: 50 }
      end
    end
  end

  def update_foes
    dirs = [[1, 0], [0, 1], [-1, 0], [0, -1]]
    i = 0
    while i < @foes.size
      f = @foes[i]
      if !f[:alive]
        i += 1
        next
      end
      f[:flash] -= 1 if f[:flash] > 0
      d = dirs[f[:dir]]
      nx = f[:x] + d[0] * f[:spd]
      ny = f[:y] + d[1] * f[:spd]
      cx = ((nx + 8 + d[0] * 7) / @ts).to_i
      cy = ((ny + 8 + d[1] * 7) / @ts).to_i
      if solid?(cx, cy) || (@tick % 80) == (i * 19) % 80
        f[:dir] = rand(4)
      else
        f[:x] = nx
        f[:y] = ny
      end

      if f[:kind] == :guardian
        f[:cd] -= 1
        if f[:cd] <= 0
          f[:cd] = 70
          ang = atan2((@py - f[:y]).to_f, (@px - f[:x]).to_f)
          k = -1
          while k <= 1
            a = ang + k * 0.28
            @bolts << { x: f[:x] + 8, y: f[:y] + 8, vx: cos(a) * 2.5, vy: sin(a) * 2.5, t: 120 }
            k += 1
          end
        end
      end

      if @inv == 0 && (f[:x] - @px).abs < 12 && (f[:y] - @py).abs < 12
        hurt_player
      end
      i += 1
    end
  end

  def update_bolts
    i = @bolts.size - 1
    while i >= 0
      b = @bolts[i]
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      b[:t] -= 1
      rm = b[:t] <= 0
      if !rm && @inv == 0 && (b[:x] - (@px + 8)).abs < 8 && (b[:y] - (@py + 8)).abs < 8
        hurt_player
        rm = true
      end
      @bolts.delete_at(i) if rm
      i -= 1
    end
  end

  def hurt_player
    @hp -= 1
    @inv = $cfg[:inv_frames]
    @shake = 5.0
    sfx(:hit)
    spawn_sparks(@ox + @px + 8, @oy + @py + 8, 8, 10)
    if @hp <= 0
      @hp = 0
      @dead_t = 45
    end
  end

  def update_stones
    i = 0
    while i < @stones.size
      s = @stones[i]
      if !s[:taken] && (s[:x] - @px).abs < 13 && (s[:y] - @py).abs < 13
        s[:taken] = true
        @stones_total += 1
        @score += 400
        @hp = (@hp + 1).clamp(0, $cfg[:max_hp])
        spawn_sparks(@ox + s[:x] + 8, @oy + s[:y] + 8, 12, 12)
        @popups << { x: @ox + s[:x] + 8, y: @oy + s[:y], txt: "CHRONO +400", col: 12, t: 32 }
        sfx(:stone)
      end
      i += 1
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.8 + rand * 2.2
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
    fl = $floors[@floor_idx]
    cls(0)
    tint = @era == :past ? "#986838" : "#3078B8"
    bg(:cave, dim: 0.58, tint: tint, scroll_x: @tick * 0.12, mirror_x: true)
    map(:bg_gears, 0, 0, -((@tick * 0.2) % 160).to_i, 40)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    rectfill(ox, oy, @cols * @ts, @rows * @ts, @era == :past ? 4 : 1, 0.28)
    map(cur_map, 0, 0, ox, oy)

    # Chrono Stones
    i = 0
    while i < @stones.size
      s = @stones[i]
      spr(:chrono_stone, ox + s[:x], oy + s[:y] + (sin(@tick * 0.1 + i) * 2).to_i) unless s[:taken]
      i += 1
    end

    # Foes
    ef = (@tick / 12) % 2
    i = 0
    while i < @foes.size
      f = @foes[i]
      if f[:alive]
        spr(spr_id(f[:kind], ef), ox + f[:x], oy + f[:y])
      end
      i += 1
    end

    # Bolts
    i = 0
    while i < @bolts.size
      b = @bolts[i]
      circfill(ox + b[:x], oy + b[:y], 3, 14)
      i += 1
    end

    # Hero
    if @dead_t == 0 && (@inv == 0 || (@inv % 4) < 2)
      pf = (@tick / 10) % 2
      spr(spr_id(:hero, pf), ox + @px, oy + @py, @flip)
    end

    # Slash arc
    if @slash_t > 0
      blend(:add)
      sx = ox + @px + 8 + @dir_x * 16
      sy = oy + @py + 8 + @dir_y * 16
      circfill(sx, sy, 12, @era == :past ? 10 : 12, @slash_t / 8.0 * 0.65)
      blend(:normal)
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

    # Clocktower :gpu lightmap
    render_to(@light_surf) do
      cls(1, 0.35)
      blend(:erase)
      circfill(ox + @px + 8, oy + @py + 8, 72, 7, 0.95)
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0, 1.0, :mul)

    if @warp_flash > 0.02
      rectfill(0, 0, @w, @h, @era == :past ? 10 : 12, @warp_flash)
    end

    # HUD
    rectfill(0, 0, @w, 20, 0, 0.82)
    i = 0
    while i < $cfg[:max_hp]
      spr(i < @hp ? :heart_on : :heart_off, 6 + i * 11, 6)
      i += 1
    end
    print_text(fl[:name], 240, 6, 7, 8, 1.0, :center, 0)
    era_col = @era == :past ? 10 : 12
    print_text("[#{@era == :past ? 'PAST' : 'FUTURE'}]  #{@score}", 472, 6, era_col, 8, 1.0, :right, 0)

    rectfill(0, 252, @w, 18, 0, 0.8)
    print_text("Z: BLADE / ACTIVATE  X: TIME SHIFT (PAST<->FUTURE)  STONES:#{@stones_total}/8", 240, 257, 7, 8, 1.0, :center, 0)
  end
end

class ResultScene
  def initialize(score, stones)
    @score = score
    @stones = stones
    @tick = 0
    music(:future_bgm, true, 0.65)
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
    bg(:cave, dim: 0.5, tint: "#4080C0", scroll_x: @tick * 0.2, mirror_x: true)
    print_text("CHRONO TOWER CONQUERED!", 240, 54, 10, 16, 1.0, :center, 0, 1)
    rectfill(120, 96, 240, 64, 0, 0.82)
    rect(120, 96, 240, 64, 12, 1)
    print_text("FINAL SCORE   : #{@score}", 240, 110, 7, 8, 1.0, :center, 0)
    print_text("CHRONO STONES : #{@stones} / 8", 240, 130, 12, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 240, 192, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #161422
4: #7A4C2A  # Bronze / Past
9: #E89830  # Brass / Amber
A: #FFE448  # Gold clockwork
C: #30B8FF  # Future cyan
D: #9078E8  # Chrono violet
B: #38D868  # Vine green
8: #E83850  # Ruby / Boss

@SPRITE :hero 16x16 pal:1
....11111111....
...1CCCCCCCC1...
..1C77CCCCCCC1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11AAAAAA11...
..1FFC8888CFF1..
..111CCCCCC111..
....14411441....
....14411441....
....111..111....
................
................
................
---
....11111111....
...1CCCCCCCC1...
..1C77CCCCCCC1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11AAAAAA11...
..1FFC8888CFF1..
..111CCCCCC111..
.....141141.....
....141..141....
....11....11....
................
................
................

@SPRITE :automaton 16x16 pal:1
......1AA1......
....11999911....
...1997799991...
...1918199181...
...1999999991...
....11111111....
...144AAAA441...
..144144441441..
....14411441....
...111....111...
................
................
................
................
................
................
---
......1AA1......
....11999911....
...1997799991...
...1918199181...
...1999999991...
....11111111....
...144AAAA441...
..144144441441..
.....141141.....
....111..111....
................
................
................
................
................
................

@SPRITE :gargoyle 16x16 pal:1
.11..........11.
1551..1111..1551
1555115555115551
.15555855855551.
..115555555511..
....15555551....
....15155151....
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
....11....11....
...1551111551...
..155555555551..
..155585585551..
...1155555511...
....15555551....
....15155151....
.....11..11.....
................
................
................
................
................
................
................
................

@SPRITE :guardian 16x16 pal:1
..11..1AA1..11..
..1A11DDDD11A1..
...1DDDDDDDD1...
..1DD81DD18DD1..
..1DDDDDDDDDD1..
...11DDDDDD11...
..199DDCCDD991..
.1991DDDDDD1991.
.19.1DD11DD1.91.
....1DD11DD1....
...111....111...
................
................
................
................
................
---
..11..1AA1..11..
..1A11DDDD11A1..
...1DDDDDDDD1...
..1DD81DD18DD1..
..1DDDDDDDDDD1..
...11DDDDDD11...
..199DDCCDD991..
.1991DDDDDD1991.
.19.1DD11DD1.91.
.....1D11D1.....
....111..111....
................
................
................
................
................

@SPRITE :wall 16x16 pal:1
1111111111111111
1999994199999941
144A4441444A4441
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

@SPRITE :chasm 16x16 pal:1
1111111111111111
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1000000000000001
1111111111111111

@SPRITE :vine 16x16 pal:1
441BBBBBBBBBB144
441B77BBBB33B144
441BBBBBBBBBB144
441B33BBBB77B144
441BBBBBBBBBB144
441B77BBBB33B144
441BBBBBBBBBB144
441B33BBBB77B144
441BBBBBBBBBB144
441B77BBBB33B144
441BBBBBBBBBB144
441B33BBBB77B144
441BBBBBBBBBB144
441B77BBBB33B144
441BBBBBBBBBB144
4411111111111144

@SPRITE :sapling 16x16 pal:1
................
......1111......
.....1BBBB1.....
....1B77BBB1....
.....1BBBB1.....
......1441......
......1441......
.....144441.....
....11111111....
................
................
................
................
................
................
................

@SPRITE :sapling_lit 16x16 pal:1
......1111......
....11AAAA11....
...1AA7777AA1...
...1A7BBBB7A1...
....1ABBBB1.....
.....114411.....
......1441......
.....144441.....
....11111111....
................
................
................
................
................
................
................

@SPRITE :sluice 16x16 pal:1
1111111111111111
1666666666666661
1688888888888861
1687788888888861
1688888888888861
1666666666666661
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

@SPRITE :sluice_open 16x16 pal:1
1111111111111111
1666666666666661
16BBBBBBBBBBBB61
16B77BBBBBBBBB61
16BBBBBBBBBBBB61
1666666666666661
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

@SPRITE :chrono_stone 16x16 pal:1
.......11.......
.....11CC11.....
...11C77CCC11...
..1CC77CCCCCC1..
..1CCCCCCCCCC1..
...11CCCCCC11...
.....11CC11.....
.......11.......
................
................
................
................
................
................
................
................

@SPRITE :goal 16x16 pal:1
....11111111....
..11AAAAAAAA11..
.1AA77777777AA1.
.1A7DDDDDDDD7A1.
.1AD77DDDD77DA1.
.1ADDDDDDDDDDA1.
.1ADDDDDDDDDDA1.
.1AD77DDDD77DA1.
.1A7DDDDDDDD7A1.
.1AA77777777AA1.
..11AAAAAAAA11..
....11111111....
................
................
................
................

@SPRITE :bg_gear 16x16 pal:1
....11....11....
...1441111441...
.11444444444411.
1444111441114441
1441..1441..1441
.114..1441..411.
..144444444441..
..144111111441..
..144444444441..
.114..1441..411.
1441..1441..1441
1444111441114441
.11444444444411.
...1441111441...
....11....11....
................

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

@MAP :bg_gears 0 0
O = :bg_gear
....................
..O.....O.......O...
....O.......O.......
..O.....O.......O...
....................

@MAP :past_1 0 0
W = :wall
~ = :water
H = :chasm
V = :vine
T = :sapling
S = :sluice
G = :goal
P = :spawn

WWWWWWWWWWWWWWWWWWWWWWWWWW
W...........W............W
W.P....T....W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :past_1
automaton 128 112
chrono_stone 160 160

@MAP :future_1 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H............W
W...........H.........G..W
W...........H............W
W...........H............W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@MAP :past_2 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W...........W............W
W.P....S....W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
W...........W............W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :past_2
automaton 128 80
gargoyle 128 160
chrono_stone 272 64

@MAP :future_2 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~............W
W...........~.........G..W
W...........~............W
W...........~............W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@MAP :past_3 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W.......W.......W........W
W.P..T..W.......W........W
W.......W.......W........W
W.......W....S..W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
W.......W.......W........W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :past_3
automaton 112 160
gargoyle 192 80
gargoyle 192 160
chrono_stone 336 64
chrono_stone 336 160

@MAP :future_3 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~........W
W.......H.......~.....G..W
W.......H.......~........W
W.......H.......~........W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@MAP :past_4 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W........................W
W.P......................W
W........................W
W....W..............W....W
W....W..............W....W
W........................W
W........................W
W....W..............W....W
W....W..............W....W
W........................W
W........................W
W........................W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@OBJECTS :past_4
guardian 288 112
chrono_stone 208 48
chrono_stone 208 176
chrono_stone 352 48
chrono_stone 352 176

@MAP :future_4 0 0
WWWWWWWWWWWWWWWWWWWWWWWWWW
W........................W
W........................W
W........................W
W....W..............W....W
W....W..............W....W
W........................W
W.....................G..W
W....W..............W....W
W....W..............W....W
W........................W
W........................W
W........................W
WWWWWWWWWWWWWWWWWWWWWWWWWW

@SFX :select
wave:organ freq:440->587 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:organ freq:523->784->1046 dur:0.15 env:arp vol:0.6

@SFX :slash
wave:saw freq:660->220 dur:0.10 env:drop vol:0.6

@SFX :time_shift
wave:phaser freq:330->1320->660 dur:0.25 env:vibrato vol:0.7

@SFX :sprout_grow
wave:organ freq:392->523->784->1046 dur:0.28 env:arp vol:0.65

@SFX :sluice_open
wave:noise freq:800->160 dur:0.28 env:drop vol:0.65

@SFX :stone
wave:organ freq:659->988->1318 dur:0.24 env:arp vol:0.65

@SFX :hit
wave:saw freq:220->80 dur:0.15 env:drop vol:0.7

@SFX :boss_defeat
wave:noise freq:440->55 dur:0.45 env:drop vol:0.8

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.38 env:arp vol:0.7

@MUSIC :past_bgm
# Gothic Pipe Organ Symphonic in C minor (T148, 8 bars = 32 beats)
ch0 wave=organ vol=3 T148 L8 O5 c4. d8 e-4 c4 g4. f8 e-4 d4 c4. d8 e-8 f8 g8 e-8 d4. c8 O4 b2 O5 c4. d8 e-4 f4 g4. f8 e-4 d4 c8 d8 e-8 f8 g4 b4 O6 c2 O5 r2
ch1 wave=tri vol=3 T148 L8 O3 c4 g4 c4 g4 b-4 f4 g4 d4 a-4 e-4 g4 c4 f4 c4 g4 d4 c4 g4 f4 c4 e-4 b-4 g4 d4 a-4 e-4 g4 d4 c4 g4 c2
ch2 wave=pulse12 vol=2 T148 L8 O4 r2 g4 r4 e-4 r4 g4 r4 e-4 r4 g4 r4 f4 r4 g4 r4 r2 g4 r4 g4 r4 e-4 r4 f4 r4 e-4 r4 g4 r4 e-4 r4
ch3 wave=noise vol=1 T148 L16 O4 c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r c r c r c r c r r r
@MUSIC :future_bgm
# Future Synthwave Clockwork Arrange in C minor (T148, 8 bars = 32 beats)
ch0 wave=phaser vol=3 T148 L8 O5 c4. d8 e-4 c4 g4. f8 e-4 d4 c4. d8 e-8 f8 g8 e-8 d4. c8 O4 b2 O5 c4. d8 e-4 f4 g4. f8 e-4 d4 c8 d8 e-8 f8 g4 b4 O6 c2 O5 r2
ch1 wave=saw vol=2 T148 L8 O3 c4 g4 c4 g4 b-4 f4 g4 d4 a-4 e-4 g4 c4 f4 c4 g4 d4 c4 g4 f4 c4 e-4 b-4 g4 d4 a-4 e-4 g4 d4 c4 g4 c2
ch2 wave=pulse12 vol=2 T148 L8 O4 r2 g4 r4 e-4 r4 g4 r4 e-4 r4 g4 r4 f4 r4 g4 r4 r2 g4 r4 g4 r4 e-4 r4 f4 r4 e-4 r4 g4 r4 e-4 r4
ch3 wave=noise vol=1 T148 L16 O4 c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r c r c r c r c r r r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r r r c r c r c r c r c r c r c r c r c r c r c r r r
