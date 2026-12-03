config(
  title: "PHARAOH TORCH QUEST",
  width: 320,
  height: 240,
  save_id: "pharaoh_torch_quest",
  save_salt: "p5g65pt5"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  ox: 32,
  oy: 32,
  move_spd: 1.5,
  fire_spd: 3.4,
  fire_cd: 18,
  max_hp: 4,
  inv_frames: 55
}

$rooms = [
  { map: :room01, name: "1. HALL OF EMBERS",   tint: "#B87838" },
  { map: :room02, name: "2. SHIFTING SANDS",  tint: "#C08030" },
  { map: :room03, name: "3. CRACKED TOMB",    tint: "#986040" },
  { map: :room04, name: "4. SCARAB CHAMBER",  tint: "#886838" },
  { map: :room05, name: "5. TWIN BRAZIERS",   tint: "#A05838" },
  { map: :room06, name: "6. MUMMY CRYPT",     tint: "#784858" },
  { map: :room07, name: "7. SUNKEN OBELISK",  tint: "#605878" },
  { map: :room08, name: "8. PHARAOH SANCTUM", tint: "#D08828" }
]

class TitleScene
  def initialize
    @best_treasures = save_get("best_treasures", 0)
    @clears = save_get("clears", 0)
    @tick = 0
    music(:phrygian_bgm, true, 0.72)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run TorchScene.new(0, 0, 0)
    end
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.52, tint: "#B87838", scroll_x: @tick * 0.18, mirror_x: true)

    blend(:add)
    circfill(160, 148, 28 + (sin(@tick * 0.1) * 4).to_i, 9, 0.28)
    blend(:normal)

    f = (@tick / 10) % 2
    spr(spr_id(:explorer, f), 58, 138, false, nil, 0.0, 2.0)
    spr(spr_id(:brazier_lit, f), 152, 138)
    spr(spr_id(:mummy, f), 232, 138, true, nil, 0.0, 2.0)

    print_text("PHARAOH TORCH QUEST", 160, 22, 10, 16, 1.0, :center, 0, 1)
    print_text("SACRED FLAME TEMPLE PUZZLE", 160, 46, 12, 8, 1.0, :center, 0)

    rectfill(36, 66, 248, 56, 0, 0.78)
    rect(36, 66, 248, 56, 9, 1)
    print_text("ARROWS : WALK & PUSH SAND BLOCKS", 160, 74, 7, 8, 1.0, :center, 0)
    print_text("Z : SHOOT SACRED FLAME (LIGHT ALL)", 160, 88, 10, 8, 1.0, :center, 0)
    print_text("X : FLAME BLAST (BREAK CRACKS) / R:RESET", 160, 102, 14, 8, 1.0, :center, 0)

    rectfill(56, 174, 208, 20, 0, 0.78)
    rect(56, 174, 208, 20, 5, 1)
    print_text("CLEARS:#{@clears}  RELICS:#{@best_treasures}/8", 160, 180, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO ENTER", 160, 208, 10, 8, pulse, :center, 0)
  end
end

class TorchScene
  def initialize(room_idx, score, treasures)
    @room_idx = room_idx
    @score = score
    @treasures = treasures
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
    @dead_t = 0
    load_room(@room_idx)
  end

  def load_room(idx)
    rm = $rooms[idx]
    map_use(rm[:map])
    map_reset(rm[:map])
    sz = map_size
    @mw = sz[0]
    @mh = sz[1]

    sp = mfind(:spawn)
    if sp.size > 0
      @px = (sp[0][0] * @ts).to_f
      @py = (sp[0][1] * @ts).to_f
      mdel(sp[0][0], sp[0][1])
    else
      @px = 32.0
      @py = 32.0
    end

    @dir_x = 1
    @dir_y = 0
    @flip = false
    @hp = $cfg[:max_hp]
    @inv = 0
    @fire_cd = 0
    @door_open = false

    @foes = []
    @relics = []
    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      if o[:type] == :mummy || o[:type] == :scarab
        @foes << {
          kind: o[:type], x: o[:x].to_f, y: o[:y].to_f,
          dir: i % 4, spd: o[:type] == :scarab ? 1.1 : 0.65,
          hp: o[:type] == :mummy ? 2 : 1, flash: 0, alive: true
        }
      elsif o[:type] == :treasure
        @relics << { x: o[:x].to_f, y: o[:y].to_f, taken: false }
      end
      i += 1
    end

    @fireballs = []
    @particles = []
    @popups = []
    @push_cd = 0
  end

  def solid?(cx, cy)
    return true if cx < 0 || cx >= @mw || cy < 0 || cy >= @mh
    t = mget(cx, cy)
    t == spr_id(:wall) || t == spr_id(:block) || t == spr_id(:crack) || t == spr_id(:door) || t == spr_id(:brazier) || t == spr_id(:brazier_lit)
  end

  def update
    @tick += 1
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1

    if @dead_t > 0
      @dead_t -= 1
      load_room(@room_idx) if @dead_t == 0
      return
    end

    if @clear_t > 0
      @clear_t -= 1
      if @clear_t == 0
        if @room_idx + 1 < $rooms.size
          run TorchScene.new(@room_idx + 1, @score, @treasures)
        else
          bt = save_get("best_treasures", 0)
          save_set("best_treasures", @treasures) if @treasures > bt
          save_set("clears", save_get("clears", 0) + 1)
          run ResultScene.new(@score, @treasures)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    if btnp(:key_r)
      sfx(:select)
      load_room(@room_idx)
      return
    end

    update_player
    update_fireballs
    update_foes
    update_relics
    update_particles
    update_popups
  end

  def update_player
    @inv -= 1 if @inv > 0
    @fire_cd -= 1 if @fire_cd > 0
    @push_cd -= 1 if @push_cd > 0

    dx = 0
    dy = 0
    dx -= 1 if btn(:left)
    dx += 1 if btn(:right)
    dy -= 1 if btn(:up)
    dy += 1 if btn(:down)

    if dx != 0
      @dir_x = dx; @dir_y = 0; @flip = (dx < 0)
    elsif dy != 0
      @dir_x = 0; @dir_y = dy
    end

    spd = $cfg[:move_spd]
    if dx != 0
      nx = @px + dx * spd
      gx = ((nx + (dx > 0 ? 13 : 2)) / @ts).to_i
      gy0 = ((@py + 3) / @ts).to_i
      gy1 = ((@py + 12) / @ts).to_i
      if !solid?(gx, gy0) && !solid?(gx, gy1)
        @px = nx
      elsif @push_cd == 0 && gy0 == gy1 && mget(gx, gy0) == spr_id(:block)
        try_push(gx, gy0, dx, 0)
      end
    end
    if dy != 0
      ny = @py + dy * spd
      gy = ((ny + (dy > 0 ? 13 : 2)) / @ts).to_i
      gx0 = ((@px + 3) / @ts).to_i
      gx1 = ((@px + 12) / @ts).to_i
      if !solid?(gx0, gy) && !solid?(gx1, gy)
        @py = ny
      elsif @push_cd == 0 && gx0 == gx1 && mget(gx0, gy) == spr_id(:block)
        try_push(gx0, gy, 0, dy)
      end
    end

    # Shoot sacred flame (1 / Z)
    if btnp(1) && @fire_cd == 0
      @fire_cd = $cfg[:fire_cd]
      @fireballs << {
        x: @px + 8 + @dir_x * 6, y: @py + 8 + @dir_y * 6,
        vx: @dir_x * $cfg[:fire_spd], vy: @dir_y * $cfg[:fire_spd], t: 55
      }
      sfx(:torch_fire)
    end

    # Flame blast (2 / X) - breaks adjacent :crack walls and ignites adjacent :brazier
    if btnp(2)
      @shake = 3.5
      sfx(:torch_fire)
      cx = ((@px + 8) / @ts).to_i
      cy = ((@py + 8) / @ts).to_i
      dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]]
      di = 0
      while di < 4
        tx = cx + dirs[di][0]
        ty = cy + dirs[di][1]
        if tx >= 0 && tx < @mw && ty >= 0 && ty < @mh
          t = mget(tx, ty)
          if t == spr_id(:crack)
            mdel(tx, ty)
            spawn_sparks(@ox + tx * @ts + 8, @oy + ty * @ts + 8, 9, 10)
            sfx(:crack_break)
          elsif t == spr_id(:brazier)
            ignite_brazier(tx, ty)
          end
        end
        di += 1
      end
    end

    # Goal check
    pcx = ((@px + 8) / @ts).to_i
    pcy = ((@py + 8) / @ts).to_i
    if pcx >= 0 && pcx < @mw && pcy >= 0 && pcy < @mh && mget(pcx, pcy) == spr_id(:goal)
      @clear_t = 45
      @score += 400
      sfx(:clear)
      @popups << { x: @ox + @px + 8, y: @oy + @py - 6, txt: "ROOM CLEAR!", col: 10, t: 45 }
    end
  end

  def try_push(gx, gy, dx, dy)
    nx = gx + dx
    ny = gy + dy
    return if nx < 0 || nx >= @mw || ny < 0 || ny >= @mh
    return unless mget(nx, ny).nil?
    mdel(gx, gy)
    mset(nx, ny, :block)
    @push_cd = 14
    sfx(:push)
  end

  def ignite_brazier(tx, ty)
    mset(tx, ty, :brazier_lit)
    @score += 100
    spawn_sparks(@ox + tx * @ts + 8, @oy + ty * @ts + 8, 10, 10)
    sfx(:ignite)
    if mfind(:brazier).empty? && !@door_open
      @door_open = true
      doors = mfind(:door)
      di = 0
      while di < doors.size
        d = doors[di]
        mdel(d[0], d[1])
        spawn_sparks(@ox + d[0] * @ts + 8, @oy + d[1] * @ts + 8, 12, 10)
        di += 1
      end
      sfx(:unlock)
      @popups << { x: @ox + tx * @ts + 8, y: @oy + ty * @ts - 6, txt: "SEAL BROKEN!", col: 10, t: 36 }
    end
  end

  def update_fireballs
    i = @fireballs.size - 1
    while i >= 0
      fb = @fireballs[i]
      fb[:x] += fb[:vx]
      fb[:y] += fb[:vy]
      fb[:t] -= 1
      tx = (fb[:x] / @ts).to_i
      ty = (fb[:y] / @ts).to_i
      rm = fb[:t] <= 0 || tx < 0 || tx >= @mw || ty < 0 || ty >= @mh
      if !rm
        t = mget(tx, ty)
        if t == spr_id(:brazier)
          ignite_brazier(tx, ty)
          rm = true
        elsif t == spr_id(:wall) || t == spr_id(:block) || t == spr_id(:door) || t == spr_id(:crack) || t == spr_id(:brazier_lit)
          spawn_sparks(@ox + fb[:x], @oy + fb[:y], 9, 5)
          rm = true
        end
      end

      if !rm
        j = 0
        while j < @foes.size
          f = @foes[j]
          if f[:alive] && (fb[:x] - (f[:x] + 8)).abs < 10 && (fb[:y] - (f[:y] + 8)).abs < 10
            f[:hp] -= 1
            f[:flash] = 6
            spawn_sparks(@ox + fb[:x], @oy + fb[:y], 9, 8)
            sfx(:hit, -1, 0.7, 1.2)
            if f[:hp] <= 0
              f[:alive] = false
              @score += 150
              @popups << { x: @ox + f[:x] + 8, y: @oy + f[:y], txt: "+150", col: 10, t: 24 }
            end
            rm = true
            break
          end
          j += 1
        end
      end

      @fireballs.delete_at(i) if rm
      i -= 1
    end
  end

  def update_foes
    dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]]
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
      cx = ((nx + 8 + d[0] * 6) / @ts).to_i
      cy = ((ny + 8 + d[1] * 6) / @ts).to_i
      if solid?(cx, cy)
        f[:dir] = rand(4)
      else
        f[:x] = nx
        f[:y] = ny
      end
      if @inv == 0 && (f[:x] - @px).abs < 11 && (f[:y] - @py).abs < 11
        @hp -= 1
        @inv = $cfg[:inv_frames]
        @shake = 5.0
        sfx(:hit)
        if @hp <= 0
          @hp = 0
          @dead_t = 45
        end
      end
      i += 1
    end
  end

  def update_relics
    i = 0
    while i < @relics.size
      r = @relics[i]
      if !r[:taken] && (r[:x] - @px).abs < 12 && (r[:y] - @py).abs < 12
        r[:taken] = true
        @treasures += 1
        @score += 350
        @hp = (@hp + 1).clamp(0, $cfg[:max_hp])
        spawn_sparks(@ox + r[:x] + 8, @oy + r[:y] + 8, 10, 12)
        @popups << { x: @ox + r[:x] + 8, y: @oy + r[:y], txt: "RELIC +350", col: 10, t: 32 }
        sfx(:treasure)
      end
      i += 1
    end
  end

  def spawn_sparks(x, y, col, n)
    i = 0
    while i < n
      ang = rand * Math::PI * 2
      spd = 0.8 + rand * 2.1
      @particles << { x: x, y: y, vx: cos(ang) * spd, vy: sin(ang) * spd, col: col, t: 15, max_t: 15 }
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
      p[:y] -= 0.4
      p[:t] -= 1
      @popups.delete_at(i) if p[:t] <= 0
      i -= 1
    end
  end

  def draw
    rm = $rooms[@room_idx]
    cls(0)
    bg(:cave, dim: 0.55, tint: rm[:tint], scroll_x: @tick * 0.1, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    rectfill(ox, oy, @mw * @ts, @mh * @ts, 4, 0.25)
    map(rm[:map], 0, 0, ox, oy)

    # Relics
    i = 0
    while i < @relics.size
      r = @relics[i]
      spr(:treasure, ox + r[:x], oy + r[:y] + (sin(@tick * 0.1 + i) * 2).to_i) unless r[:taken]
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

    # Player
    if @dead_t == 0 && (@inv == 0 || (@inv % 4) < 2)
      pf = (@tick / 10) % 2
      spr(spr_id(:explorer, pf), ox + @px, oy + @py, @flip)
    end

    # Fireballs
    blend(:add)
    i = 0
    while i < @fireballs.size
      fb = @fireballs[i]
      circfill(ox + fb[:x], oy + fb[:y], 5, 9, 0.85)
      circfill(ox + fb[:x], oy + fb[:y], 3, 10, 0.95)
      i += 1
    end
    blend(:normal)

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

    # Sacred torch :gpu lightmap
    lit_cells = mfind(:brazier_lit)
    render_to(@light_surf) do
      cls(1, 0.62)
      blend(:erase)
      circfill(ox + @px + 8, oy + @py + 8, 56 + (sin(@tick * 0.18) * 3).to_i, 7, 0.95)
      li = 0
      while li < lit_cells.size
        c = lit_cells[li]
        circfill(ox + c[0] * @ts + 8, oy + c[1] * @ts + 8, 44 + (sin(@tick * 0.14 + li) * 3).to_i, 7, 0.92)
        li += 1
      end
      fi = 0
      while fi < @fireballs.size
        fb = @fireballs[fi]
        circfill(ox + fb[:x], oy + fb[:y], 24, 7, 0.9)
        fi += 1
      end
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0, 1.0, :mul)

    # HUD
    rectfill(0, 0, @w, 22, 0, 0.8)
    i = 0
    while i < $cfg[:max_hp]
      spr(i < @hp ? :heart_on : :heart_off, 6 + i * 11, 7)
      i += 1
    end
    print_text(rm[:name], 160, 7, 10, 8, 1.0, :center, 0)
    rem = mfind(:brazier).size
    print_text("TORCH:#{rem}  #{@score}", 312, 7, rem == 0 ? 11 : 7, 8, 1.0, :right, 0)

    rectfill(0, 224, @w, 16, 0, 0.78)
    print_text("Z:FLAME  X:BLAST CRACKS  R:RESET  | RELICS:#{@treasures}", 160, 228, 7, 8, 1.0, :center, 0)
  end
end

class ResultScene
  def initialize(score, treasures)
    @score = score
    @treasures = treasures
    @tick = 0
    music(:phrygian_bgm, true, 0.6)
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
    bg(:cave, dim: 0.52, tint: "#D08828", scroll_x: @tick * 0.2, mirror_x: true)
    print_text("TEMPLE UNSEALED!", 160, 48, 10, 16, 1.0, :center, 0, 1)
    rectfill(58, 90, 204, 62, 0, 0.82)
    rect(58, 90, 204, 62, 9, 1)
    print_text("SCORE  : #{@score}", 160, 104, 7, 8, 1.0, :center, 0)
    print_text("RELICS : #{@treasures} / 8", 160, 124, 10, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 184, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #1C1418
4: #8A5428  # Sandstone shadow
9: #D88C38  # Sandstone mid / flame
A: #FFE450  # Gold / sacred fire
C: #28B8C8  # Turquoise
6: #B09C80  # Mummy / light stone
8: #E83848  # Ruby

@SPRITE :explorer 16x16 pal:1
....11111111....
...1AAAAAAAA1...
..1A77AAAAAAA1..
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
..1A77AAAAAAA1..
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

@SPRITE :mummy 16x16 pal:1
....11111111....
...1666666661...
..167716617761..
..166686686661..
...1666666661...
....11111111....
...1661661661...
..166666666661..
...1166666611...
....16611661....
....16611661....
...111....111...
................
................
................
................
---
....11111111....
...1666666661...
..167716617761..
..166686686661..
...1666666661...
....11111111....
...1661661661...
..166666666661..
...1166666611...
.....161161.....
....161..161....
....11....11....
................
................
................
................

@SPRITE :scarab 16x16 pal:1
................
....11....11....
...1AA1111AA1...
..1ACCCCCCCCA1..
.11CC77CC77CC11.
.1CCCCCCCCCCCC1.
..1CCCCCCCCCC1..
...11AAAAAA11...
....11....11....
................
................
................
................
................
................
................
---
................
...11......11...
...1AA1111AA1...
..1ACCCCCCCCA1..
.11CC77CC77CC11.
.1CCCCCCCCCCCC1.
..1CCCCCCCCCC1..
...11AAAAAA11...
..11........11..
................
................
................
................
................
................
................

@SPRITE :wall 16x16 pal:1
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

@SPRITE :block 16x16 pal:1
1111111111111111
1AAAAAAAAAAAAAA1
1A999999999999A1
1A9CCCCCCCCCC9A1
1A9C66666666C9A1
1A9C6AAAAAA6C9A1
1A9C6AAAAAA6C9A1
1A9C66666666C9A1
1A9CCCCCCCCCC9A1
1A999999999999A1
1AAAAAAAAAAAAAA1
1111111111111111
................
................
................
................

@SPRITE :crack 16x16 pal:1
1111111111111111
1999194199999941
1441444144414441
1111111111111111
1441991994144441
1441414444141441
1111111111111111
1991994199199941
1444444141444441
1111111111111111
1441999914144441
1441444144144441
1111111111111111
1999994199999941
1444444144444441
1111111111111111

@SPRITE :brazier 16x16 pal:1
................
................
................
....11111111....
...1666666661...
...1555555551...
....11555511....
......1551......
......1551......
.....166661.....
....11111111....
................
................
................
................
................

@SPRITE :brazier_lit 16x16 pal:1
.......11.......
......1991......
.....19AA91.....
....19A77A91....
....11111111....
...1666666661...
...1555555551...
....11555511....
......1551......
......1551......
.....166661.....
....11111111....
................
................
................
................
---
......11........
.....1991.......
....19AA91......
....19A77A91....
....11111111....
...1666666661...
...1555555551...
....11555511....
......1551......
......1551......
.....166661.....
....11111111....
................
................
................
................

@SPRITE :door 16x16 pal:1
1111111111111111
1CCCCCCCCCCCCCC1
1C111111111111C1
1C1AAAAAAAAAA1C1
1C1A11111111A1C1
1C1A1CCCCCC1A1C1
1C1A1C1AA1C1A1C1
1C1A1C1AA1C1A1C1
1C1A1CCCCCC1A1C1
1C1A11111111A1C1
1C1AAAAAAAAAA1C1
1C111111111111C1
1CCCCCCCCCCCCCC1
1111111111111111
................
................

@SPRITE :treasure 16x16 pal:1
................
.....111111.....
....1AAAAAA1....
...1AA77AAAA1...
...1A7CCCCCC1...
...1ACCCCCCC1...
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

@SPRITE :goal 16x16 pal:1
....11111111....
..11AAAAAAAA11..
.1AA77777777AA1.
.1A7CCCCCCCC7A1.
.1AC77CCCC77CA1.
.1ACCCCCCCCCCA1.
.1ACCCCCCCCCCA1.
.1AC77CCCC77CA1.
.1A7CCCCCCCC7A1.
.1AA77777777AA1.
..11AAAAAAAA11..
....11111111....
................
................
................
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

@MAP :room01 0 0
W = :wall
B = :block
C = :crack
T = :brazier
D = :door
G = :goal
P = :spawn

WWWWWWWWWWWWWWWW
W..............W
W.P....T.......W
W..............W
W..........WWWWW
W..........D..GW
W..........WWWWW
W......T.......W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room01
mummy 144 96
treasure 48 128

@MAP :room02 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..B.........W
W....W....T....W
W....W.....WWWWW
W....W.....D..GW
W..........WWWWW
W....T.........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room02
mummy 128 112
scarab 192 48
treasure 80 128

@MAP :room03 0 0
WWWWWWWWWWWWWWWW
W......C.......W
W.P....C...T...W
W......C.......W
W......WWWWWWWWW
W......C...D..GW
W......WWWWWWWWW
W......C.......W
W..T...C.......W
W......C.......W
WWWWWWWWWWWWWWWW

@OBJECTS :room03
scarab 160 128
treasure 144 48

@MAP :room04 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..T....T....W
W..............W
W..B.......WWWWW
W..........D..GW
W..........WWWWW
W......B.......W
W......T.......W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room04
scarab 112 48
scarab 160 128
treasure 48 128

@MAP :room05 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P.T..C...T...W
W......W.......W
WWWWWWWW...WWWWW
W..........D..GW
W..........WWWWW
W..B...........W
W......T.......W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room05
mummy 176 48
scarab 112 128
treasure 48 128

@MAP :room06 0 0
WWWWWWWWWWWWWWWW
W..............W
W.P..T...C..T..W
W........W.....W
W..WWWW..W.WWWWW
W........W.D..GW
W........W.WWWWW
W..T..B........W
W..............W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room06
mummy 96 96
mummy 192 48
treasure 48 128

@MAP :room07 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P.T..W..T....W
W......C.......W
W..B...W...WWWWW
W......W...D..GW
W......W...WWWWW
W..T.......C...W
W..........W...W
W..............W
WWWWWWWWWWWWWWWW

@OBJECTS :room07
scarab 144 48
mummy 144 128
scarab 208 112
treasure 176 128

@MAP :room08 0 0
WWWWWWWWWWWWWWWW
W......W.......W
W.P.T..C...T...W
W......W.......W
WWWWCWWW...WWWWW
W..........D..GW
W..B...T...WWWWW
W......W.......W
W..T...C.......W
W......W.......W
WWWWWWWWWWWWWWWW

@OBJECTS :room08
mummy 176 48
mummy 128 112
scarab 176 128
treasure 48 128

@SFX :select
wave:pulse12 freq:440->587 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:pulse12 freq:440->554->880 dur:0.15 env:arp vol:0.6

@SFX :torch_fire
wave:noise freq:800->250 dur:0.11 env:decay vol:0.55

@SFX :ignite
wave:organ freq:523->784->1046 dur:0.20 env:arp vol:0.65

@SFX :push
wave:triangle freq:140->100 dur:0.10 env:drop vol:0.6

@SFX :crack_break
wave:noise freq:500->90 dur:0.18 env:drop vol:0.7

@SFX :unlock
wave:organ freq:587->880->1175 dur:0.25 env:arp vol:0.7

@SFX :treasure
wave:organ freq:659->880->1318 dur:0.26 env:arp vol:0.7

@SFX :hit
wave:saw freq:220->80 dur:0.16 env:drop vol:0.7

@SFX :clear
wave:organ freq:440->554->659->880 dur:0.36 env:arp vol:0.7

@MUSIC :phrygian_bgm
# Arabian Phrygian Dominant (E, F, G#, A, B, C, D) @ T112, 8 bars = 32 beats
ch0 wave=pulse12 vol=3 T112 L8 O5 e4. f8 g#8 f8 e4 d4. c8 d8 f8 e4 r4 e4. f8 g#8 a8 b8 a8 g#2 r2 e4. f8 g#8 a8 g#8 f8 e4. d8 c8 d8 e4 d8 c8 O4 b8 O5 c8 d8 f8 e2 r2
ch1 wave=tri vol=3 T112 L8 O3 e4 b4 e4 b4 d4 a4 e4 b4 e4 b4 e4 b4 e4 b4 e4 b4 e4 b4 d4 a4 c4 g4 e4 b4 d4 a4 c4 g4 e4 b4 e4 r4
ch2 wave=organ vol=2 T112 L8 O4 r2 g#4 r4 f4 r4 g#4 r4 r2 b4 r4 b2 r2 r2 b4 r4 g#4 r4 g#4 r4 f4 r4 e4 r4 g#4 r4 g#4 r4
ch3 wave=noise vol=1 T112 L16 O4 c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r
