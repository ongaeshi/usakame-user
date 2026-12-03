config(
  title: "SLIDING KNIGHT DX",
  width: 320,
  height: 240,
  save_id: "sliding_knight_dx",
  save_salt: "p5g63sk3"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  ox: 32,
  oy: 32,
  slide_step_frames: 2
}

$stages = [
  { map: :stage01, name: "1. FROZEN FOYER",     par: 4 },
  { map: :stage02, name: "2. THIN ICE HALL",   par: 5 },
  { map: :stage03, name: "3. WINDING ARROWS",  par: 4 },
  { map: :stage04, name: "4. TWIN WARP GATE",  par: 5 },
  { map: :stage05, name: "5. SEALED VAULT",    par: 6 },
  { map: :stage06, name: "6. CRACKED BRIDGE",  par: 6 },
  { map: :stage07, name: "7. ARROW PINBALL",   par: 5 },
  { map: :stage08, name: "8. WARP LABYRINTH",  par: 7 },
  { map: :stage09, name: "9. SKULL PATROL",    par: 6 },
  { map: :stage10, name: "10. KEY & CHASM",    par: 7 },
  { map: :stage11, name: "11. CRYSTAL MAZE",   par: 8 },
  { map: :stage12, name: "12. THRONE OF ICE",  par: 9 }
]

class TitleScene
  def initialize
    @stars = save_get("stars", {})
    @total_stars = 0
    @stars.each { |_k, v| @total_stars += v.to_i }
    @tick = 0
    music(:waltz_bgm, true, 0.7)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run KnightDXScene.new(0, 0)
    end
  end

  def draw
    cls(0)
    bg(:mountain, dim: 0.48, tint: "#88C8FF", scroll_x: @tick * 0.22, mirror_x: true)

    # Snowfall
    i = 0
    while i < 24
      sx = ((i * 37 + @tick * 0.35 + sin(@tick * 0.04 + i) * 8) % 320).to_i
      sy = ((@tick * (0.5 + (i % 3) * 0.25) + i * 29) % 240).to_i
      pset(sx, sy, 7, 0.75)
      i += 1
    end

    f = (@tick / 12) % 2
    spr(spr_id(:knight, f), 52, 136, false, nil, 0.0, 2.0)
    spr(spr_id(:slime, f), 236, 140, true, nil, 0.0, 2.0)
    spr(:chest, 152, 146 + (sin(@tick * 0.08) * 2).to_i)

    print_text("SLIDING KNIGHT DX", 160, 22, 12, 16, 1.0, :center, 0, 1)
    print_text("CRYSTAL CITADEL TACTICS", 160, 46, 10, 8, 1.0, :center, 0)

    rectfill(36, 66, 248, 56, 0, 0.78)
    rect(36, 66, 248, 56, 12, 1)
    print_text("ARROWS : SLIDE UNTIL WALL", 160, 74, 7, 8, 1.0, :center, 0)
    print_text("Z : WHIRLWIND NOVA   X : UNDO MOVE", 160, 88, 11, 8, 1.0, :center, 0)
    print_text("THIN ICE, ARROWS, WARPS & KEYS!", 160, 102, 14, 8, 1.0, :center, 0)

    rectfill(62, 174, 196, 20, 0, 0.78)
    rect(62, 174, 196, 20, 5, 1)
    print_text("STAGES: 12   STARS: #{@total_stars}/36", 160, 180, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO ENTER", 160, 208, 10, 8, pulse, :center, 0)
  end
end

class KnightDXScene
  def initialize(stage_idx, score)
    @stage_idx = stage_idx
    @score = score
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @clear_t = 0
    load_stage(@stage_idx)
  end

  def load_stage(idx)
    st = $stages[idx]
    map_use(st[:map])
    map_reset(st[:map])
    sz = map_size
    @mw = sz[0]
    @mh = sz[1]

    spawns = mfind(:spawn)
    if spawns.size > 0
      sp = spawns[0]
      @gx = sp[0]
      @gy = sp[1]
      mdel(sp[0], sp[1])
    else
      @gx = 1
      @gy = 1
    end

    @px = (@gx * @ts).to_f
    @py = (@gy * @ts).to_f
    @flip = false
    @sliding = false
    @dx = 0
    @dy = 0
    @slide_cd = 0
    @moves = 0
    @nova = 1
    @combo = 0
    @undo_stack = []
    @particles = []
    @popups = []
    @trails = []

    @foes = []
    @chests = []
    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      ot = o[:type].to_sym
      cx = (o[:x] / @ts).to_i
      cy = (o[:y] / @ts).to_i
      if ot == :slime || ot == :skull
        @foes << { kind: ot, gx: cx, gy: cy, alive: true }
      elsif ot == :chest
        @chests << { gx: cx, gy: cy, taken: false }
      end
      i += 1
    end
  end

  def save_undo
    snap_tiles = []
    y = 0
    while y < @mh
      row = []
      x = 0
      while x < @mw
        row << mget(x, y)
        x += 1
      end
      snap_tiles << row
      y += 1
    end
    snap_foes = []
    i = 0
    while i < @foes.size
      f = @foes[i]
      snap_foes << { kind: f[:kind], gx: f[:gx], gy: f[:gy], alive: f[:alive] }
      i += 1
    end
    snap_chests = []
    i = 0
    while i < @chests.size
      c = @chests[i]
      snap_chests << { gx: c[:gx], gy: c[:gy], taken: c[:taken] }
      i += 1
    end
    @undo_stack << {
      gx: @gx, gy: @gy, moves: @moves, nova: @nova, score: @score,
      tiles: snap_tiles, foes: snap_foes, chests: snap_chests
    }
    @undo_stack.shift if @undo_stack.size > 20
  end

  def do_undo
    return if @undo_stack.empty? || @sliding || @clear_t > 0
    s = @undo_stack.pop
    @gx = s[:gx]
    @gy = s[:gy]
    @px = (@gx * @ts).to_f
    @py = (@gy * @ts).to_f
    @moves = s[:moves]
    @nova = s[:nova]
    @score = s[:score]
    @foes = s[:foes]
    @chests = s[:chests]
    y = 0
    while y < @mh
      x = 0
      while x < @mw
        mset(x, y, s[:tiles][y][x])
        x += 1
      end
      y += 1
    end
    sfx(:undo)
    @popups << { x: @ox + @px + 8, y: @oy + @py, txt: "UNDO", col: 12, t: 22 }
  end

  def blocked?(cx, cy)
    return true if cx < 0 || cx >= @mw || cy < 0 || cy >= @mh
    t = mget(cx, cy)
    t == spr_id(:wall) || t == spr_id(:door)
  end

  def all_foes_dead?
    i = 0
    while i < @foes.size
      return false if @foes[i][:alive]
      i += 1
    end
    true
  end

  def update
    @tick += 1
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        par = $stages[@stage_idx][:par]
        earned = @moves <= par ? 3 : (@moves <= par + 2 ? 2 : 1)
        stars = save_get("stars", {})
        key = "s#{@stage_idx + 1}"
        prev = stars[key] ? stars[key].to_i : 0
        stars[key] = earned if earned > prev
        save_set("stars", stars)
        if @stage_idx + 1 < $stages.size
          run KnightDXScene.new(@stage_idx + 1, @score)
        else
          run ResultScene.new(@score)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    if btnp(:key_r)
      sfx(:undo)
      load_stage(@stage_idx)
      return
    end

    if btnp(2)
      do_undo
      return
    end

    if !@sliding
      dx = 0
      dy = 0
      if btnp(:left)
        dx = -1
        @flip = true
      elsif btnp(:right)
        dx = 1
        @flip = false
      elsif btnp(:up)
        dy = -1
      elsif btnp(:down)
        dy = 1
      end

      if (dx != 0 || dy != 0) && !blocked?(@gx + dx, @gy + dy)
        save_undo
        @dx = dx
        @dy = dy
        @sliding = true
        @slide_cd = 0
        @moves += 1
        @combo = 0
        sfx(:slide)
      elsif btnp(1) && @nova > 0
        save_undo
        @nova -= 1
        @moves += 1
        @shake = 5.0
        @hitstop = 3
        sfx(:nova)
        spawn_sparks(@ox + @px + 8, @oy + @py + 8, 12, 16)
        i = 0
        while i < @foes.size
          f = @foes[i]
          if f[:alive] && (f[:gx] - @gx).abs <= 1 && (f[:gy] - @gy).abs <= 1
            f[:alive] = false
            @score += 200
            spawn_sparks(@ox + f[:gx] * @ts + 8, @oy + f[:gy] * @ts + 8, 10, 10)
            @popups << { x: @ox + f[:gx] * @ts + 8, y: @oy + f[:gy] * @ts, txt: "NOVA!", col: 10, t: 28 }
          end
          i += 1
        end
      end
    else
      @slide_cd -= 1
      if @slide_cd <= 0
        @slide_cd = $cfg[:slide_step_frames]
        step_slide
      end
    end

    @px += (@gx * @ts - @px) * 0.48
    @py += (@gy * @ts - @py) * 0.48

    # Trails, particles, popups
    i = @trails.size - 1
    while i >= 0
      @trails[i][:t] -= 1
      @trails.delete_at(i) if @trails[i][:t] <= 0
      i -= 1
    end
    i = @particles.size - 1
    while i >= 0
      p = @particles[i]
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:t] -= 1
      @particles.delete_at(i) if p[:t] <= 0
      i -= 1
    end
    i = @popups.size - 1
    while i >= 0
      p = @popups[i]
      p[:y] -= 0.4
      p[:t] -= 1
      @popups.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def step_slide
    # If leaving thin_ice, crack it into hole!
    cur_t = mget(@gx, @gy)
    if cur_t == spr_id(:thin_ice)
      mset(@gx, @gy, :hole)
      spawn_sparks(@ox + @gx * @ts + 8, @oy + @gy * @ts + 8, 12, 6)
      sfx(:crack)
    end

    nx = @gx + @dx
    ny = @gy + @dy
    if blocked?(nx, ny)
      @sliding = false
      @shake = 2.0 if @shake < 2.0
      sfx(:bump)
      check_goal_tile
      return
    end

    @trails << { x: @ox + @gx * @ts, y: @oy + @gy * @ts, flip: @flip, t: 10 }
    @gx = nx
    @gy = ny

    # Enemy hit
    i = 0
    while i < @foes.size
      f = @foes[i]
      if f[:alive] && f[:gx] == @gx && f[:gy] == @gy
        f[:alive] = false
        @combo += 1
        pts = 100 * @combo
        @score += pts
        @hitstop = 3
        @shake = 3.5
        spawn_sparks(@ox + @gx * @ts + 8, @oy + @gy * @ts + 8, 10, 10)
        @popups << { x: @ox + @gx * @ts + 8, y: @oy + @gy * @ts, txt: "+#{pts}", col: 10, t: 26 }
        sfx(:slash, -1, 0.85, 0.95 + @combo * 0.12)
      end
      i += 1
    end

    # Chest pickup
    i = 0
    while i < @chests.size
      c = @chests[i]
      if !c[:taken] && c[:gx] == @gx && c[:gy] == @gy
        c[:taken] = true
        @score += 300
        @nova += 1
        spawn_sparks(@ox + @gx * @ts + 8, @oy + @gy * @ts + 8, 10, 12)
        @popups << { x: @ox + @gx * @ts + 8, y: @oy + @gy * @ts, txt: "NOVA +1!", col: 11, t: 30 }
        sfx(:chest)
      end
      i += 1
    end

    t = mget(@gx, @gy)
    if t == spr_id(:hole)
      @sliding = false
      sfx(:fall)
      do_undo
      return
    elsif t == spr_id(:key)
      mdel(@gx, @gy)
      doors = mfind(:door)
      j = 0
      while j < doors.size
        d = doors[j]
        mdel(d[0], d[1])
        spawn_sparks(@ox + d[0] * @ts + 8, @oy + d[1] * @ts + 8, 10, 8)
        j += 1
      end
      sfx(:unlock)
      @popups << { x: @ox + @gx * @ts + 8, y: @oy + @gy * @ts, txt: "UNLOCKED!", col: 10, t: 30 }
    elsif t == spr_id(:arrow_r)
      @dx = 1; @dy = 0; @flip = false; sfx(:arrow_pad)
    elsif t == spr_id(:arrow_l)
      @dx = -1; @dy = 0; @flip = true; sfx(:arrow_pad)
    elsif t == spr_id(:arrow_u)
      @dx = 0; @dy = -1; sfx(:arrow_pad)
    elsif t == spr_id(:arrow_d)
      @dx = 0; @dy = 1; sfx(:arrow_pad)
    elsif t == spr_id(:warp)
      warps = mfind(:warp)
      j = 0
      while j < warps.size
        wcell = warps[j]
        if wcell[0] != @gx || wcell[1] != @gy
          @gx = wcell[0]
          @gy = wcell[1]
          @px = (@gx * @ts).to_f
          @py = (@gy * @ts).to_f
          spawn_sparks(@ox + @px + 8, @oy + @py + 8, 14, 12)
          sfx(:warp)
          break
        end
        j += 1
      end
    end

    check_goal_tile
  end

  def check_goal_tile
    t = mget(@gx, @gy)
    if t == spr_id(:goal) && all_foes_dead?
      @sliding = false
      @clear_t = 45
      @score += 500
      sfx(:clear)
      @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "STAGE CLEAR!", col: 10, t: 45 }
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

  def draw
    st = $stages[@stage_idx]
    cls(0)
    bg(:mountain, dim: 0.52, tint: "#78B8FF", scroll_x: @tick * 0.15, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    # Ice floor backdrop
    rectfill(ox, oy, @mw * @ts, @mh * @ts, 1, 0.85)
    map(st[:map], 0, 0, ox, oy)

    # Chests
    i = 0
    while i < @chests.size
      c = @chests[i]
      spr(:chest, ox + c[:gx] * @ts, oy + c[:gy] * @ts) unless c[:taken]
      i += 1
    end

    # Foes
    ef = (@tick / 12) % 2
    i = 0
    while i < @foes.size
      f = @foes[i]
      if f[:alive]
        spr(spr_id(f[:kind], ef), ox + f[:gx] * @ts, oy + f[:gy] * @ts)
      end
      i += 1
    end

    # Trails
    i = 0
    while i < @trails.size
      tr = @trails[i]
      spr(spr_id(:knight, 0), tr[:x] + sx_off, tr[:y] + sy_off, tr[:flip], nil, 0.0, 1.0, tr[:t] / 14.0)
      i += 1
    end

    # Player
    kf = (@tick / 10) % 2
    spr(spr_id(:knight, kf), ox + @px, oy + @py, @flip)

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

    # Subtle crystal :gpu lightmap
    render_to(@light_surf) do
      cls(1, 0.25)
      blend(:erase)
      circfill(ox + @px + 8, oy + @py + 8, 68, 7, 0.95)
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0, 1.0, :mul)

    # HUD
    rectfill(0, 0, @w, 22, 0, 0.78)
    print_text(st[:name], 8, 7, 12, 8, 1.0, :left, 0)
    print_text("MOVES:#{@moves}/#{st[:par]}  NOVA:#{@nova}", 312, 7, 10, 8, 1.0, :right, 0)

    rectfill(0, 224, @w, 16, 0, 0.75)
    goal_msg = all_foes_dead? ? "GOAL OPEN! SLIDE TO PORTAL" : "DEFEAT ALL FOES FIRST!"
    print_text("Z:NOVA  X:UNDO  R:RESET  | #{goal_msg}", 160, 228, all_foes_dead? ? 11 : 7, 8, 1.0, :center, 0)
  end
end

class ResultScene
  def initialize(score)
    @score = score
    @stars = save_get("stars", {})
    @total_stars = 0
    @stars.each { |_k, v| @total_stars += v.to_i }
    @tick = 0
    music(:waltz_bgm, true, 0.6)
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
    bg(:mountain, dim: 0.5, tint: "#90D0FF", scroll_x: @tick * 0.2, mirror_x: true)
    print_text("CITADEL CONQUERED!", 160, 44, 10, 16, 1.0, :center, 0, 1)
    rectfill(58, 86, 204, 66, 0, 0.82)
    rect(58, 86, 204, 66, 12, 1)
    print_text("FINAL SCORE : #{@score}", 160, 100, 7, 8, 1.0, :center, 0)
    print_text("TOTAL STARS : #{@total_stars} / 36", 160, 122, 10, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 186, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #161C34
C: #3888E8  # Knight / ice blue
D: #88D8FF  # Ice highlight
6: #B0C4D8  # Steel
7: #F4FAFF  # Snow white
8: #F03860  # Crimson plume / skull eyes
A: #FFE048  # Gold key / star

@SPRITE :knight 16x16 pal:1
.....118811.....
....11666611....
...1667777661...
...1611111161...
...161C77C161...
....11666611....
...1CC6666CC1...
..1CC1CCCC1CC1..
..161CCCCCC161..
....11CCCC11....
....161..161....
...111....111...
................
................
................
................
---
.....118811.....
....11666611....
...1667777661...
...1611111161...
...161C77C161...
....11666611....
...1CC6666CC1...
..1CC1CCCC1CC1..
..161CCCCCC161..
....11CCCC11....
.....161161.....
....111..111....
................
................
................
................

@SPRITE :slime 16x16 pal:1
................
.....111111.....
...11DDDDDD11...
..1DD77DDDDDD1..
.1DDD7DDDDDDDD1.
.1DDD1DDDD1DDD1.
.1DDD1DDDD1DDD1.
.1DDDDDDDDDDDD1.
..1CCCCCCCCCC1..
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
..11DDDDDDDD11..
.1DD77DDDDDDDD1.
.1DD1DDDDDD1DD1.
.1DD1DDDDDD1DD1.
.1DDDDDDDDDDDD1.
.1CCCCCCCCCCCC1.
..111111111111..
................
................
................
................
................
................

@SPRITE :skull 16x16 pal:1
....11111111....
...1777777771...
..177667766771..
..171817718171..
..177771177771..
...1777777771...
....171717171...
....11111111....
...1222222221...
....12211221....
................
................
................
................
................
................
---
....11111111....
...1777777771...
..177667766771..
..171817718171..
..177771177771..
...1777777771...
....171717171...
....11111111....
..122222222221..
...1221..1221...
................
................
................
................
................
................

@SPRITE :wall 16x16 pal:1
1111111111111111
177777D1777777D1
1DDDDDC1DDDDDDC1
1CCCCCC1CCCCCCC1
1111111111111111
177D177777D177D1
1DDC1DDDDDC1DDC1
1CCC1CCCCCC1CCC1
1111111111111111
177777D1777777D1
1DDDDDC1DDDDDDC1
1CCCCCC1CCCCCCC1
1111111111111111
1DDC1DDDDDC1DDC1
1CCC1CCCCCC1CCC1
1111111111111111

@SPRITE :thin_ice 16x16 pal:1
DDDDDDDDDDDDDDDD
D777D777777D777D
DD7D1DDDDDD1D7DD
DDDDD1D77D1DDDDD
DDDDDD1DD1DDDDDD
D77DDDD11DDDD77D
DDDDDD1DD1DDDDDD
DDDDD1DDDD1DDDDD
DDDD1DDDDDD1DDDD
CCCCCCCCCCCCCCCC
................
................
................
................
................
................

@SPRITE :hole 16x16 pal:1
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

@SPRITE :arrow_r 16x16 pal:1
................
......11........
......1A1.......
..11111AA1......
.1AAAAAAA11.....
.1A777777AA1....
.1AAAAAAA11.....
..11111AA1......
......1A1.......
......11........
................
................
................
................
................
................

@SPRITE :arrow_l 16x16 pal:1
................
........11......
.......1A1......
......1AA11111..
.....11AAAAAAA1.
....1AA777777A1.
.....11AAAAAAA1.
......1AA11111..
.......1A1......
........11......
................
................
................
................
................
................

@SPRITE :arrow_u 16x16 pal:1
................
.......11.......
......1AA1......
.....1A77A1.....
....1AA77AA1....
...1AAA77AAA1...
..1111A77A1111..
......1AA1......
......1AA1......
......1AA1......
......1111......
................
................
................
................
................

@SPRITE :arrow_d 16x16 pal:1
................
......1111......
......1AA1......
......1AA1......
......1AA1......
..1111A77A1111..
...1AAA77AAA1...
....1AA77AA1....
.....1A77A1.....
......1AA1......
.......11.......
................
................
................
................
................

@SPRITE :warp 16x16 pal:1
....11111111....
..11EEEEEEEE11..
.1EE77EEEE77EE1.
.1E711EEEE117E1.
1EE1DDDDDDDD1EE1
1EE1D77DD77D1EE1
1EE1DDDDDDDD1EE1
.1E711EEEE117E1.
.1EE77EEEE77EE1.
..11EEEEEEEE11..
....11111111....
................
................
................
................
................

@SPRITE :key 16x16 pal:1
.....11111......
....1AAAAA1.....
....1A711A1.....
....1AAAAA1.....
.....11A11......
.......1A1......
.......1AA1.....
.......1A1......
.......1AA1.....
.......111......
................
................
................
................
................
................

@SPRITE :door 16x16 pal:1
1111111111111111
1444444444444441
1499994444999941
1499994444999941
1444441AA1444441
1444441A71444441
1444441111444441
1444444444444441
1444444444444441
1444444444444441
1444444444444441
1444444444444441
1444444444444441
1444444444444441
1444444444444441
1111111111111111

@SPRITE :chest 16x16 pal:1
................
..111111111111..
.19999999999991.
.19AA999999AA91.
.111111AA111111.
.144441A7144441.
.14444111144441.
.14444444444441.
.11111111111111.
................
................
................
................
................
................
................

@SPRITE :goal 16x16 pal:1
....11111111....
..11BBBBBBBB11..
.1BB77777777BB1.
.1B7CCCCCCCC7B1.
.1BC77CCCC77CB1.
.1BCCCCCCCCCCB1.
.1BCCCCCCCCCCB1.
.1BC77CCCC77CB1.
.1B7CCCCCCCC7B1.
.1BB77777777BB1.
..11BBBBBBBB11..
....11111111....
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

@MAP :stage01 0 0
W = :wall
T = :thin_ice
H = :hole
> = :arrow_r
< = :arrow_l
^ = :arrow_u
v = :arrow_d
* = :warp
K = :key
D = :door
G = :goal
P = :spawn

WWWWWWWWWWWWWWWW
W..............W
W.P............W
W......W.......W
W..............W
W..W...........W
W.............GW
W.......W......W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage01
slime 112 32
slime 224 96

@MAP :stage02 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..TT..W.....W
W........W.....W
W..W...........W
W........TT...GW
W..............W
W....W.........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage02
slime 160 32
slime 224 80
chest 48 112

@MAP :stage03 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P.....v......W
W..............W
W..............W
W.......>.....GW
W..............W
W..W...........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage03
slime 128 32
slime 128 80
slime 224 80

@MAP :stage04 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P....*.......W
W..............W
WWWWWWWWWWWWWWWW
W..............W
W......*......GW
W..............W
W...W..........W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage04
slime 112 32
slime 224 96
chest 48 96

@MAP :stage05 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P....W....K..W
W..............W
W..............W
W..........WWWWW
W..........D..GW
W..........WWWWW
W..W...........W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage05
slime 112 32
skull 144 96

@MAP :stage06 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..TTT.......W
W....HHH.......W
W..........W...W
W......TTT....GW
W......HHH.....W
W..............W
W..W...........W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage06
slime 176 32
skull 192 80
chest 48 112

@MAP :stage07 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P....v.......W
W..............W
W..............W
W..>...>......GW
W..............W
W..^...<.......W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage07
slime 112 32
skull 112 80
slime 48 112

@MAP :stage08 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P..*.W......KW
W......W.......W
WWWWWWWW...WWWWW
W..........D..GW
W..*.......WWWWW
W..............W
W......W.......W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage08
slime 80 32
skull 176 32
slime 48 128

@MAP :stage09 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P...TTT......W
W.....HHH..W...W
W..............W
W..>..........GW
W..............W
W.....W........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage09
skull 176 32
skull 176 80
slime 48 80
chest 192 128

@MAP :stage10 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..v.....W..KW
W..............W
W....>.....WWWWW
W....HHHH..D..GW
W..........WWWWW
W..^...........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage10
slime 80 32
skull 224 32
slime 48 112

@MAP :stage11 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P..*.W..TT..GW
W......W.......W
WWWWWWWW.......W
W......W.......W
W..*...>....W..W
W......W.......W
W......W.......W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage11
skull 160 32
slime 208 32
skull 112 96
chest 48 128

@MAP :stage12 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P..v.W..*...KW
W......W.......W
W....>....WWWWWW
W..TTT....D...GW
W..HHH....WWWWWW
W....*.........W
W......W.......W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :stage12
skull 80 32
skull 224 32
slime 80 112
skull 160 112

@SFX :select
wave:organ freq:523->784 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:organ freq:523->659->1046 dur:0.16 env:arp vol:0.65

@SFX :slide
wave:sine freq:440->660 dur:0.09 env:decay vol:0.45

@SFX :bump
wave:triangle freq:140->80 dur:0.07 env:drop vol:0.55

@SFX :slash
wave:phaser freq:660->330 dur:0.12 env:decay vol:0.65

@SFX :nova
wave:organ freq:330->660->990->1320 dur:0.28 env:arp vol:0.7

@SFX :crack
wave:noise freq:900->300 dur:0.10 env:drop vol:0.5

@SFX :arrow_pad
wave:pulse12 freq:587->880 dur:0.09 env:decay vol:0.55

@SFX :warp
wave:phaser freq:440->1320->440 dur:0.20 env:vibrato vol:0.6

@SFX :unlock
wave:organ freq:659->988 dur:0.20 env:arp vol:0.65

@SFX :chest
wave:organ freq:523->659->784->1046 dur:0.24 env:arp vol:0.65

@SFX :undo
wave:sine freq:520->340 dur:0.09 env:decay vol:0.5

@SFX :fall
wave:saw freq:380->110 dur:0.22 env:drop vol:0.6

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.36 env:arp vol:0.7

@MUSIC :waltz_bgm
# 3/4 Crystal Waltz in C major (T132, 8 bars x 3 beats = 24 beats)
ch0 wave=organ vol=3 T132 L4 O5 e4. g8 c4 b4. g8 e4 f4 a4 g4 e2 r4 d4. f8 b4 a4. f8 d4 g4 f4 d4 c2 r4
ch1 wave=tri vol=3 T132 L4 O3 c4 g4 g4 e4 b4 b4 f4 c4 c4 c4 g4 g4 d4 a4 a4 g4 d4 d4 g4 d4 b4 c4 g4 r4
ch2 wave=sine vol=2 T132 L4 O4 r4 c4 c4 r4 g4 g4 r4 a4 a4 r4 g4 g4 r4 f4 f4 r4 b4 b4 r4 b4 b4 r4 e4 r4
ch3 wave=noise vol=1 T132 L16 O4 c r r r r r r r c r r r c r r r r r r r c r r r c r r r r r r r c r r r c r r r r r r r c r r r c r r r r r r r c r r r c r r r r r r r c r r r c r r r r r r r c r r r c r r r c r c r c r r r
