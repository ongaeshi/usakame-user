config(
  title: "CORAL ISLAND FARM",
  width: 480,
  height: 270,
  save_id: "coral_island_farm",
  save_salt: "p5g68cf8"
)

$cfg = {
  w: 480,
  h: 270,
  ts: 16,
  ox: 32,
  oy: 24,
  cols: 26,
  rows: 14,
  day_frames: 1800,
  move_spd: 1.65,
  seed_cost: 10,
  crop_price: 45,
  sprinkler_cost: 80,
  lighthouse_cost: 500
}

$tools = [
  { id: :hoe,       name: "HOE (TILL)",       col: 9 },
  { id: :seed,      name: "SEED (10G)",       col: 11 },
  { id: :water,     name: "WATERING CAN",     col: 12 },
  { id: :sprinkler, name: "SPRINKLER (80G)",  col: 10 }
]

class TitleScene
  def initialize
    @day = save_get("day", 1)
    @gold = save_get("gold", 50)
    @lh = save_get("lighthouse", false)
    @tick = 0
    music(:ryukyu_day, true, 0.68)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run FarmScene.new
    end
  end

  def draw
    cls(0)
    bg(:sky, dim: 0.35, tint: "#68D8E8", scroll_x: @tick * 0.15, mirror_x: true)

    f = (@tick / 14) % 2
    spr(spr_id(:farmer, f), 120, 152, false, nil, 0.0, 2.0)
    spr(:crop, 200, 158)
    spr(:sprinkler, 232, 158)
    spr(@lh ? :lighthouse_lit : :lighthouse_ruin, 320, 144, false, nil, 0.0, 2.0)

    print_text("CORAL ISLAND FARM", 240, 22, 10, 16, 1.0, :center, 0, 1)
    print_text("TROPICAL SLOW-LIFE ISLAND SIM", 240, 48, 7, 8, 1.0, :center, 0)

    rectfill(80, 70, 320, 60, 0, 0.78)
    rect(80, 70, 320, 60, 12, 1)
    print_text("ARROWS : WALK   Z / CLICK : USE TOOL / HARVEST", 240, 80, 7, 8, 1.0, :center, 0)
    print_text("X / WHEEL : SWITCH TOOL (HOE/SEED/WATER/SPRINKLER)", 240, 96, 11, 8, 1.0, :center, 0)
    print_text("VISIT HOUSE (TOP-LEFT) TO SLEEP & GROW CROPS!", 240, 112, 10, 8, 1.0, :center, 0)

    rectfill(114, 198, 252, 22, 0, 0.78)
    rect(114, 198, 252, 22, 5, 1)
    lh_str = @lh ? "REBUILT!" : "RUIN"
    print_text("DAY:#{@day}  GOLD:#{@gold}G  LIGHTHOUSE:#{lh_str}", 240, 205, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO SAIL", 240, 236, 10, 8, pulse, :center, 0)
  end
end

class FarmScene
  def initialize
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @cols = $cfg[:cols]
    @rows = $cfg[:rows]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @day_t = 0
    @is_night = false
    @tool_idx = 0
    @particles = []
    @popups = []

    map_use(:island)
    map_reset(:island)
    @day = save_get("day", 1)
    @gold = save_get("gold", 50)
    @lighthouse = save_get("lighthouse", false)
    load_saved_map

    @px = (@ox + 4 * @ts).to_f
    @py = (@oy + 4 * @ts).to_f
    @flip = false
    @dir_x = 0
    @dir_y = 1
    music(:ryukyu_day, true, 0.68)
  end

  def load_saved_map
    saved = save_get("island_tiles", nil)
    if saved && saved.is_a?(Array) && saved.size == @rows
      y = 0
      while y < @rows
        row = saved[y]
        x = 0
        while x < @cols
          v = row[x]
          mset(x, y, v) unless v.nil?
          x += 1
        end
        y += 1
      end
    end
    if @lighthouse
      lhs = mfind(:lighthouse_ruin)
      i = 0
      while i < lhs.size
        mset(lhs[i][0], lhs[i][1], :lighthouse_lit)
        i += 1
      end
    end
  end

  def save_progress
    grid = []
    y = 0
    while y < @rows
      row = []
      x = 0
      while x < @cols
        row << mget(x, y)
        x += 1
      end
      grid << row
      y += 1
    end
    save_set("island_tiles", grid)
    save_set("day", @day)
    save_set("gold", @gold)
    save_set("lighthouse", @lighthouse)
  end

  def blocked?(wx, wy)
    cx = ((wx - @ox) / @ts).to_i
    cy = ((wy - @oy) / @ts).to_i
    return true if cx < 0 || cx >= @cols || cy < 0 || cy >= @rows
    t = mget(cx, cy)
    t == spr_id(:water) || t == spr_id(:palm) || t == spr_id(:house) || t == spr_id(:lighthouse_ruin) || t == spr_id(:lighthouse_lit)
  end

  def update
    @tick += 1
    @day_t += 1
    if @day_t >= $cfg[:day_frames]
      advance_day
    end

    night_now = @day_t > ($cfg[:day_frames] * 0.62)
    if night_now != @is_night
      @is_night = night_now
      music(@is_night ? :ryukyu_night : :ryukyu_day, true, 0.68)
    end

    # Tool switch
    mw = mouse_wheel
    if btnp(2) || mw > 0.1
      @tool_idx = (@tool_idx + 1) % $tools.size
      sfx(:select)
    elsif mw < -0.1
      @tool_idx = (@tool_idx + $tools.size - 1) % $tools.size
      sfx(:select)
    end

    # Movement
    dx = 0.0
    dy = 0.0
    dx -= 1.0 if btn(:left)
    dx += 1.0 if btn(:right)
    dy -= 1.0 if btn(:up)
    dy += 1.0 if btn(:down)

    if dx != 0.0 || dy != 0.0
      @flip = (dx < 0.0) if dx != 0.0
      @dir_x = dx.to_i
      @dir_y = dy.to_i
      spd = $cfg[:move_spd]
      nx = @px + dx * spd
      ny = @py + dy * spd
      @px = nx unless blocked?(nx + 8, @py + 12)
      @py = ny unless blocked?(@px + 8, ny + 12)
    end

    # Target tile
    tx = ((@px + 8 - @ox) / @ts).to_i + @dir_x
    ty = ((@py + 8 - @oy) / @ts).to_i + @dir_y
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      if mx >= @ox && mx < @ox + @cols * @ts && my >= @oy && my < @oy + @rows * @ts
        ctx = ((mx - @ox) / @ts).to_i
        cty = ((my - @oy) / @ts).to_i
        if (ctx - ((@px + 8 - @ox) / @ts).to_i).abs <= 2 && (cty - ((@py + 8 - @oy) / @ts).to_i).abs <= 2
          tx = ctx
          ty = cty
        end
      end
    end

    if btnp(1) || btnp(:mouse_l)
      use_tool_at(tx, ty)
    end

    update_particles
    update_popups
  end

  def use_tool_at(tx, ty)
    return if tx < 0 || tx >= @cols || ty < 0 || ty >= @rows
    t = mget(tx, ty)
    px_w = @ox + tx * @ts + 8
    py_w = @oy + ty * @ts + 8

    # House -> Sleep & Advance Day
    if t == spr_id(:house)
      advance_day
      return
    end

    # Lighthouse -> Rebuild
    if t == spr_id(:lighthouse_ruin)
      if @gold >= $cfg[:lighthouse_cost]
        @gold -= $cfg[:lighthouse_cost]
        @lighthouse = true
        mset(tx, ty, :lighthouse_lit)
        spawn_sparks(px_w, py_w, 10, 18)
        @popups << { x: px_w, y: py_w - 10, txt: "LIGHTHOUSE REBUILT!", col: 10, t: 55 }
        sfx(:build)
        save_progress
      else
        @popups << { x: px_w, y: py_w - 8, txt: "NEED #{$cfg[:lighthouse_cost]}G", col: 8, t: 30 }
        sfx(:select)
      end
      return
    end

    # Auto-harvest ripe crop with any tool!
    if t == spr_id(:crop)
      mset(tx, ty, :soil)
      @gold += $cfg[:crop_price]
      spawn_sparks(px_w, py_w, 10, 10)
      @popups << { x: px_w, y: py_w - 6, txt: "+#{$cfg[:crop_price]}G", col: 10, t: 28 }
      sfx(:harvest)
      save_progress
      return
    end

    tool = $tools[@tool_idx][:id]
    if tool == :hoe
      if t == spr_id(:grass)
        mset(tx, ty, :soil)
        spawn_sparks(px_w, py_w, 4, 6)
        sfx(:till)
        save_progress
      end
    elsif tool == :seed
      if t == spr_id(:soil) || t == spr_id(:soil_wet)
        if @gold >= $cfg[:seed_cost]
          @gold -= $cfg[:seed_cost]
          mset(tx, ty, t == spr_id(:soil_wet) ? :seed_wet : :seed)
          spawn_sparks(px_w, py_w, 11, 6)
          sfx(:plant)
          save_progress
        else
          @popups << { x: px_w, y: py_w - 6, txt: "LOW GOLD!", col: 8, t: 24 }
        end
      end
    elsif tool == :water
      if t == spr_id(:soil)
        mset(tx, ty, :soil_wet)
        spawn_sparks(px_w, py_w, 12, 6)
        sfx(:water)
      elsif t == spr_id(:seed)
        mset(tx, ty, :seed_wet)
        spawn_sparks(px_w, py_w, 12, 6)
        sfx(:water)
      elsif t == spr_id(:sprout)
        mset(tx, ty, :sprout_wet)
        spawn_sparks(px_w, py_w, 12, 6)
        sfx(:water)
      end
    elsif tool == :sprinkler
      if t == spr_id(:grass) || t == spr_id(:soil)
        if @gold >= $cfg[:sprinkler_cost]
          @gold -= $cfg[:sprinkler_cost]
          mset(tx, ty, :sprinkler)
          spawn_sparks(px_w, py_w, 12, 10)
          @popups << { x: px_w, y: py_w - 6, txt: "SPRINKLER!", col: 12, t: 30 }
          sfx(:build)
          save_progress
        else
          @popups << { x: px_w, y: py_w - 6, txt: "NEED #{$cfg[:sprinkler_cost]}G", col: 8, t: 24 }
        end
      end
    end
  end

  def advance_day
    @day += 1
    @day_t = 0
    @is_night = false
    music(:ryukyu_day, true, 0.68)
    sfx(:morning)

    # Grow watered crops
    y = 0
    while y < @rows
      x = 0
      while x < @cols
        t = mget(x, y)
        if t == spr_id(:soil_wet)
          mset(x, y, :soil)
        elsif t == spr_id(:seed_wet)
          mset(x, y, :sprout)
        elsif t == spr_id(:sprout_wet)
          mset(x, y, :crop)
        end
        x += 1
      end
      y += 1
    end

    # Sprinklers water 3x3!
    sprinklers = mfind(:sprinkler)
    si = 0
    while si < sprinklers.size
      sc = sprinklers[si]
      dy = -1
      while dy <= 1
        dx = -1
        while dx <= 1
          nx = sc[0] + dx
          ny = sc[1] + dy
          if nx >= 0 && nx < @cols && ny >= 0 && ny < @rows
            nt = mget(nx, ny)
            mset(nx, ny, :soil_wet) if nt == spr_id(:soil)
            mset(nx, ny, :seed_wet) if nt == spr_id(:seed)
            mset(nx, ny, :sprout_wet) if nt == spr_id(:sprout)
          end
          dx += 1
        end
        dy += 1
      end
      si += 1
    end

    @popups << { x: 240, y: 120, txt: "GOOD MORNING! DAY #{@day}", col: 10, t: 48 }
    save_progress
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.7 + rand * 1.8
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
    prog = @day_t.to_f / $cfg[:day_frames]
    tint = prog < 0.45 ? "#78D8F0" : (prog < 0.65 ? "#E89858" : "#283868")
    bg(:sky, dim: prog > 0.62 ? 0.55 : 0.25, tint: tint, scroll_x: @tick * 0.1, mirror_x: true)

    map(:island, 0, 0, @ox, @oy)

    # Target cursor
    tx = ((@px + 8 - @ox) / @ts).to_i + @dir_x
    ty = ((@py + 8 - @oy) / @ts).to_i + @dir_y
    if tx >= 0 && tx < @cols && ty >= 0 && ty < @rows
      rect(@ox + tx * @ts, @oy + ty * @ts, @ts, @ts, $tools[@tool_idx][:col], 1, 0.85)
    end

    # Farmer
    pf = (@tick / 12) % 2
    spr(spr_id(:farmer, pf), @px, @py, @flip)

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

    # Nighttime lantern & lighthouse :gpu lightmap
    if prog > 0.55
      dark = ((prog - 0.55) / 0.45 * 0.65).clamp(0.0, 0.65)
      lhs = mfind(:lighthouse_lit)
      render_to(@light_surf) do
        cls(1, dark)
        blend(:erase)
        circfill(@px + 8, @py + 8, 52, 7, 0.92)
        li = 0
        while li < lhs.size
          c = lhs[li]
          circfill(@ox + c[0] * @ts + 8, @oy + c[1] * @ts + 8, 92, 7, 0.95)
          li += 1
        end
        blend(:normal)
      end
      draw_surface(@light_surf, 0, 0, 1.0, :mul)
    end

    # HUD
    rectfill(0, 0, @w, 20, 0, 0.78)
    tod = prog < 0.45 ? "DAY" : (prog < 0.65 ? "EVENING" : "NIGHT")
    print_text("DAY #{@day} (#{tod})", 10, 6, 10, 8, 1.0, :left, 0)
    print_text("GOLD: #{@gold}G  |  LIGHTHOUSE: #{@lighthouse ? 'REBUILT!' : '500G'}", 470, 6, 11, 8, 1.0, :right, 0)

    rectfill(0, 250, @w, 20, 0, 0.8)
    tool = $tools[@tool_idx]
    print_text("TOOL [X]: #{tool[:name]}", 12, 256, tool[:col], 8, 1.0, :left, 0)
    print_text("Z/CLICK: USE  |  HOUSE: SLEEP", 468, 256, 7, 8, 1.0, :right, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #161C24
3: #208848  # Grass shadow
B: #48C868  # Grass / sprout
C: #30A8E8  # Coral sea
D: #80E0FF  # Sea foam
4: #8A5430  # Soil / wood
9: #E89838  # Sand / ripe crop
A: #FFE448  # Sun / gold / lighthouse
8: #E84050  # House roof

@SPRITE :farmer 16x16 pal:1
....11111111....
...1AAAAAAAA1...
..1A99999999A1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11CCCCCC11...
..1FFC4444CFF1..
..111CCCCCC111..
....14411441....
....14411441....
....111..111....
................
................
................
---
....11111111....
...1AAAAAAAA1...
..1A99999999A1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11CCCCCC11...
..1FFC4444CFF1..
..111CCCCCC111..
.....141141.....
....141..141....
....11....11....
................
................
................

@SPRITE :water 16x16 pal:1
CCCCCCCCCCCCCCCC
CCDDCCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCCDDCCDCCCCCC
CCCCCCCCCCCCCCCC
CCDDCCCCCCCCCCCC
CCCCCCCCCCDDCCCC
CCCCCCCCCCCCCCCC
CCDDCCCCCCC77CCC
CCCCCCCCCCCCCCCC
CCCCCDDCCDCCCCCC
CCCCCCCCCCCCCCCC
CCDDCCCCCCCCCCCC
CCCCCCCCCCDDCCCC
CCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCC

@SPRITE :sand 16x16 pal:1
9999999999999999
99AA999999999999
9999999999AA9999
9999999999999999
9999AA9999999999
999999999999AA99
9999999999999999
99AA999999999999
99999999AA999999
9999999999999999
999999999999AA99
9999AA9999999999
9999999999999999
99999999AA999999
99AA999999999999
9999999999999999

@SPRITE :grass 16x16 pal:1
BBBBBBBBBBBBBBBB
BB33BBBBBBBBBBBB
BBBBBBBBBB33BBBB
BBBBBBBBBBBBBBBB
BBBB33BBBBBBBBBB
BBBBBBBBBBBB33BB
BBBBBBBBBBBBBBBB
BB33BBBBBBBBBBBB
BBBBBBBB33BBBBBB
BBBBBBBBBBBBBBBB
BBBBBBBBBBBB33BB
BBBB33BBBBBBBBBB
BBBBBBBBBBBBBBBB
BBBBBBBB33BBBBBB
BB33BBBBBBBBBBBB
BBBBBBBBBBBBBBBB

@SPRITE :soil 16x16 pal:1
4444444444444444
4994444444444994
4444499444444444
4444444449944444
4444444444444444
4994444444444994
4444499444444444
4444444449944444
4444444444444444
4994444444444994
4444499444444444
4444444449944444
4444444444444444
4994444444444994
4444499444444444
4444444444444444

@SPRITE :soil_wet 16x16 pal:1
1144114411441144
1444144414441444
44C4444444C44444
4444444444444444
1144114411441144
1444144414441444
44C4444444C44444
4444444444444444
1144114411441144
1444144414441444
44C4444444C44444
4444444444444444
1144114411441144
1444144414441444
44C4444444C44444
4444444444444444

@SPRITE :seed 16x16 pal:1
4444444444444444
4444444444444444
4441A144441A1444
4444444444444444
4444444444444444
4444441A14444444
4444444444444444
4441A144441A1444
4444444444444444
4444444444444444
4444441A14444444
4444444444444444
4444444444444444
4444444444444444
4444444444444444
4444444444444444

@SPRITE :seed_wet 16x16 pal:1
1144114411441144
1444144414441444
4441A144441A1444
44C4444444C44444
1144114411441144
1444141A14441444
4444444444444444
4441A144441A1444
1144114411441144
1444144414441444
44C4441A14C44444
4444444444444444
1144114411441144
1444144414441444
4444444444444444
4444444444444444

@SPRITE :sprout 16x16 pal:1
4444444444444444
4444444444444444
4444114441144444
4441BB141BB14444
4441BB111BB14444
4444111B11144444
4444441B14444444
4444441314444444
4444444444444444
4444114441144444
4441BB141BB14444
4444111B11144444
4444441314444444
4444444444444444
4444444444444444
4444444444444444

@SPRITE :sprout_wet 16x16 pal:1
1144114411441144
1444144414441444
4444114441144444
4441BB141BB14444
1141BB111BB11144
1444111B11141444
44C4441B14C44444
4444441314444444
1144114411441144
1444114441141444
4441BB141BB14444
4444111B11144444
1144111311441144
1444144414441444
4444444444444444
4444444444444444

@SPRITE :crop 16x16 pal:1
4444111111114444
4441AAAAAAAA1444
441AA77AAAAAA144
441AAAAAAAAAA144
441AA999999AA144
4441AAAAAAAA1444
44441BBBBBB14444
4444413333144444
4444441331444444
4444441331444444
4444444444444444
4444444444444444
4444444444444444
4444444444444444
4444444444444444
4444444444444444

@SPRITE :sprinkler 16x16 pal:1
................
.......11.......
......1DD1......
.....1CCCC1.....
....1CCCCCC1....
.....11CC11.....
......1661......
.....166661.....
....16666661....
....11111111....
................
................
................
................
................
................

@SPRITE :palm 16x16 pal:1
..1111....1111..
.1BBBB1111BBBB1.
1BB33BBBBBB33BB1
.111111BB111111.
..1BB314413BB1..
..111.1441.111..
......1441......
......1441......
......1441......
......1441......
......1441......
......1111......
................
................
................
................

@SPRITE :house 16x16 pal:1
......1111......
....11888811....
..118888888811..
.18888888888881.
1111111111111111
.1FFFFFFFFFFFF1.
.1FFCC1FF1AA1F1.
.1FFCC1FF1AA1F1.
.1FFFF1FF1111F1.
.1FFFF1441FFFF1.
.1FFFF1441FFFF1.
.11111111111111.
................
................
................
................

@SPRITE :lighthouse_ruin 16x16 pal:1
................
................
................
....11111111....
...1666666661...
...1655555561...
...1666666661...
..166666666661..
..165555555561..
..166666666661..
..111111111111..
................
................
................
................
................

@SPRITE :lighthouse_lit 16x16 pal:1
.....111111.....
....1AAAAAA1....
...1AA7777AA1...
....11111111....
....18888881....
...1777777771...
...1888888881...
..177777777771..
..188888888881..
..177777777771..
..111111111111..
................
................
................
................
................

@MAP :island 0 0
~ = :water
S = :sand
G = :grass
P = :palm
H = :house
L = :lighthouse_ruin
D = :soil

~~~~~~~~~~~~~~~~~~~~~~~~~~
~SSSSSSSSSSSSSSSSSSSSSSSS~
~SPSSGGGGGGGGGGGGGGGGSSPS~
~SSSGGGGGGGGGGGGGGGGGGSSS~
~SSGGHGGGGGGGGGGGGGGGGGGS~
~SSGGGGGGGGGGGGGGGGGGGGGS~
~SSGGGGGGGDDDDGGGGGGGGGGS~
~SSGGGGGGGDDDDGGGGGGGGGGS~
~SSGGGGGGGDDDDGGGGGGGGGGS~
~SSGGGGGGGGGGGGGGGGGGGGGS~
~SSSGGGGGGGGGGGGGGGGGGSLS~
~SPSSGGGGGGGGGGGGGGGGSSPS~
~SSSSSSSSSSSSSSSSSSSSSSSS~
~~~~~~~~~~~~~~~~~~~~~~~~~~

@SFX :select
wave:sine freq:440->587 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:sine freq:523->784->1046 dur:0.15 env:arp vol:0.6

@SFX :till
wave:triangle freq:180->90 dur:0.10 env:drop vol:0.6

@SFX :plant
wave:sine freq:523->784 dur:0.10 env:decay vol:0.55

@SFX :water
wave:noise freq:1200->500 dur:0.15 env:decay vol:0.5

@SFX :harvest
wave:organ freq:523->659->784->1046 dur:0.22 env:arp vol:0.65

@SFX :build
wave:organ freq:392->523->784->1046 dur:0.30 env:arp vol:0.7

@SFX :morning
wave:sine freq:523->659->784->1046 dur:0.38 env:arp vol:0.65

@MUSIC :ryukyu_day
# Okinawa Ryukyu Scale (C, E, F, G, B) @ T92, 8 bars = 32 beats
ch0 wave=sine vol=3 T92 L8 O5 c4 e8 f8 g4 e4 f8 g8 b4 O6 c2 O5 b8 g8 f8 e8 c4 e4 f8 e8 c8 O4 b8 O5 c2 c4 e8 f8 g4 b4 O6 c4 O5 b8 g8 f4 e4 c4 e8 f8 g4 f8 e8 c2 r2
ch1 wave=tri vol=3 T92 L8 O3 c4 g4 c4 g4 f4 c4 g4 d4 f4 c4 c4 g4 f4 g4 c4 g4 c4 g4 e4 b4 f4 c4 g4 d4 f4 c4 g4 d4 c4 g4 c2
ch2 wave=organ vol=2 T92 L8 O4 r2 g4 r4 f4 r4 e4 r4 f4 r4 e4 r4 f4 r4 e4 r4 r2 g4 r4 a4 r4 g4 r4 f4 r4 g4 r4 e4 r4 r2
ch3 wave=noise vol=1 T92 L16 O4 c r r r r r r r c r r r c r r r c r r r r r r r c r r r c r r r c r r r r r r r c r r r c r r r c r r r r r r r c r c r c r r r c r r r r r r r c r r r c r r r c r r r r r r r c r r r c r r r c r r r r r r r c r r r c r r r c r r r r r r r c r c r c r r r
@MUSIC :ryukyu_night
# Okinawa Ryukyu Night Lullaby @ T80, 8 bars = 32 beats
ch0 wave=tri vol=3 T80 L8 O5 e4 g4 f4 e4 c2 r2 b4 g4 f4 e4 f4 g4 e2 c4 e4 g4 b4 O6 c2 O5 b4 g4 f4 e4 c4 O4 b8 g8 O5 c2 r2
ch1 wave=sine vol=3 T80 L8 O3 c4 g4 f4 c4 c4 g4 c4 g4 g4 d4 f4 c4 f4 g4 c4 g4 c4 g4 e4 b4 f4 c4 g4 d4 f4 c4 g4 d4 c4 g4 c2
ch2 wave=sine vol=2 T80 L8 O4 r2 a4 r4 e4 r4 e4 r4 r2 a4 r4 a4 r4 g4 r4 r2 b4 r4 a4 r4 g4 r4 a4 r4 g4 r4 e4 r4 r2
ch3 wave=noise vol=1 T80 L16 O4 c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r c r r r r r r r r r r r c r r r
