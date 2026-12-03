config(
  title: "MAGMA CART RUSH",
  width: 320,
  height: 240,
  save_id: "magma_cart_rush",
  save_salt: "p5g62mc2"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  grav: 0.28,
  jump_vy: -4.9,
  max_fall: 5.2,
  max_hp: 3,
  inv_frames: 50
}

$mines = [
  { map: :mine1, name: "MINE 1: COAL SHAFT",  spd: 2.25, tint: "#B86038" },
  { map: :mine2, name: "MINE 2: IRON VEIN",   spd: 2.55, tint: "#C87830" },
  { map: :mine3, name: "MINE 3: CRYSTAL CAVE",spd: 2.80, tint: "#9050B8" },
  { map: :mine4, name: "MINE 4: LAVA BRIDGE", spd: 3.05, tint: "#D04028" },
  { map: :mine5, name: "MINE 5: MAGMA CORE",  spd: 3.30, tint: "#E82820" }
]

class TitleScene
  def initialize
    @best_score = save_get("best_score", 0)
    @best_ores = save_get("best_ores", 0)
    @s_ranks = save_get("s_ranks", 0)
    @tick = 0
    music(:cart_bgm, true, 0.72)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run CartScene.new(0, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.55, tint: "#C85828", scroll_x: @tick * 0.6, mirror_x: true)

    # Magma embers
    blend(:add)
    i = 0
    while i < 18
      ex = ((i * 43 + @tick * 0.5) % 320).to_i
      ey = (240 - ((@tick * (0.9 + (i % 3) * 0.35) + i * 31) % 240)).to_i
      circfill(ex, ey, 2 + (i % 2), i % 2 == 0 ? 9 : 10, 0.45)
      i += 1
    end
    blend(:normal)

    # Demo rails & cart
    x = -((@tick * 2) % 16)
    while x < 336
      spr(:rail, x, 152)
      x += 16
    end
    f = (@tick / 6) % 2
    bob = (sin(@tick * 0.35) * 1.2).to_i
    spr(spr_id(:cart, f), 144, 136 + bob, false, nil, 0.0, 2.0)
    spr(:gem, 84, 128 + (sin(@tick * 0.1) * 4).to_i)
    spr(:ore, 224, 128 + (cos(@tick * 0.1) * 4).to_i)

    print_text("MAGMA CART RUSH", 160, 22, 10, 16, 1.0, :center, 0, 1)
    print_text("RAIL SWITCH & MINECART DASH", 160, 44, 7, 8, 1.0, :center, 0)

    rectfill(42, 64, 236, 48, 0, 0.78)
    rect(42, 64, 236, 48, 9, 1)
    print_text("Z : JUMP OVER GAPS & BOULDERS", 160, 72, 10, 8, 1.0, :center, 0)
    print_text("X / UP / DOWN : FLIP RAIL SWITCH", 160, 86, 11, 8, 1.0, :center, 0)
    print_text("WATCH OUT FOR CRUMBLING BRIDGES!", 160, 100, 14, 8, 1.0, :center, 0)

    rectfill(46, 174, 228, 20, 0, 0.78)
    rect(46, 174, 228, 20, 5, 1)
    print_text("BEST:#{@best_score}  ORES:#{@best_ores}  S-RANKS:#{@s_ranks}/5", 160, 180, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO RIDE", 160, 208, 10, 8, pulse, :center, 0)
  end
end

class CartScene
  def initialize(mine_idx, score, ores_total)
    @mine_idx = mine_idx
    @score = score
    @ores_total = ores_total
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @light_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @flash = 0.0
    @clear_t = 0
    @dead_t = 0
    @banner_t = 80
    load_mine(@mine_idx)
  end

  def load_mine(idx)
    m = $mines[idx]
    map_use(m[:map])
    map_reset(m[:map])
    sz = map_size
    @mw = sz[0]
    @mh = sz[1]
    @ww = @mw * @ts
    @wh = @mh * @ts

    spawns = mfind(:spawn)
    if spawns.size > 0
      sp = spawns[0]
      @px = (sp[0] * @ts).to_f
      @py = (sp[1] * @ts - 14).to_f
      mdel(sp[0], sp[1])
    else
      @px = 32.0
      @py = 144.0
    end

    @vx = m[:spd]
    @vy = 0.0
    @on_rail = false
    @hp = $cfg[:max_hp]
    @inv = 0
    @switch_dir = 0 # 0: straight/up, 1: down
    @mine_ores = 0
    @particles = []
    @popups = []
    @bats = []

    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      if o[:type].to_sym == :bat
        @bats << { x: o[:x].to_f, y: o[:y].to_f, base_y: o[:y].to_f, phase: i * 1.1 }
      end
      i += 1
    end

    @cam_x = 0.0
    @banner_t = 80
  end

  def rail_tile?(t)
    t == spr_id(:rail) || t == spr_id(:bridge) || t == spr_id(:switch_up) || t == spr_id(:switch_dn) || t == spr_id(:stone)
  end

  def toggle_switches
    @switch_dir = 1 - @switch_dir
    sfx(:switch)
    # Flip nearby ahead switch tiles visually
    cx0 = ((@px + 16) / @ts).to_i
    cx1 = (cx0 + 12).clamp(0, @mw - 1)
    cy = 0
    while cy < @mh
      cx = cx0
      while cx <= cx1
        t = mget(cx, cy)
        if t == spr_id(:switch_up)
          mset(cx, cy, :switch_dn)
        elsif t == spr_id(:switch_dn)
          mset(cx, cy, :switch_up)
        end
        cx += 1
      end
      cy += 1
    end
  end

  def update
    @tick += 1
    @banner_t -= 1 if @banner_t > 0
    @shake *= 0.85 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1
    @flash *= 0.84 if @flash > 0.02

    if @dead_t > 0
      @dead_t -= 1
      load_mine(@mine_idx) if @dead_t == 0
      return
    end

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        if @mine_idx + 1 < $mines.size
          run CartScene.new(@mine_idx + 1, @score, @ores_total)
        else
          s_cnt = save_get("s_ranks", 0)
          new_s = @ores_total >= 30 ? 5 : (@ores_total / 6).clamp(1, 5)
          save_set("s_ranks", new_s) if new_s > s_cnt
          bs = save_get("best_score", 0)
          save_set("best_score", @score) if @score > bs
          bo = save_get("best_ores", 0)
          save_set("best_ores", @ores_total) if @ores_total > bo
          run ResultScene.new(@score, @ores_total, new_s)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    @inv -= 1 if @inv > 0

    if btnp(2) || btnp(:up) || btnp(:down)
      toggle_switches
    end

    if btnp(1) && @on_rail
      @vy = $cfg[:jump_vy]
      @on_rail = false
      spawn_sparks(@px + 8, @py + 15, 10, 6)
      sfx(:jump)
    end

    # Horizontal advance
    m = $mines[@mine_idx]
    @vx = m[:spd]
    @px += @vx

    # Vertical gravity & rail landing
    prev_py = @py
    @vy += $cfg[:grav]
    @vy = $cfg[:max_fall] if @vy > $cfg[:max_fall]
    @py += @vy

    ts = @ts
    cx = ((@px + 8) / ts).to_i
    foot_cy = ((@py + 16) / ts).to_i
    @on_rail = false

    if cx >= 0 && cx < @mw && foot_cy >= 0 && foot_cy < @mh
      t = mget(cx, foot_cy)
      if @vy >= 0 && rail_tile?(t) && (prev_py + 16) <= foot_cy * ts + 8
        @py = (foot_cy * ts - 16).to_f
        @vy = 0.0
        @on_rail = true
        if (@tick % 3) == 0
          @particles << { x: @px + 2, y: @py + 15, vx: -1.4, vy: -0.6 - rand * 0.6, col: 9, t: 10, max_t: 10 }
        end
        if t == spr_id(:bridge)
          mdel(cx, foot_cy)
          spawn_sparks(cx * ts + 8, foot_cy * ts + 4, 4, 5)
          sfx(:crumble, -1, 0.55)
        elsif t == spr_id(:switch_dn)
          @py += 16.0
          @on_rail = false
        end
      end
    end

    # Collectibles & hazards in cart bounding box
    bx0 = ((@px + 2) / ts).to_i
    bx1 = ((@px + 13) / ts).to_i
    by0 = ((@py + 2) / ts).to_i
    by1 = ((@py + 14) / ts).to_i
    ty = by0
    while ty <= by1
      tx = bx0
      while tx <= bx1
        if tx >= 0 && tx < @mw && ty >= 0 && ty < @mh
          tile = mget(tx, ty)
          if tile == spr_id(:ore)
            mdel(tx, ty)
            @ores_total += 1
            @mine_ores += 1
            @score += 100
            spawn_sparks(tx * ts + 8, ty * ts + 8, 10, 8)
            @popups << { x: tx * ts + 8, y: ty * ts, txt: "+100", col: 10, t: 24 }
            sfx(:ore, -1, 0.85, 1.0 + (@mine_ores % 5) * 0.08)
          elsif tile == spr_id(:gem)
            mdel(tx, ty)
            @ores_total += 2
            @mine_ores += 2
            @score += 250
            spawn_sparks(tx * ts + 8, ty * ts + 8, 12, 10)
            @popups << { x: tx * ts + 8, y: ty * ts, txt: "GEM +250", col: 12, t: 30 }
            sfx(:ore, -1, 0.9, 1.4)
          elsif tile == spr_id(:boulder)
            mdel(tx, ty)
            hurt_cart(1)
          elsif tile == spr_id(:goal)
            @clear_t = 50
            @score += 500
            sfx(:clear)
            @popups << { x: @px + 8, y: @py - 8, txt: "MINE CLEAR!", col: 10, t: 50 }
          end
        end
        tx += 1
      end
      ty += 1
    end

    # Bats
    i = 0
    while i < @bats.size
      b = @bats[i]
      b[:y] = b[:base_y] + sin(@tick * 0.09 + b[:phase]) * 14.0
      if (b[:x] - @px).abs < 12 && (b[:y] - @py).abs < 12
        hurt_cart(1)
      end
      i += 1
    end

    # Lava pit fall
    if @py > @wh - 18
      hurt_cart(99)
    end

    # Particles & Popups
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
      p[:y] -= 0.45
      p[:t] -= 1
      @popups.delete_at(i) if p[:t] <= 0
      i -= 1
    end

    @cam_x = (@px - 72.0).clamp(0.0, (@ww - @w).clamp(0, 9999).to_f)
  end

  def hurt_cart(dmg)
    return if @inv > 0 || @dead_t > 0 || @clear_t > 0
    @hp -= dmg
    @inv = $cfg[:inv_frames]
    @hitstop = 4
    @shake = 5.5
    @flash = 0.42
    @vy = -2.5
    sfx(:hit)
    if @hp <= 0
      @hp = 0
      @dead_t = 45
      spawn_sparks(@px + 8, @py + 8, 8, 14)
      sfx(:gameover)
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.8 + rand * 2.4
      @particles << { x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 15, max_t: 15 }
      i += 1
    end
  end

  def draw
    m = $mines[@mine_idx]
    cls(0)
    bg(:cave, dim: 0.52, tint: m[:tint], scroll_x: @cam_x * 0.35, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    cx = @cam_x.to_i + sx_off
    cy = sy_off

    camera(cx, cy)
    map(m[:map], 0, 0, 0, 0)

    # Lava floor glow
    rectfill(cx, @wh - 16, @w, 16, 8, 0.85)
    rectfill(cx, @wh - 16, @w, 3, 10, 0.9)

    # Bats
    bf = (@tick / 8) % 2
    i = 0
    while i < @bats.size
      b = @bats[i]
      spr(spr_id(:bat, bf), b[:x], b[:y])
      i += 1
    end

    # Cart
    if @dead_t == 0 && (@inv == 0 || (@inv % 4) < 2)
      cf = (@tick / 4) % 2
      spr(spr_id(:cart, cf), @px, @py)
    end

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

    # Headlight & magma :gpu lightmap
    render_to(@light_surf) do
      cls(1, 0.45)
      blend(:erase)
      px_s = @px + 12 - cx
      py_s = @py + 8 - cy
      circfill(px_s, py_s, 42, 7, 0.92)
      trifill(px_s, py_s - 4, px_s + 115, py_s - 38, px_s + 115, py_s + 38, 7, 0.85)
      rectfill(0, @h - 26, @w, 26, 7, 0.75)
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
    print_text(m[:name], 160, 5, 7, 8, 1.0, :center, 0)
    print_text("ORE:#{@ores_total} #{@score}", 314, 5, 10, 8, 1.0, :right, 0)

    if @banner_t > 0
      a = (@banner_t / 22.0).clamp(0.0, 1.0)
      rectfill(44, 96, 232, 28, 0, 0.8 * a)
      rect(44, 96, 232, 28, 9, 1, a)
      print_text(m[:name], 160, 106, 10, 8, a, :center, 0)
    end
  end
end

class ResultScene
  def initialize(score, ores, s_ranks)
    @score = score
    @ores = ores
    @s_ranks = s_ranks
    @tick = 0
    music(:cart_bgm, true, 0.6)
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
    bg(:cave, dim: 0.55, tint: "#D07030", scroll_x: @tick * 0.3, mirror_x: true)
    print_text("ALL MINES CLEARED!", 160, 42, 10, 16, 1.0, :center, 0, 1)
    rectfill(56, 82, 208, 76, 0, 0.82)
    rect(56, 82, 208, 76, 9, 1)
    print_text("FINAL SCORE : #{@score}", 160, 96, 7, 8, 1.0, :center, 0)
    print_text("ORES MINED  : #{@ores}", 160, 114, 12, 8, 1.0, :center, 0)
    print_text("RANK        : #{@ores >= 30 ? 'S' : 'A'}", 160, 132, 10, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 192, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #1C1218
4: #7A4424  # Cart wood
9: #D87A28  # Cart highlight / lantern
8: #F03828  # Magma red
A: #FFE040  # Gold ore / headlight
6: #98A4B8  # Steel rail
C: #38C8FF  # Crystal gem

@SPRITE :cart 16x16 pal:1
................
......1111......
....11AAAA11....
...1999999991...
..144444444441..
..149944449941..
..144444444441..
..166666666661..
..111111111111..
...1671..1671...
...111....111...
................
................
................
................
................
---
................
......1111......
....11AAAA11....
...1999999991...
..144444444441..
..149944449941..
..144444444441..
..166666666661..
..111111111111..
...1761..1761...
...111....111...
................
................
................
................
................

@SPRITE :rail 16x16 pal:1
1777777777777771
1666666666666661
1441144114411441
111..11..11..111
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
................
................

@SPRITE :bridge 16x16 pal:1
1999199919991991
1444144414441441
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
................
................
................
................

@SPRITE :switch_up 16x16 pal:1
1BBBBBBBBBBBBBB1
1B77B77B77B77BB1
1441144114411441
111..11..11..111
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
................
................

@SPRITE :switch_dn 16x16 pal:1
1888888888888881
18AA8AA8AA8AA881
1441144114411441
111..11..11..111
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
................
................

@SPRITE :stone 16x16 pal:1
1111111111111111
1666651666666651
1555551555555551
1111111111111111
1551555551555551
1551555551555551
1111111111111111
1666651666666651
1555551555555551
1111111111111111
1551555551555551
1551555551555551
1111111111111111
1666651666666651
1555551555555551
1111111111111111

@SPRITE :ore 16x16 pal:1
................
.....111111.....
...11AAAAAA11...
..1AA77AAAA991..
..1AA7AAAAA991..
..1AAAAAAAA991..
...1199999911...
.....111111.....
................
................
................
................
................
................
................
................

@SPRITE :gem 16x16 pal:1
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

@SPRITE :boulder 16x16 pal:1
....11111111....
..116666655511..
.16677665555551.
.16666555544551.
1555555544445551
1555544444455551
.15555555555551.
..115555555511..
....11111111....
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
1221..1111..1221
1222112222112221
1212228228222121
11.1222222221.11
....11222211....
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
....11....11....
...1221111221...
..122222222221..
..122282282221..
...1122222211...
....11222211....
.....11..11.....
................
................
................
................
................
................
................
................

@SPRITE :goal 16x16 pal:1
1111111111111111
1AAAAAAAAAAAAAA1
1A777777777777A1
1A711111111117A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1A71........17A1
1111........1111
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

@MAP :mine1 0 0
R = :rail
B = :bridge
U = :switch_up
D = :switch_dn
S = :stone
O = :ore
J = :gem
X = :boulder
G = :goal
P = :spawn

........................................................................
........................................................................
........................................................................
........................................................................
........................................................................
....................O..O..O...........................J..J..............
...................RRRRRRRRR.............O..O..O.....RRRRRRRR...........
........................................RRRRRRRRR.......................
......O..O......X..............O..O...............................X...G.
..P..RRRRRRRR..RRRRR..BBBB..RRRRRRU..R...............RRRRR..BBBB..RRRRRR
SSSSSSSSSSSSSSSSSS..SSSSSSSSSSSSS..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..SSSSS
........................................................................
........................................................................
........................................................................
........................................................................

@OBJECTS :mine1
bat 288 96
bat 576 80
bat 880 96

@MAP :mine2 0 0
........................................................................
........................................................................
........................................................................
........................................................................
.....................J..J..............................O..O..O..........
....................RRRRRRRR..........................RRRRRRRRR.........
..........O..O...................O..O......X............................
.........RRRRRR.................RRRRRRU..RRRRR..........................
......X..........X........O..O.........................X.......J......G.
..P..RRRRR..BBBB..RRRRR..RRRRRR........RRRRR..BBBB..RRRRR..RRRRRRRRRRRRR
SSSSSSSSSS..SSSSSSSSSSSSSSSSSSS..SSSSSSSSSSS..SSSSSSSSSSSSSSSSSSSSSSSSSS
........................................................................
........................................................................
........................................................................
........................................................................

@OBJECTS :mine2
bat 256 80
bat 496 96
bat 768 80
bat 960 96

@MAP :mine3 0 0
........................................................................
........................................................................
........................................................................
........................................................................
.........................J..J..........................J..J.............
........................RRRRRRR.......................RRRRRRR...........
..............O..O...............O..O.....X.............................
.............RRRRRRU..R.........RRRRRR..RRRRR...........................
......X.................X..O..........................X........O..O...G.
..P..RRRRR..BBBB..RRRRRRRRRRRR........BBBB..RRRRRU..RRRRR..RRRRRRRRRRRRR
SSSSSSSSSS..SSSSSSSSSSSSSSSSSS..SSSS..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS
........................................................................
........................................................................
........................................................................
........................................................................

@OBJECTS :mine3
bat 224 80
bat 448 80
bat 672 96
bat 912 80

@MAP :mine4 0 0
........................................................................
........................................................................
........................................................................
........................................................................
.........................J..J..............................J..J.........
........................RRRRRRR...........................RRRRRRR.......
..............O..O...................O..O.....X.........................
.............RRRRRRU..R.............RRRRRR..RRRRR.......................
......X.................X.....O..O....................X........O..O...G.
..P..RRRRR..BBBB..RRRRRRRR..BBBB..R.........BBBB..RRRRRU..RRRRR..RRRRRRR
SSSSSSSSSS..SSSS..SSSSSSSS..SSSS..SSSSSSSS..SSSSSSSSSSSSSSSSSSSSSSSSSSSS
........................................................................
........................................................................
........................................................................
........................................................................

@OBJECTS :mine4
bat 208 80
bat 432 80
bat 656 80
bat 880 96
bat 1024 80

@MAP :mine5 0 0
........................................................................
........................................................................
........................................................................
........................................................................
.........................J..J..........................J..J.............
........................RRRRRRR.......................RRRRRRR...........
.............O..O..X.............O..O......X............................
............RRRRRRRRU..R........RRRRRRU..RRRRR..........................
......X....................O..O........................X.......J..J...G.
..P..RRRRR..BBBB..RRRRR..BBBB..R........BBBB..RRRRR..RRRRR..RRRRRRRRRRRR
SSSSSSSSSS..SSSS..SSSSSSSSSSSS..SSSSSS..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS
........................................................................
........................................................................
........................................................................
........................................................................

@OBJECTS :mine5
bat 192 80
bat 384 80
bat 592 80
bat 800 80
bat 992 80

@SFX :select
wave:saw freq:520->780 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:saw freq:440->660->880 dur:0.15 env:arp vol:0.6

@SFX :jump
wave:pulse freq:260->540 dur:0.12 env:decay vol:0.55

@SFX :switch
wave:pulse12 freq:720->480 dur:0.08 env:decay vol:0.55

@SFX :ore
wave:organ freq:660->990->1320 dur:0.16 env:arp vol:0.65

@SFX :crumble
wave:noise freq:320->110 dur:0.10 env:drop vol:0.5

@SFX :hit
wave:saw freq:180->65 dur:0.18 env:drop vol:0.75

@SFX :clear
wave:organ freq:440->554->659->880 dur:0.35 env:arp vol:0.7

@SFX :gameover
wave:saw freq:294->196->110 dur:0.42 env:drop vol:0.7

@MUSIC :cart_bgm
# Country Shuffle Bounce in G major (T164, 8 bars = 32 beats)
ch0 wave=saw vol=3 T164 L8 O4 g8 r8 b8 d8 O5 g4 r8 e8 d8 b8 g8 a8 b4 r4 a8 g8 e8 d8 g8 a8 b8 d8 e4 d4 b4 r4 g8 r8 b8 d8 O5 g4 e8 d8 b8 g8 a8 b8 O5 d4 r4 c8 b8 a8 g8 e8 d8 g8 b8 g2 r2
ch1 wave=pulse vol=3 T164 L8 O3 g4 d4 g4 d4 c4 g4 d4 a4 g4 d4 c4 g4 d4 a4 d4 a4 g4 d4 g4 d4 c4 g4 b4 g4 a4 e4 d4 a4 g4 d4 g4 r4
ch2 wave=tri vol=2 T164 L8 O4 r4 b4 r4 b4 r4 e4 r4 d4 r4 b4 r4 e4 r4 f#4 r4 f#4 r4 b4 r4 b4 r4 e4 r4 d4 r4 c4 r4 f#4 r4 b4 r4 b4
ch3 wave=noise vol=1 T164 L16 O4 c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r
