config(
  title: "POCKET TACTICS CROWN",
  width: 480,
  height: 270,
  save_id: "pocket_tactics_crown",
  save_salt: "p5g66pt6",
  pad: false
)

$cfg = {
  w: 480,
  h: 270,
  ts: 16,
  ox: 24,
  oy: 38,
  cols: 16,
  rows: 12
}

$unit_specs = {
  knight: { name: "騎士ナイト",   team: :ally,  hp: 12, atk: 5, mov: 4, rng_min: 1, rng_max: 1, push: true },
  archer: { name: "弓兵アーチャー", team: :ally,  hp: 8,  atk: 4, mov: 3, rng_min: 2, rng_max: 3, push: false },
  mage:   { name: "魔導士メイジ", team: :ally,  hp: 7,  atk: 6, mov: 3, rng_min: 1, rng_max: 2, push: true },
  orc:    { name: "オーク兵",     team: :enemy, hp: 9,  atk: 4, mov: 3, rng_min: 1, rng_max: 1, push: false },
  wyvern: { name: "飛竜ワイバーン", team: :enemy, hp: 11, atk: 5, mov: 4, rng_min: 1, rng_max: 1, push: false },
  boss:   { name: "魔王将軍",     team: :enemy, hp: 18, atk: 6, mov: 3, rng_min: 1, rng_max: 2, push: true }
}

$chapters = [
  { map: :chap1, name: "第1章 国境の川辺",     tint: "#589060" },
  { map: :chap2, name: "第2章 霧の古戦場",     tint: "#507888" },
  { map: :chap3, name: "第3章 渓谷の砦",       tint: "#787058" },
  { map: :chap4, name: "第4章 翡翠の森",       tint: "#388858" },
  { map: :chap5, name: "第5章 灼熱の溶岩橋",   tint: "#B84830" },
  { map: :chap6, name: "第6章 双子城塞",       tint: "#586090" },
  { map: :chap7, name: "第7章 飛竜の断崖",     tint: "#784880" },
  { map: :chap8, name: "第8章 王冠の玉座",     tint: "#A03848" }
]

class TitleScene
  def initialize
    @clears = save_get("clears", 0)
    @medals = save_get("medals", 0)
    @tick = 0
    music(:baroque_bgm, true, 0.7)
  end

  def update
    @tick += 1
    if btnp(1) || btnp(2) || btnp(:mouse_l)
      sfx(:confirm)
      run TacticsScene.new(0, 0)
    end
  end

  def draw
    cls(0)
    bg(:mountain, dim: 0.5, tint: "#486898", scroll_x: @tick * 0.15, mirror_x: true)

    f = (@tick / 14) % 2
    spr(spr_id(:knight, f), 84, 158, false, nil, 0.0, 2.0)
    spr(spr_id(:archer, f), 132, 158, false, nil, 0.0, 2.0)
    spr(spr_id(:mage, f), 180, 158, false, nil, 0.0, 2.0)
    spr(spr_id(:orc, f), 296, 158, true, nil, 0.0, 2.0)
    spr(spr_id(:boss, f), 348, 154, true, nil, 0.0, 2.0)

    print_text("POCKET TACTICS CROWN", 240, 24, 10, 16, 1.0, :center, 0, 1)
    print_text("地形効果 & ノックバック水没連携 SRPG (全8章)", 240, 50, 7, 8, 1.0, :center, 0)

    rectfill(90, 72, 300, 62, 0, 0.8)
    rect(90, 72, 300, 62, 10, 1)
    print_text("十字キー / マウス : カーソル移動・選択", 240, 82, 7, 8, 1.0, :center, 0)
    print_text("Z / クリック : 移動・攻撃 (X : 待機/キャンセル)", 240, 98, 11, 8, 1.0, :center, 0)
    print_text("騎士・魔導士の攻撃は敵を1マス弾き飛ばし水没即死!", 240, 114, 12, 8, 1.0, :center, 0)

    rectfill(120, 198, 240, 22, 0, 0.8)
    rect(120, 198, 240, 22, 5, 1)
    print_text("制覇数:#{@clears}  無犠牲勲章:#{@medals}/8", 240, 205, 10, 8, 1.0, :center, 0)

    pulse = (sin(@tick * 0.1) * 0.3 + 0.7).clamp(0.4, 1.0)
    print_text("PRESS Z OR CLICK TO MARCH", 240, 236, 10, 8, pulse, :center, 0)
  end
end

class TacticsScene
  def initialize(chap_idx, medals)
    @chap_idx = chap_idx
    @medals = medals
    @w = $cfg[:w]
    @h = $cfg[:h]
    @ts = $cfg[:ts]
    @ox = $cfg[:ox]
    @oy = $cfg[:oy]
    @cols = $cfg[:cols]
    @rows = $cfg[:rows]
    @tick = 0
    @shake = 0.0
    @end_t = 0
    @win = false
    load_chapter(@chap_idx)
  end

  def load_chapter(idx)
    ch = $chapters[idx]
    map_use(ch[:map])
    map_reset(ch[:map])
    @units = []
    objs = map_objects
    i = 0
    while i < objs.size
      o = objs[i]
      kind = o[:type].to_sym
      sp = $unit_specs[kind]
      if sp
        @units << {
          id: i, kind: kind, name: sp[:name], team: sp[:team],
          gx: (o[:x] / @ts).to_i, gy: (o[:y] / @ts).to_i,
          hp: sp[:hp], max_hp: sp[:hp], atk: sp[:atk], mov: sp[:mov],
          rng_min: sp[:rng_min], rng_max: sp[:rng_max], push: sp[:push],
          acted: false, moved: false
        }
      end
      i += 1
    end

    @cx = 2
    @cy = 6
    first = @units.find { |u| u[:team] == :ally }
    if first
      @cx = first[:gx]
      @cy = first[:gy]
    end
    @phase = :player_select # :player_select, :player_move, :player_act, :enemy_turn
    @sel_unit = nil
    @move_cells = []
    @atk_cells = []
    @enemy_cd = 0
    @particles = []
    @popups = []
    @casualties = 0
  end

  def unit_at(gx, gy)
    i = 0
    while i < @units.size
      u = @units[i]
      return u if u[:hp] > 0 && u[:gx] == gx && u[:gy] == gy
      i += 1
    end
    nil
  end

  def hazard_tile?(gx, gy)
    return false if gx < 0 || gx >= @cols || gy < 0 || gy >= @rows
    t = mget(gx, gy)
    t == spr_id(:water) || t == spr_id(:lava)
  end

  def move_cost(gx, gy, team)
    return 99 if gx < 0 || gx >= @cols || gy < 0 || gy >= @rows
    t = mget(gx, gy)
    return 99 if t == spr_id(:wall) || t == spr_id(:water) || t == spr_id(:lava)
    u = unit_at(gx, gy)
    return 99 if u && u[:team] != team
    return 2 if t == spr_id(:mountain)
    1
  end

  def calc_move_cells(u)
    @move_cells = []
    dist = {}
    q = [[u[:gx], u[:gy], 0]]
    dist["#{u[:gx]},#{u[:gy]}"] = 0
    dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]]
    while q.size > 0
      cur = q.shift
      cx = cur[0]; cy = cur[1]; cd = cur[2]
      occ = unit_at(cx, cy)
      @move_cells << [cx, cy] if occ.nil? || occ == u
      di = 0
      while di < 4
        nx = cx + dirs[di][0]
        ny = cy + dirs[di][1]
        c = move_cost(nx, ny, u[:team])
        nd = cd + c
        k = "#{nx},#{ny}"
        if nd <= u[:mov] && (!dist.has_key?(k) || nd < dist[k])
          dist[k] = nd
          q << [nx, ny, nd]
        end
        di += 1
      end
    end
  end

  def calc_atk_cells(u)
    @atk_cells = []
    y = 0
    while y < @rows
      x = 0
      while x < @cols
        d = (x - u[:gx]).abs + (y - u[:gy]).abs
        if d >= u[:rng_min] && d <= u[:rng_max]
          @atk_cells << [x, y]
        end
        x += 1
      end
      y += 1
    end
  end

  def terrain_info(gx, gy)
    t = mget(gx, gy)
    if t == spr_id(:forest)
      { name: "森", def: 1, atk: 0, desc: "防御+1 回避UP" }
    elsif t == spr_id(:fort)
      { name: "砦", def: 2, atk: 0, desc: "防御+2 毎T回復+2" }
    elsif t == spr_id(:mountain)
      { name: "山", def: 1, atk: 1, desc: "高所攻撃+1 防御+1" }
    elsif t == spr_id(:water)
      { name: "水", def: 0, atk: 0, desc: "押出で水没即死!" }
    elsif t == spr_id(:lava)
      { name: "溶岩", def: 0, atk: 0, desc: "押出で焼滅即死!" }
    elsif t == spr_id(:wall)
      { name: "壁", def: 0, atk: 0, desc: "進入不可" }
    else
      { name: "平地", def: 0, atk: 0, desc: "補正なし" }
    end
  end

  def update
    @tick += 1
    @shake *= 0.84 if @shake > 0.1
    @shake = 0.0 if @shake <= 0.1

    update_particles
    update_popups

    if @end_t > 0
      @end_t -= 1
      if @end_t == 0
        if @win
          @medals += 1 if @casualties == 0
          if @chap_idx + 1 < $chapters.size
            run TacticsScene.new(@chap_idx + 1, @medals)
          else
            save_set("clears", save_get("clears", 0) + 1)
            pm = save_get("medals", 0)
            save_set("medals", @medals) if @medals > pm
            run ResultScene.new(@medals)
          end
        else
          load_chapter(@chap_idx)
        end
      end
      return
    end

    if @phase == :enemy_turn
      update_enemy_turn
      return
    end

    # Cursor movement (Keyboard + Mouse)
    if btnp(:left) && @cx > 0
      @cx -= 1; sfx(:select)
    elsif btnp(:right) && @cx < @cols - 1
      @cx += 1; sfx(:select)
    elsif btnp(:up) && @cy > 0
      @cy -= 1; sfx(:select)
    elsif btnp(:down) && @cy < @rows - 1
      @cy += 1; sfx(:select)
    end

    mx = mouse_x
    my = mouse_y
    if mx >= @ox && mx < @ox + @cols * @ts && my >= @oy && my < @oy + @rows * @ts
      mgx = ((mx - @ox) / @ts).to_i
      mgy = ((my - @oy) / @ts).to_i
      if btnp(:mouse_l)
        @cx = mgx
        @cy = mgy
      end
    end

    if btnp(1) || btnp(:mouse_l)
      handle_confirm
    elsif btnp(2) || btnp(:mouse_r)
      handle_cancel
    end
  end

  def handle_confirm
    if @phase == :player_select
      u = unit_at(@cx, @cy)
      if u && u[:team] == :ally && !u[:acted]
        @sel_unit = u
        @orig_gx = u[:gx]
        @orig_gy = u[:gy]
        calc_move_cells(u)
        @phase = :player_move
        sfx(:confirm)
      end
    elsif @phase == :player_move
      if @move_cells.any? { |c| c[0] == @cx && c[1] == @cy }
        @sel_unit[:gx] = @cx
        @sel_unit[:gy] = @cy
        @sel_unit[:moved] = true
        calc_atk_cells(@sel_unit)
        @phase = :player_act
        sfx(:move)
      end
    elsif @phase == :player_act
      target = unit_at(@cx, @cy)
      if target && target[:team] == :enemy && @atk_cells.any? { |c| c[0] == @cx && c[1] == @cy }
        perform_attack(@sel_unit, target)
        finish_unit_action
      elsif @cx == @sel_unit[:gx] && @cy == @sel_unit[:gy]
        finish_unit_action
      end
    end
  end

  def handle_cancel
    if @phase == :player_move
      @sel_unit = nil
      @move_cells = []
      @phase = :player_select
      sfx(:select)
    elsif @phase == :player_act
      @sel_unit[:gx] = @orig_gx
      @sel_unit[:gy] = @orig_gy
      @sel_unit[:moved] = false
      calc_move_cells(@sel_unit)
      @phase = :player_move
      sfx(:select)
    end
  end

  def finish_unit_action
    @sel_unit[:acted] = true
    @sel_unit = nil
    @move_cells = []
    @atk_cells = []
    @phase = :player_select
    check_battle_end
    return if @end_t > 0

    all_acted = true
    i = 0
    while i < @units.size
      u = @units[i]
      if u[:team] == :ally && u[:hp] > 0 && !u[:acted]
        all_acted = false
        break
      end
      i += 1
    end
    if all_acted
      start_enemy_turn
    end
  end

  def perform_attack(att, defn)
    at_info = terrain_info(att[:gx], att[:gy])
    df_info = terrain_info(defn[:gx], defn[:gy])
    dmg = (att[:atk] + at_info[:atk] - df_info[:def]).clamp(1, 20)
    defn[:hp] -= dmg
    @shake = 4.0
    if att[:kind] == :archer
      sfx(:arrow)
    elsif att[:kind] == :mage
      sfx(:magic)
    else
      sfx(:slash)
    end
    spawn_sparks(@ox + defn[:gx] * @ts + 8, @oy + defn[:gy] * @ts + 8, 8, 8)
    @popups << { x: @ox + defn[:gx] * @ts + 8, y: @oy + defn[:gy] * @ts, txt: "-#{dmg}", col: 8, t: 28 }

    # Knockback!
    if defn[:hp] > 0 && att[:push]
      dx = (defn[:gx] <=> att[:gx])
      dy = (defn[:gy] <=> att[:gy])
      dx = 0 if dy.abs >= dx.abs && dy != 0
      dy = 0 if dx != 0
      px = defn[:gx] + dx
      py = defn[:gy] + dy
      if hazard_tile?(px, py)
        defn[:gx] = px
        defn[:gy] = py
        defn[:hp] = 0
        sfx(:splash)
        spawn_sparks(@ox + px * @ts + 8, @oy + py * @ts + 8, 12, 14)
        @popups << { x: @ox + px * @ts + 8, y: @oy + py * @ts - 6, txt: "水没即死!", col: 12, t: 38 }
      elsif px >= 0 && px < @cols && py >= 0 && py < @rows && mget(px, py) != spr_id(:wall) && unit_at(px, py).nil?
        defn[:gx] = px
        defn[:gy] = py
      end
    end

    if defn[:hp] <= 0 && defn[:team] == :ally
      @casualties += 1
    end
  end

  def start_enemy_turn
    @phase = :enemy_turn
    @enemy_idx = 0
    @enemy_cd = 16
    i = 0
    while i < @units.size
      u = @units[i]
      if u[:hp] > 0 && u[:team] == :enemy && mget(u[:gx], u[:gy]) == spr_id(:fort) && u[:hp] < u[:max_hp]
        u[:hp] = (u[:hp] + 2).clamp(0, u[:max_hp])
      end
      i += 1
    end
  end

  def update_enemy_turn
    @enemy_cd -= 1
    return if @enemy_cd > 0

    while @enemy_idx < @units.size
      u = @units[@enemy_idx]
      @enemy_idx += 1
      next if u[:hp] <= 0 || u[:team] != :enemy

      # Find closest ally
      target = nil
      best_d = 999
      ai = 0
      while ai < @units.size
        a = @units[ai]
        if a[:hp] > 0 && a[:team] == :ally
          d = (a[:gx] - u[:gx]).abs + (a[:gy] - u[:gy]).abs
          if d < best_d
            best_d = d
            target = a
          end
        end
        ai += 1
      end

      if target
        calc_move_cells(u)
        best_cell = [u[:gx], u[:gy]]
        best_score = 999
        mi = 0
        while mi < @move_cells.size
          mc = @move_cells[mi]
          d = (mc[0] - target[:gx]).abs + (mc[1] - target[:gy]).abs
          if d >= u[:rng_min] && d <= u[:rng_max]
            best_cell = mc
            best_score = -1
            break
          elsif d < best_score
            best_score = d
            best_cell = mc
          end
          mi += 1
        end
        u[:gx] = best_cell[0]
        u[:gy] = best_cell[1]
        d_after = (u[:gx] - target[:gx]).abs + (u[:gy] - target[:gy]).abs
        if d_after >= u[:rng_min] && d_after <= u[:rng_max]
          perform_attack(u, target)
        else
          sfx(:move, -1, 0.5)
        end
      end

      @enemy_cd = 16
      check_battle_end
      return
    end

    # Back to player turn
    @phase = :player_select
    i = 0
    while i < @units.size
      u = @units[i]
      if u[:hp] > 0 && u[:team] == :ally
        u[:acted] = false
        u[:moved] = false
        if mget(u[:gx], u[:gy]) == spr_id(:fort) && u[:hp] < u[:max_hp]
          u[:hp] = (u[:hp] + 2).clamp(0, u[:max_hp])
          sfx(:heal)
          @popups << { x: @ox + u[:gx] * @ts + 8, y: @oy + u[:gy] * @ts, txt: "+2 HP", col: 11, t: 26 }
        end
      end
      i += 1
    end
  end

  def check_battle_end
    allies = 0
    enemies = 0
    i = 0
    while i < @units.size
      u = @units[i]
      if u[:hp] > 0
        u[:team] == :ally ? (allies += 1) : (enemies += 1)
      end
      i += 1
    end
    if enemies == 0
      @win = true
      @end_t = 55
      sfx(:clear)
      @popups << { x: @ox + 128, y: @oy + 88, txt: "勝利! CHAPTER CLEAR!", col: 10, t: 55 }
    elsif allies == 0
      @win = false
      @end_t = 55
      @popups << { x: @ox + 128, y: @oy + 88, txt: "全滅... RETRY", col: 8, t: 55 }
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
    ch = $chapters[@chap_idx]
    cls(0)
    bg(:mountain, dim: 0.55, tint: ch[:tint], scroll_x: @tick * 0.08, mirror_x: true)

    sx_off = ((rand - 0.5) * @shake * 2).to_i
    sy_off = ((rand - 0.5) * @shake * 2).to_i
    ox = @ox + sx_off
    oy = @oy + sy_off

    # Board base
    rectfill(ox, oy, @cols * @ts, @rows * @ts, 3, 0.45)
    map(ch[:map], 0, 0, ox, oy)

    # Grid lines
    gx = 0
    while gx <= @cols
      line(ox + gx * @ts, oy, ox + gx * @ts, oy + @rows * @ts, 0, 1, 0.25)
      gx += 1
    end
    gy = 0
    while gy <= @rows
      line(ox, oy + gy * @ts, ox + @cols * @ts, oy + gy * @ts, 0, 1, 0.25)
      gy += 1
    end

    # Move / Attack highlights
    if @phase == :player_move
      i = 0
      while i < @move_cells.size
        c = @move_cells[i]
        rectfill(ox + c[0] * @ts + 1, oy + c[1] * @ts + 1, @ts - 2, @ts - 2, 12, 0.35)
        i += 1
      end
    elsif @phase == :player_act
      i = 0
      while i < @atk_cells.size
        c = @atk_cells[i]
        rectfill(ox + c[0] * @ts + 1, oy + c[1] * @ts + 1, @ts - 2, @ts - 2, 8, 0.35)
        i += 1
      end
    end

    # Units
    uf = (@tick / 14) % 2
    i = 0
    while i < @units.size
      u = @units[i]
      if u[:hp] > 0
        ux = ox + u[:gx] * @ts
        uy = oy + u[:gy] * @ts
        pal_swap = (u[:team] == :ally && u[:acted]) ? 2 : nil
        spr(spr_id(u[:kind], uf), ux, uy, u[:team] == :enemy, pal_swap)
        # HP mini bar
        bw = ((u[:hp].to_f / u[:max_hp]) * 12).to_i
        rectfill(ux + 2, uy + 13, 12, 2, 0, 0.85)
        rectfill(ux + 2, uy + 13, bw, 2, u[:team] == :ally ? 11 : 8)
      end
      i += 1
    end

    # Cursor
    rect(ox + @cx * @ts, oy + @cy * @ts, @ts, @ts, 10, 2)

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

    # Top Header
    rectfill(0, 0, @w, 24, 0, 0.82)
    print_text(ch[:name], 12, 8, 10, 8, 1.0, :left, 0)
    turn_txt = @phase == :enemy_turn ? "ENEMY TURN" : "PLAYER TURN"
    print_text(turn_txt, 280, 8, @phase == :enemy_turn ? 8 : 11, 8, 1.0, :right, 0)

    # Right Tactical Panel (x: 296..470)
    rectfill(294, 34, 176, 198, 0, 0.82)
    rect(294, 34, 176, 198, 6, 1)
    ti = terrain_info(@cx, @cy)
    print_text("地形: #{ti[:name]}", 304, 42, 10, 8, 1.0, :left, 0)
    print_text(ti[:desc], 304, 56, 7, 8, 1.0, :left, 0)
    line(300, 72, 464, 72, 5, 1)

    hu = unit_at(@cx, @cy) || @sel_unit
    if hu
      print_text(hu[:name], 304, 80, hu[:team] == :ally ? 12 : 8, 8, 1.0, :left, 0)
      print_text("HP : #{hu[:hp]} / #{hu[:max_hp]}", 304, 96, 7, 8, 1.0, :left, 0)
      print_text("ATK: #{hu[:atk]}  MOV: #{hu[:mov]}", 304, 110, 7, 8, 1.0, :left, 0)
      print_text("RNG: #{hu[:rng_min]}-#{hu[:rng_max]}", 304, 124, 7, 8, 1.0, :left, 0)
      print_text(hu[:push] ? "特技: ノックバック" : "特技: 通常攻撃", 304, 138, 10, 8, 1.0, :left, 0)
    else
      print_text("ユニット未選択", 304, 84, 6, 8, 1.0, :left, 0)
      print_text("味方を選択して進軍!", 304, 102, 7, 8, 1.0, :left, 0)
    end

    line(300, 162, 464, 162, 5, 1)
    print_text("Z/クリック: 決定", 304, 172, 11, 8, 1.0, :left, 0)
    print_text("X/右クリック: 戻す", 304, 188, 14, 8, 1.0, :left, 0)
    print_text("水/溶岩に押出して即死!", 304, 206, 12, 8, 1.0, :left, 0)
  end
end

class ResultScene
  def initialize(medals)
    @medals = medals
    @tick = 0
    music(:baroque_bgm, true, 0.6)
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
    bg(:mountain, dim: 0.5, tint: "#5878B0", scroll_x: @tick * 0.18, mirror_x: true)
    print_text("CROWN VICTORIOUS!", 240, 56, 10, 16, 1.0, :center, 0, 1)
    print_text("全8章を制覇!  無犠牲勲章: #{@medals} / 8", 240, 118, 7, 8, 1.0, :center, 0)
    print_text("PRESS Z TO TITLE", 240, 192, 10, 8, 1.0, :center, 0)
  end
end

run TitleScene.new

__END__
@PALETTE 1
1: #161828
C: #3888E8  # Ally blue
8: #E83848  # Enemy red
A: #FFE048  # Gold crown / fort
3: #1E6840  # Forest shadow
B: #38B860  # Grass / forest
4: #785038  # Mountain brown
9: #E88828  # Lava / fire

@PALETTE 2
C: #607088
A: #9098A8
8: #806070

@SPRITE :knight 16x16 pal:1
.....11AA11.....
....1CCCCCC1....
...1C777777C1...
...1C111111C1...
...1C1C77C1C1...
....1CCCCCC1....
..161CCCCCC161..
..161CAAAAC161..
..161CCCCCC161..
....1CC11CC1....
....161..161....
...111....111...
................
................
................
................
---
.....11AA11.....
....1CCCCCC1....
...1C777777C1...
...1C111111C1...
...1C1C77C1C1...
....1CCCCCC1....
..161CCCCCC161..
..161CAAAAC161..
..161CCCCCC161..
....1CC11CC1....
.....161161.....
....111..111....
................
................
................
................

@SPRITE :archer 16x16 pal:1
.....11BB11.....
....1BBBBBB1....
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
...11BBBBBB11...
..41BBBBBBBB1...
..4.1BBBBBB1....
..4..1B11B1.....
.....141141.....
....111..111....
................
................
................
................
................
---
.....11BB11.....
....1BBBBBB1....
...11FFFFFF11...
...1FF1FF1FF1...
....1FFFFFF1....
...11BBBBBB11...
..41BBBBBBBB1...
..4.1BBBBBB1....
..4..1B11B1.....
......1441......
.....11..11.....
................
................
................
................
................

@SPRITE :mage 16x16 pal:1
......1AA1......
.....1CCCC1.....
....1CCCCCC1....
...1111111111...
....1FF11FF1....
....1FFFFFF1....
...11DDDDDD11...
..A1DDDDDDDD1...
..4.1DDDDDD1....
..4..1D11D1.....
....111..111....
................
................
................
................
................
---
......1AA1......
.....1CCCC1.....
....1CCCCCC1....
...1111111111...
....1FF11FF1....
....1FFFFFF1....
...11DDDDDD11...
..A1DDDDDDDD1...
..4.1DDDDDD1....
..4..1D11D1.....
.....11..11.....
................
................
................
................
................

@SPRITE :orc 16x16 pal:1
....11111111....
...1333333331...
..137133331731..
..133333333331..
...1371331731...
...1188888811...
..188888888881..
..181888888181..
....18811881....
....14411441....
...111....111...
................
................
................
................
................
---
....11111111....
...1333333331...
..137133331731..
..133333333331..
...1371331731...
...1188888811...
..188888888881..
..181888888181..
....18811881....
.....141141.....
....111..111....
................
................
................
................
................

@SPRITE :wyvern 16x16 pal:1
.11..........11.
1881..1111..1881
1888118888118881
.18888A88A88881.
..118888888811..
....18888881....
....18188181....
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
...1881111881...
..188888888881..
..1888A88A8881..
...1188888811...
....18888881....
....18188181....
.....11..11.....
................
................
................
................
................
................
................
................

@SPRITE :boss 16x16 pal:1
..11..1AA1..11..
..1A11888811A1..
...1888888881...
..188A1881A881..
..188888888881..
...1188888811...
..12288AA88221..
.12218888881221.
.12.18811881.21.
....18811881....
...111....111...
................
................
................
................
................
---
..11..1AA1..11..
..1A11888811A1..
...1888888881...
..188A1881A881..
..188888888881..
...1188888811...
..12288AA88221..
.12218888881221.
.12.18811881.21.
.....181181.....
....111..111....
................
................
................
................
................

@SPRITE :forest 16x16 pal:1
....111111......
...1BBBBBB1.....
..1BB7BBBB31....
..1BBBBBB331....
...133BB331.....
.....1441.......
....114411......
.........11111..
........1BBBBB1.
.......1BB7BBB31
.......1BBBBBB31
........1333331.
..........141...
.........11411..
................
................

@SPRITE :fort 16x16 pal:1
111..1111..11111
1661166661166661
1666666666666661
1555555555555551
1666611111166661
16661AAAAAA16661
15551A7777A15551
15551AAAAAA15551
1555111111115551
1111111111111111
................
................
................
................
................
................

@SPRITE :mountain 16x16 pal:1
.......11.......
......1771......
.....177661.....
....16664441....
...1664444441...
..144444444441..
.14444444444441.
1444444444444441
1111111111111111
................
................
................
................
................
................
................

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

@SPRITE :lava 16x16 pal:1
9999999999999999
99AA9999999AA999
9999998899999999
99999AA999998899
9999999999999999
99AA99998899AA99
9999999999999999
88999AA999999999
9999999999AA9999
9988999999999988
999999AA99999999
9999999999889999
99AA999999999999
99999988999AA999
9999999999999999
9999999999999999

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

@MAP :chap1 0 0
W = :wall
F = :forest
H = :fort
M = :mountain
~ = :water
L = :lava

.......~~.......
.......~~.......
...F...~~...F...
.......~~.......
.......~~.......
.......~~.......
.......~~.......
.......~~.......
...F...~~...F...
.......~~.......
.......~~.......
.......~~.......

@OBJECTS :chap1
knight 64 80
archer 48 112
orc 144 64
orc 144 112

@MAP :chap2 0 0
....~~....~~....
....~~....~~....
..F.~~.H..~~.F..
....~~....~~....
....~~....~~....
................
................
....~~....~~....
..F.~~.H..~~.F..
....~~....~~....
....~~....~~....
....~~....~~....

@OBJECTS :chap2
knight 48 80
mage 32 96
archer 16 112
orc 160 48
orc 160 128

@MAP :chap3 0 0
WWWWWW....WWWWWW
W..............W
....M..H...M....
....M......M....
~~~~........~~~~
~~~~........~~~~
~~~~........~~~~
~~~~........~~~~
....M......M....
....M..H...M....
W..............W
WWWWWW....WWWWWW

@OBJECTS :chap3
knight 96 144
archer 112 160
mage 128 144
orc 96 48
orc 144 48
wyvern 112 32

@MAP :chap4 0 0
..FF..~~~~..FF..
..FF..~~~~..FF..
......~~~~......
..FF........FF..
..FF...H....FF..
................
................
..FF...H....FF..
..FF........FF..
......~~~~......
..FF..~~~~..FF..
..FF..~~~~..FF..

@OBJECTS :chap4
knight 48 80
archer 32 96
mage 48 112
orc 176 48
orc 176 128
wyvern 192 80

@MAP :chap5 0 0
LLLLL......LLLLL
LLLLL......LLLLL
LLLL...H....LLLL
LLL..........LLL
LLLL........LLLL
LLLLL......LLLLL
LLLLL......LLLLL
LLLL........LLLL
LLL..........LLL
LLLL...H....LLLL
LLLLL......LLLLL
LLLLL......LLLLL

@OBJECTS :chap5
knight 96 144
mage 112 144
archer 128 160
orc 96 48
wyvern 128 48
orc 144 64

@MAP :chap6 0 0
WW..~~~~~~~~..WW
....~~~~~~~~....
..H....~~....H..
.......~~.......
.......~~.......
................
................
.......~~.......
.......~~.......
..H....~~....H..
....~~~~~~~~....
WW..~~~~~~~~..WW

@OBJECTS :chap6
knight 48 80
archer 32 96
mage 48 112
orc 192 48
wyvern 192 128
orc 176 80

@MAP :chap7 0 0
~~~~..MMMM..~~~~
~~~~..MMMM..~~~~
~~.....H......~~
................
..M..........M..
..M..........M..
..M..........M..
..M..........M..
................
~~.....H......~~
~~~~..MMMM..~~~~
~~~~..MMMM..~~~~

@OBJECTS :chap7
knight 48 80
archer 32 96
mage 48 112
wyvern 192 48
wyvern 192 128
orc 160 80

@MAP :chap8 0 0
WWWW..LLLL..WWWW
W..............W
..H...MMMM...H..
......~~~~......
......~~~~......
................
................
......~~~~......
......~~~~......
..H...MMMM...H..
W..............W
WWWW..LLLL..WWWW

@OBJECTS :chap8
knight 48 80
archer 32 96
mage 48 112
orc 192 48
wyvern 192 128
boss 208 80

@SFX :select
wave:organ freq:440->587 dur:0.05 env:decay vol:0.5

@SFX :confirm
wave:organ freq:523->784 dur:0.12 env:arp vol:0.6

@SFX :move
wave:triangle freq:220->330 dur:0.08 env:decay vol:0.5

@SFX :slash
wave:saw freq:520->180 dur:0.14 env:drop vol:0.7

@SFX :arrow
wave:pulse12 freq:880->330 dur:0.10 env:decay vol:0.55

@SFX :magic
wave:phaser freq:440->880->1320 dur:0.20 env:arp vol:0.65

@SFX :splash
wave:noise freq:600->120 dur:0.24 env:drop vol:0.7

@SFX :heal
wave:organ freq:523->659->784->1046 dur:0.22 env:arp vol:0.6

@SFX :clear
wave:organ freq:440->554->659->880 dur:0.38 env:arp vol:0.7

@MUSIC :baroque_bgm
# Baroque Dotted March in D minor (T120, 8 bars = 32 beats)
ch0 wave=organ vol=3 T120 L8 O5 d4. e8 f4 d4 a4. g8 f4 e4 d4. e8 f8 g8 a8 f8 e4. d8 c#2 d4. e8 f4 g4 a4. g8 f4 e4 d4. f8 e8 d8 c#8 e8 d2 r2
ch1 wave=saw vol=2 T120 L8 O3 d4 a4 d4 a4 c4 g4 d4 a4 b-4 f4 a4 f4 a4 e4 a4 e4 d4 a4 g4 d4 f4 c4 g4 c4 d4 a4 a4 e4 d4 a4 d2
ch2 wave=tri vol=2 T120 L8 O4 r2 a4 r4 f4 r4 a4 r4 f4 r4 d4 r4 a4 r4 a4 r4 a4 r4 b-4 r4 c4 r4 a4 r4 f4 r4 e4 r4 f4 r4 r2
ch3 wave=noise vol=1 T120 L16 O4 c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r c r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r r r c r c r c r r r c r r r c r c r c r c r c r r r
