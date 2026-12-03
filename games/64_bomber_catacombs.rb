config(
  title: "BOMBER CATACOMBS",
  width: 320,
  height: 240,
  save_id: "bomber_catacombs",
  save_salt: "p5g64bc4"
)

$cfg = {
  w: 320,
  h: 240,
  ts: 16,
  ox: 40,
  oy: 28,
  cols: 15,
  rows: 13,
  bomb_fuse: 110,
  flame_dur: 22,
  move_spd: 1.55,
  inv_frames: 60
}

$floors = [
  { map: :floor1, name: "B1F: CRYPT ENTRANCE", tint: "#584878" },
  { map: :floor2, name: "B2F: BONE VAULT",     tint: "#784058" },
  { map: :floor3, name: "B3F: ASHEN HALL",     tint: "#406878" },
  { map: :floor4, name: "B4F: PHANTOM TOMB",   tint: "#883840" }
]

class TitleScene
  def initialize
    @mode = 0 # 0: 1P Explore, 1: 2P Versus
    @best_floor = save_get("best_floor", 1)
    @best_score = save_get("best_score", 0)
    @p1_wins = save_get("p1_wins", 0)
    @p2_wins = save_get("p2_wins", 0)
    @tick = 0
    music(:funk_bgm, true, 0.72)
  end

  def update
    @tick += 1
    if btnp(:up) || btnp(:down) || btnp(:left) || btnp(:right)
      @mode = 1 - @mode
      sfx(:select)
    end
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      if @mode == 0
        run BomberScene.new(:explore, 0, 0, 1, 2)
      else
        run BomberScene.new(:versus, 0, 0, 1, 2)
      end
    end
  end

  def draw
    cls(0)
    bg(:cave, dim: 0.52, tint: "#604878", scroll_x: @tick * 0.2, mirror_x: true)

    f = (@tick / 10) % 2
    spr(spr_id(:bomber1, f), 44, 146, false, nil, 0.0, 2.0)
    spr(spr_id(:bomber2, f), 244, 146, true, nil, 0.0, 2.0)
    spr(spr_id(:bomb, (@tick / 8) % 2), 152, 148 + (sin(@tick * 0.12) * 3).to_i)

    print_text("BOMBER CATACOMBS", 160, 20, 10, 16, 1.0, :center, 0, 1)
    print_text("CHAIN BLAST ROGUELITE & 2P DUEL", 160, 44, 14, 8, 1.0, :center, 0)

    # Mode buttons
    c0 = @mode == 0 ? 10 : 5
    c1 = @mode == 1 ? 10 : 5
    rectfill(64, 66, 192, 22, 0, 0.8)
    rect(64, 66, 192, 22, c0, @mode == 0 ? 2 : 1)
    print_text(@mode == 0 ? "> 1P CATACOMB EXPLORE <" : "  1P CATACOMB EXPLORE  ", 160, 73, @mode == 0 ? 10 : 7, 8, 1.0, :center, 0)

    rectfill(64, 94, 192, 22, 0, 0.8)
    rect(64, 94, 192, 22, c1, @mode == 1 ? 2 : 1)
    print_text(@mode == 1 ? "> 2P VERSUS ARENA <" : "  2P VERSUS ARENA  ", 160, 101, @mode == 1 ? 10 : 7, 8, 1.0, :center, 0)

    rectfill(42, 174, 236, 22, 0, 0.78)
    rect(42, 174, 236, 22, 5, 1)
    print_text("1P BEST:B#{@best_floor}F #{@best_score}  2P W:#{@p1_wins}-#{@p2_wins}", 160, 181, 10, 8, 1.0, :center, 0)

    print_text("Z:BOMB  X:KICK  |  2P: IJKL + U/O", 160, 212, 7, 8, 1.0, :center, 0)
  end
end

class BomberScene
  def initialize(mode, floor_idx, score, p_bombs, p_range)
    @mode = mode
    @floor_idx = floor_idx
    @score = score
    @init_bombs = p_bombs
    @init_range = p_range
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @decal_surf = create_surface(@w, @h, :gpu)
    @tick = 0
    @shake = 0.0
    @hitstop = 0
    @end_t = 0
    @winner_msg = ""
    load_map
  end

  def load_map
    render_to(@decal_surf) { cls(nil) }
    if @mode == :explore
      fl = $floors[@floor_idx]
      @map_name = fl[:map]
      @title_str = fl[:name]
      @tint = fl[:tint]
    else
      @map_name = :arena_2p
      @title_str = "2P VERSUS ARENA"
      @tint = "#486888"
    end

    map_use(@map_name)
    map_reset(@map_name)
    sz = map_size
    @mw = sz[0]
    @mh = sz[1]

    @players = []
    sp1 = mfind(:spawn1)
    p1x = sp1.size > 0 ? sp1[0][0] * @ts : @ts
    p1y = sp1.size > 0 ? sp1[0][1] * @ts : @ts
    mdel(sp1[0][0], sp1[0][1]) if sp1.size > 0
    @players << {
      id: 0, spr: :bomber1, x: p1x.to_f, y: p1y.to_f, flip: false,
      hp: @mode == :explore ? 3 : 2, max_bombs: @init_bombs, range: @init_range,
      kick: false, inv: 0, alive: true
    }

    if @mode == :versus
      sp2 = mfind(:spawn2)
      p2x = sp2.size > 0 ? sp2[0][0] * @ts : (@mw - 2) * @ts
      p2y = sp2.size > 0 ? sp2[0][1] * @ts : (@mh - 2) * @ts
      mdel(sp2[0][0], sp2[0][1]) if sp2.size > 0
      @players << {
        id: 1, spr: :bomber2, x: p2x.to_f, y: p2y.to_f, flip: true,
        hp: 2, max_bombs: 1, range: 2,
        kick: false, inv: 0, alive: true
      }
    end

    @foes = []
    if @mode == :explore
      objs = map_objects
      i = 0
      while i < objs.size
        o = objs[i]
        ot = o[:type].to_sym
        @foes << {
          kind: ot, x: o[:x].to_f, y: o[:y].to_f,
          dir: i % 4, spd: ot == :ghost ? 0.95 : 0.7, alive: true
        }
        i += 1
      end
    end

    @bombs = []
    @flames = []
    @particles = []
    @popups = []
    @chain_cnt = 0
  end

  def solid_for_move?(cx, cy, pass_brick)
    return true if cx < 0 || cx >= @mw || cy < 0 || cy >= @mh
    t = mget(cx, cy)
    return true if t == spr_id(:wall)
    return true if !pass_brick && t == spr_id(:brick)
    i = 0
    while i < @bombs.size
      b = @bombs[i]
      return true if b[:gx] == cx && b[:gy] == cy && b[:vx] == 0 && b[:vy] == 0
      i += 1
    end
    false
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

    if @end_t > 0
      @end_t -= 1
      if @end_t == 0
        if @mode == :explore
          if @players[0][:alive]
            if @floor_idx + 1 < $floors.size
              p = @players[0]
              run BomberScene.new(:explore, @floor_idx + 1, @score + 500, p[:max_bombs], p[:range])
            else
              bf = save_get("best_floor", 1)
              save_set("best_floor", 4) if 4 > bf
              bs = save_get("best_score", 0)
              save_set("best_score", @score + 1000) if (@score + 1000) > bs
              run ResultScene.new("CATACOMBS CLEARED!", @score + 1000)
            end
          else
            bf = save_get("best_floor", 1)
            save_set("best_floor", @floor_idx + 1) if (@floor_idx + 1) > bf
            bs = save_get("best_score", 0)
            save_set("best_score", @score) if @score > bs
            run ResultScene.new("DEFEATED ON B#{@floor_idx + 1}F", @score)
          end
        else
          run ResultScene.new(@winner_msg, @score)
        end
      end
      return
    end

    if @hitstop > 0
      @hitstop -= 1
      return
    end

    update_players
    update_bombs
    update_flames
    update_foes
    update_particles
    update_popups
  end

  def update_players
    i = 0
    while i < @players.size
      p = @players[i]
      if !p[:alive]
        i += 1
        next
      end
      p[:inv] -= 1 if p[:inv] > 0
      pid = p[:id]
      dx = 0
      dy = 0
      dx -= 1 if btn(:left, pid)
      dx += 1 if btn(:right, pid)
      dy -= 1 if btn(:up, pid)
      dy += 1 if btn(:down, pid)
      p[:flip] = (dx < 0) if dx != 0

      spd = $cfg[:move_spd]
      if dx != 0
        nx = p[:x] + dx * spd
        gx = ((nx + (dx > 0 ? 13 : 2)) / @ts).to_i
        gy0 = ((p[:y] + 3) / @ts).to_i
        gy1 = ((p[:y] + 12) / @ts).to_i
        cur_gx = ((p[:x] + 8) / @ts).to_i
        if gx == cur_gx || (!solid_for_move?(gx, gy0, false) && !solid_for_move?(gx, gy1, false))
          p[:x] = nx
        elsif !solid_for_move?(gx, ((p[:y] + 8) / @ts).to_i, false)
          # Corner slide assist
          ty = (((p[:y] + 8) / @ts).to_i * @ts).to_f
          p[:y] += (ty - p[:y]).clamp(-1.0, 1.0)
        end
      end
      if dy != 0
        ny = p[:y] + dy * spd
        gy = ((ny + (dy > 0 ? 13 : 2)) / @ts).to_i
        gx0 = ((p[:x] + 3) / @ts).to_i
        gx1 = ((p[:x] + 12) / @ts).to_i
        cur_gy = ((p[:y] + 8) / @ts).to_i
        if gy == cur_gy || (!solid_for_move?(gx0, gy, false) && !solid_for_move?(gx1, gy, false))
          p[:y] = ny
        elsif !solid_for_move?(((p[:x] + 8) / @ts).to_i, gy, false)
          tx = (((p[:x] + 8) / @ts).to_i * @ts).to_f
          p[:x] += (tx - p[:x]).clamp(-1.0, 1.0)
        end
      end

      cx = ((p[:x] + 8) / @ts).to_i
      cy = ((p[:y] + 8) / @ts).to_i

      # Place bomb
      if btnp(1, pid)
        active = 0
        bi = 0
        while bi < @bombs.size
          active += 1 if @bombs[bi][:owner] == pid
          bi += 1
        end
        already = @bombs.any? { |b| b[:gx] == cx && b[:gy] == cy }
        if active < p[:max_bombs] && !already
          @bombs << {
            gx: cx, gy: cy, x: (cx * @ts).to_f, y: (cy * @ts).to_f,
            vx: 0.0, vy: 0.0, fuse: $cfg[:bomb_fuse], range: p[:range], owner: pid
          }
          sfx(:place_bomb)
        end
      end

      # Kick bomb (2 / X)
      if btnp(2, pid)
        kdx = p[:flip] ? -1 : 1
        kdy = 0
        kdy = -1 if btn(:up, pid)
        kdy = 1 if btn(:down, pid)
        kdx = 0 if kdy != 0
        bi = 0
        while bi < @bombs.size
          b = @bombs[bi]
          if (b[:gx] - cx).abs + (b[:gy] - cy).abs <= 1
            b[:vx] = kdx * 3.0
            b[:vy] = kdy * 3.0
            sfx(:kick)
            break
          end
          bi += 1
        end
      end

      # Item & goal pickup
      if cx >= 0 && cx < @mw && cy >= 0 && cy < @mh
        t = mget(cx, cy)
        if t == spr_id(:item_fire)
          mdel(cx, cy)
          p[:range] += 1
          @score += 100
          @popups << { x: @ox + p[:x] + 8, y: @oy + p[:y], txt: "FIRE +1", col: 9, t: 28 }
          sfx(:powerup)
        elsif t == spr_id(:item_bomb)
          mdel(cx, cy)
          p[:max_bombs] += 1
          @score += 100
          @popups << { x: @ox + p[:x] + 8, y: @oy + p[:y], txt: "BOMB +1", col: 12, t: 28 }
          sfx(:powerup)
        elsif t == spr_id(:item_kick)
          mdel(cx, cy)
          p[:kick] = true
          @score += 100
          @popups << { x: @ox + p[:x] + 8, y: @oy + p[:y], txt: "SPEED!", col: 11, t: 28 }
          sfx(:powerup)
        elsif @mode == :explore && t == spr_id(:goal) && all_foes_dead?
          @end_t = 50
          sfx(:clear)
          @popups << { x: @ox + p[:x] + 8, y: @oy + p[:y] - 6, txt: "FLOOR CLEAR!", col: 10, t: 50 }
        end
      end

      i += 1
    end
  end

  def update_bombs
    i = @bombs.size - 1
    while i >= 0
      b = @bombs[i]
      if b[:vx] != 0 || b[:vy] != 0
        nx = b[:x] + b[:vx]
        ny = b[:y] + b[:vy]
        ngx = ((nx + 8 + (b[:vx] > 0 ? 6 : (b[:vx] < 0 ? -6 : 0))) / @ts).to_i
        ngy = ((ny + 8 + (b[:vy] > 0 ? 6 : (b[:vy] < 0 ? -6 : 0))) / @ts).to_i
        if solid_for_move?(ngx, ngy, false)
          b[:vx] = 0.0
          b[:vy] = 0.0
          b[:x] = (b[:gx] * @ts).to_f
          b[:y] = (b[:gy] * @ts).to_f
        else
          b[:x] = nx
          b[:y] = ny
          b[:gx] = ((b[:x] + 8) / @ts).to_i
          b[:gy] = ((b[:y] + 8) / @ts).to_i
        end
      end
      b[:fuse] -= 1
      if b[:fuse] <= 0
        @bombs.delete_at(i)
        detonate(b[:gx], b[:gy], b[:range])
      end
      i -= 1
    end
  end

  def detonate(gx, gy, range)
    @chain_cnt += 1
    @hitstop = 2 if @hitstop < 2
    @shake = 4.5 if @shake < 4.5
    sfx(@chain_cnt > 1 ? :chain_boom : :boom, -1, 0.85, (0.95 + @chain_cnt * 0.08).clamp(0.95, 1.5))

    spawn_flame(gx, gy)
    dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]]
    di = 0
    while di < 4
      dx = dirs[di][0]
      dy = dirs[di][1]
      step = 1
      while step <= range
        tx = gx + dx * step
        ty = gy + dy * step
        break if tx < 0 || tx >= @mw || ty < 0 || ty >= @mh
        t = mget(tx, ty)
        break if t == spr_id(:wall)

        # Chain detonate other bombs!
        bi = @bombs.size - 1
        while bi >= 0
          ob = @bombs[bi]
          if ob[:gx] == tx && ob[:gy] == ty
            @bombs.delete_at(bi)
            detonate(ob[:gx], ob[:gy], ob[:range])
          end
          bi -= 1
        end

        spawn_flame(tx, ty)
        if t == spr_id(:brick)
          mdel(tx, ty)
          @score += 20
          r = rand(10)
          if r == 0 || r == 1
            mset(tx, ty, :item_fire)
          elsif r == 2 || r == 3
            mset(tx, ty, :item_bomb)
          elsif r == 4
            mset(tx, ty, :item_kick)
          end
          spawn_sparks(@ox + tx * @ts + 8, @oy + ty * @ts + 8, 9, 6)
          break
        end
        step += 1
      end
      di += 1
    end
  end

  def spawn_flame(gx, gy)
    @flames << { gx: gx, gy: gy, t: $cfg[:flame_dur] }
    render_to(@decal_surf) do
      circfill(@ox + gx * @ts + 8, @oy + gy * @ts + 8, 7, 0, 0.25)
    end
  end

  def update_flames
    i = @flames.size - 1
    while i >= 0
      fl = @flames[i]
      # Hurt players
      pi = 0
      while pi < @players.size
        p = @players[pi]
        if p[:alive] && p[:inv] == 0
          pgx = ((p[:x] + 8) / @ts).to_i
          pgy = ((p[:y] + 8) / @ts).to_i
          hurt_player(p) if pgx == fl[:gx] && pgy == fl[:gy]
        end
        pi += 1
      end
      # Hurt foes
      fi = 0
      while fi < @foes.size
        f = @foes[fi]
        if f[:alive]
          fgx = ((f[:x] + 8) / @ts).to_i
          fgy = ((f[:y] + 8) / @ts).to_i
          if fgx == fl[:gx] && fgy == fl[:gy]
            f[:alive] = false
            @score += 150
            spawn_sparks(@ox + f[:x] + 8, @oy + f[:y] + 8, 10, 10)
            @popups << { x: @ox + f[:x] + 8, y: @oy + f[:y], txt: "+150", col: 10, t: 26 }
          end
        end
        fi += 1
      end
      fl[:t] -= 1
      @flames.delete_at(i) if fl[:t] <= 0
      i -= 1
    end
    @chain_cnt = 0 if @flames.empty?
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
      d = dirs[f[:dir]]
      nx = f[:x] + d[0] * f[:spd]
      ny = f[:y] + d[1] * f[:spd]
      cx = ((nx + 8 + d[0] * 6) / @ts).to_i
      cy = ((ny + 8 + d[1] * 6) / @ts).to_i
      if solid_for_move?(cx, cy, f[:kind] == :ghost)
        f[:dir] = rand(4)
      else
        f[:x] = nx
        f[:y] = ny
      end
      if @players[0][:alive] && @players[0][:inv] == 0 && (f[:x] - @players[0][:x]).abs < 11 && (f[:y] - @players[0][:y]).abs < 11
        hurt_player(@players[0])
      end
      i += 1
    end
  end

  def hurt_player(p)
    p[:hp] -= 1
    p[:inv] = $cfg[:inv_frames]
    @shake = 5.0
    sfx(:hit)
    spawn_sparks(@ox + p[:x] + 8, @oy + p[:y] + 8, 8, 10)
    if p[:hp] <= 0
      p[:alive] = false
      if @mode == :explore
        @end_t = 55
      else
        if @players[0][:alive] && !@players[1][:alive]
          @winner_msg = "PLAYER 1 WINS!"
          save_set("p1_wins", save_get("p1_wins", 0) + 1)
          @end_t = 55
        elsif @players[1][:alive] && !@players[0][:alive]
          @winner_msg = "PLAYER 2 WINS!"
          save_set("p2_wins", save_get("p2_wins", 0) + 1)
          @end_t = 55
        elsif !@players[0][:alive] && !@players[1][:alive]
          @winner_msg = "DRAW GAME!"
          @end_t = 55
        end
      end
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
    cls(0)
    bg(:cave, dim: 0.55, tint: @tint, scroll_x: @tick * 0.12, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    rectfill(ox, oy, @mw * @ts, @mh * @ts, 1, 0.82)
    draw_surface(@decal_surf, sx_off, sy_off, 1.0)
    map(@map_name, 0, 0, ox, oy)

    # Bombs
    bf = (@tick / 8) % 2
    i = 0
    while i < @bombs.size
      b = @bombs[i]
      sc = b[:fuse] < 30 ? 1.18 : 1.0
      spr(spr_id(:bomb, bf), ox + b[:x], oy + b[:y], false, nil, 0.0, sc)
      i += 1
    end

    # Additive explosion flames
    blend(:add)
    i = 0
    while i < @flames.size
      fl = @flames[i]
      a = (fl[:t] / 22.0).clamp(0.2, 1.0)
      rectfill(ox + fl[:gx] * @ts + 1, oy + fl[:gy] * @ts + 1, 14, 14, 9, a * 0.85)
      circfill(ox + fl[:gx] * @ts + 8, oy + fl[:gy] * @ts + 8, 6, 10, a * 0.7)
      i += 1
    end
    blend(:normal)

    # Foes
    ef = (@tick / 12) % 2
    i = 0
    while i < @foes.size
      f = @foes[i]
      spr(spr_id(f[:kind], ef), ox + f[:x], oy + f[:y]) if f[:alive]
      i += 1
    end

    # Players
    pf = (@tick / 8) % 2
    i = 0
    while i < @players.size
      p = @players[i]
      if p[:alive] && (p[:inv] == 0 || (p[:inv] % 4) < 2)
        spr(spr_id(p[:spr], pf), ox + p[:x], oy + p[:y], p[:flip])
      end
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
    rectfill(0, 0, @w, 22, 0, 0.8)
    print_text(@title_str, 8, 7, 10, 8, 1.0, :left, 0)
    if @mode == :explore
      p1 = @players[0]
      print_text("HP:#{p1[:hp]} BOMB:#{p1[:max_bombs]} RNG:#{p1[:range]} SCR:#{@score}", 312, 7, 7, 8, 1.0, :right, 0)
    else
      print_text("P1 HP:#{@players[0][:hp]}  |  P2 HP:#{@players[1][:hp]}", 312, 7, 7, 8, 1.0, :right, 0)
    end
  end
end

class ResultScene
  def initialize(msg, score)
    @msg = msg
    @score = score
    @tick = 0
    music(:funk_bgm, true, 0.6)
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
    bg(:cave, dim: 0.55, tint: "#604878", scroll_x: @tick * 0.2, mirror_x: true)
    print_text(@msg, 160, 56, 10, 16, 1.0, :center, 0, 1)
    print_text("SCORE : #{@score}", 160, 104, 7, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 160, 176, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #181428
5: #50586C  # Stone shadow
6: #98A4B8  # Stone highlight
4: #844828  # Brick brown
9: #E88830  # Flame / brick highlight
A: #FFE448  # Gold / bomb spark
C: #38A8FF  # P1 blue
8: #F03860  # P2 crimson

@SPRITE :bomber1 16x16 pal:1
....11111111....
...1CCCCCCCC1...
..1CC77CCCCCC1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11CCCCCC11...
..1FFCAAAACFF1..
..111CCCCCC111..
....1CC11CC1....
....14411441....
....111..111....
................
................
................
---
....11111111....
...1CCCCCCCC1...
..1CC77CCCCCC1..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...11CCCCCC11...
..1FFCAAAACFF1..
..111CCCCCC111..
.....1C11C1.....
....141..141....
....11....11....
................
................
................

@SPRITE :bomber2 16x16 pal:1
....11111111....
...1888888881...
..188778888881..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...1188888811...
..1FFCAAAACFF1..
..111888888111..
....18811881....
....14411441....
....111..111....
................
................
................
---
....11111111....
...1888888881...
..188778888881..
..11FFFFFFFF11..
..1FF1FFFF1FF1..
...1FFFFFFFF1...
....11111111....
...1188888811...
..1FFCAAAACFF1..
..111888888111..
.....181181.....
....141..141....
....11....11....
................
................
................

@SPRITE :bomb 16x16 pal:1
........1A1.....
.......19A......
.....111111.....
...1155555511...
..155775555551..
..155755555551..
..155555555551..
..155555555551..
...1155555511...
.....111111.....
................
................
................
................
................
................
---
.......181......
.......1A9......
....11111111....
..115555555511..
.15577555555551.
.15555555555551.
.15555555555551.
.15555555555551.
..115555555511..
....11111111....
................
................
................
................
................
................

@SPRITE :skeleton 16x16 pal:1
....11111111....
...1777777771...
..171817718171..
..177771177771..
...1777777771...
....11111111....
...1666666661...
....16166161....
....16666661....
....161..161....
...111....111...
................
................
................
................
................
---
....11111111....
...1777777771...
..171817718171..
..177771177771..
...1777777771...
....11111111....
...1666666661...
....16166161....
....16666661....
.....161161.....
....111..111....
................
................
................
................
................

@SPRITE :ghost 16x16 pal:1
....11111111....
..11EEEEEEEE11..
.1EE77EEEE77EE1.
.1EE11EEEE11EE1.
.1EEEEEEEEEEEE1.
.1EEEEEEEEEEEE1.
.1EE1E1EE1E1EE1.
.1E1.11..11.1E1.
................
................
................
................
................
................
................
................
---
....11111111....
..11EEEEEEEE11..
.1EE77EEEE77EE1.
.1EE11EEEE11EE1.
.1EEEEEEEEEEEE1.
.1EEEEEEEEEEEE1.
.1EE1E1EE1E1EE1.
..11.1E11E1.11..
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
1555555155555551
1111111111111111
1551666665155551
1551555555155551
1111111111111111
1666665166666651
1555555155555551
1111111111111111
1551666665155551
1551555555155551
1111111111111111
1666665166666651
1555555155555551
1111111111111111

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

@SPRITE :item_fire 16x16 pal:1
................
.......11.......
......1991......
.....19AA91.....
....19A77A91....
...19AA77AA91...
...189AAAA981...
....18899881....
.....111111.....
................
................
................
................
................
................
................

@SPRITE :item_bomb 16x16 pal:1
................
.....111111.....
....1CCCCCC1....
...1CC77CCCC1...
...1CCCCCCCC1...
...1CCCCCCCC1...
....11CCCC11....
......1111......
................
................
................
................
................
................
................
................

@SPRITE :item_kick 16x16 pal:1
................
.....111111.....
....1BBBBBB1....
...1BB77BBBB1...
...1BBBBBBBB1...
....11BBBB11....
......1111......
................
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

@SPRITE :spawn1 8x8
........
........
........
........
........
........
........
........

@SPRITE :spawn2 8x8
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
B = :brick
G = :goal
1 = :spawn1
2 = :spawn2

WWWWWWWWWWWWWWW
W1.BB.BBB.BB..W
W.W.W.W.W.W.W.W
W.BBB..B..BBB.W
W.W.W.W.W.W.W.W
W.B..BBB..B.B.W
W.W.W.W.W.W.W.W
W.BBB.B.BBB...W
W.W.W.W.W.W.W.W
W..B..BBB..BB.W
W.W.W.W.W.W.W.W
W..BB.BBB.BBGW
WWWWWWWWWWWWWWW

@OBJECTS :floor1
skeleton 112 48
skeleton 176 112
ghost 112 176

@MAP :floor2 0 0
WWWWWWWWWWWWWWW
W1.BBB.B.BBB..W
W.W.W.W.W.W.W.W
W.B..BBB..B.B.W
W.W.W.W.W.W.W.W
W.BBB..B..BBB.W
W.W.W.W.W.W.W.W
W..B..BBB..BB.W
W.W.W.W.W.W.W.W
W.BBB.B.BBB...W
W.W.W.W.W.W.W.W
W..BB.BBB.BBGW
WWWWWWWWWWWWWWW

@OBJECTS :floor2
skeleton 80 48
ghost 144 112
skeleton 176 144
ghost 80 176

@MAP :floor3 0 0
WWWWWWWWWWWWWWW
W1.BB..BBB.BB.W
W.W.W.W.W.W.W.W
W.BBB.BBB.BBB.W
W.W.W.W.W.W.W.W
W..B..B.B..B..W
W.W.W.W.W.W.W.W
W.BBB.BBB.BBB.W
W.W.W.W.W.W.W.W
W.BB..BBB..BB.W
W.W.W.W.W.W.W.W
W..BBB.B.BBBGW
WWWWWWWWWWWWWWW

@OBJECTS :floor3
ghost 112 48
skeleton 176 80
ghost 80 144
skeleton 144 176

@MAP :floor4 0 0
WWWWWWWWWWWWWWW
W1.BBB.BBB.BB.W
W.W.W.W.W.W.W.W
W.B.B.BBB.B.B.W
W.W.W.W.W.W.W.W
W.BBB..B..BBB.W
W.W.W.W.W.W.W.W
W..BB.BBB.BB..W
W.W.W.W.W.W.W.W
W.BBB.B.B.BBB.W
W.W.W.W.W.W.W.W
W..BBB.B.BBBGW
WWWWWWWWWWWWWWW

@OBJECTS :floor4
ghost 80 48
ghost 176 48
skeleton 112 112
ghost 144 176
skeleton 80 176

@MAP :arena_2p 0 0
WWWWWWWWWWWWWWW
W1.BBB.B.BBB..W
W.W.W.W.W.W.W.W
W.BBB.BBB.BBB.W
W.W.W.W.W.W.W.W
W..B..BBB..B..W
W.W.W.W.W.W.W.W
W.BBB.BBB.BBB.W
W.W.W.W.W.W.W.W
W..B..BBB..B..W
W.W.W.W.W.W.W.W
W..BBB.B.BBB.2W
WWWWWWWWWWWWWWW

@SFX :select
wave:phaser freq:440->660 dur:0.06 env:decay vol:0.5

@SFX :confirm
wave:phaser freq:440->660->880 dur:0.15 env:arp vol:0.6

@SFX :place_bomb
wave:triangle freq:220->110 dur:0.08 env:drop vol:0.55

@SFX :kick
wave:pulse12 freq:330->587 dur:0.09 env:decay vol:0.55

@SFX :boom
wave:noise freq:320->60 dur:0.28 env:drop vol:0.75

@SFX :chain_boom
wave:noise freq:420->80 dur:0.32 env:drop vol:0.8

@SFX :powerup
wave:organ freq:523->784->1046 dur:0.20 env:arp vol:0.65

@SFX :hit
wave:saw freq:200->75 dur:0.18 env:drop vol:0.7

@SFX :clear
wave:organ freq:523->659->784->1046 dur:0.35 env:arp vol:0.7

@MUSIC :funk_bgm
# Funky Blue-note Clavinet in E minor (T136, 8 bars = 32 beats)
ch0 wave=phaser vol=3 T136 L8 O4 e8 r8 g8 a8 b8 a#8 a8 g8 e4 r8 d8 e8 g8 r4 b8 r8 O5 d8 e8 d8 b8 a8 g8 e4 r8 d8 e4 r4 e8 r8 g8 a8 b8 d8 b8 a8 g8 e8 d8 e8 g4 r4 a8 b8 a8 g8 e8 d8 b8 g8 e2 r2
ch1 wave=saw vol=3 T136 L8 O2 e8 O3 e8 O2 e8 g8 a8 b8 O3 d8 O2 b8 e8 O3 e8 O2 e8 g8 a4 b4 e8 O3 e8 O2 e8 g8 a8 b8 O3 d8 O2 b8 e8 O3 e8 O2 e8 d8 e4 r4 a8 O3 a8 O2 a8 g8 e4 g4 b8 O3 b8 O2 b8 a8 g4 a4 e8 O3 e8 O2 e8 g8 a8 b8 O3 d8 O2 b8 e8 O3 e8 O2 b8 g8 e4 r4
ch2 wave=pulse12 vol=2 T136 L8 O4 r4 b4 r4 b4 r4 g4 r4 g4 r4 e4 r4 e4 r4 g4 r4 b4 r4 c4 r4 c4 r4 d4 r4 d4 r4 b4 r4 b4 r4 g4 r4 r4
ch3 wave=noise vol=1 T136 L16 O4 c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r r r c r c r c r c r c r c r
