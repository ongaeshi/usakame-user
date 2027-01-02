# =============================================================================
# 84_cannon_hijack.rb - CANNON HIJACK
# 題材: 空を飛ぶヘリコプター × 大砲で乗り込む
#
# === 面白さの源泉 (Design Brief) ===
# 1. 遊んでいる最中の感覚 (1文):
#    燃料が尽きかけ火花を散らすヘリから人間大砲で空へ飛び出し、敵弾をかすめ
#    ながら偏差撃ちで次のヘリのコクピットへドンピシャで乗り込み、乗り捨てた
#    機体の爆発で周囲の敵を吹き飛ばしながら空を飛び継いでいく。
# 2. 単純プレイが上手なプレイに負ける理由:
#    - 放置(idle): 燃料切れで墜落、または狙い撃ち対空弾で被弾し撃墜される。
#    - 連打(mash): チャージ不足で飛距離が出ず、次のヘリに届かず海へ落下する。
#    - 押しっぱなし(hold): 過充電で暴発失速し、発射できずに燃料切れ・被弾する。
#    - 定位置(camp): 飛来ヘリの高度・速度・向きが毎回変わるため外れ続け、
#      燃料切れと狙い撃ち弾で撃墜される。
# 3. 得点や進行が生まれる出来事:
#    - :hijack (大砲乗り込み + コンボ倍率 + LONG SHOT / CLUTCH ボーナス)
#    - :wreck_kill (乗り捨てた旧ヘリの体当たり爆撃で敵機・敵弾を撃破)
#    - :air_star (大砲飛行中に空中スターを通過回収)
#    - :wave_up (5回乗り込みごとにウェーブ上昇、空の色と脅威が変化)
# 4. 時間がたつと何が難しくなるか:
#    ウェーブと経過時間に応じ、ヘリの巡航速度上昇・燃料消費加速・武装赤ヘリ
#    と狙い撃ち対空弾の増加により、回避と偏差撃ちの判断密度が高まる。
# =============================================================================

config(
  width: 256,
  height: 256,
  scale: 2.0,
  title: "CANNON HIJACK"
)

$cfg = {
  scene: arg(:scene, :title),
  stage: arg(:stage, 1),
  bot: arg(:bot, :none), # :none | :idle | :mash | :hold | :camp | :human
  god: arg(:god, false)
}

# 物理・バランス定数
GRAVITY = 0.14
MIN_LAUNCH_SPEED = 2.6
MAX_LAUNCH_SPEED = 7.4
CHARGE_MAX_FRAMES = 34
OVERHEAT_FRAMES = 54
BOAT_Y = 218.0
SEA_Y = 230.0
HIJACK_RADIUS = 21.0
MAX_FUEL_BASE = 330.0

# -----------------------------------------------------------------------------
# EffectSystem: ヒットストップ・画面揺れ・パーティクル・ポップアップ文字
# -----------------------------------------------------------------------------
class EffectSystem
  attr_reader :hitstop

  def initialize
    @hitstop = 0
    @shake_timer = 0
    @shake_amp = 0
    @flash_timer = 0
    @flash_col = 7
    @particles = []
    @popups = []
    @rings = []
  end

  def spawn_ring(x, y, max_r, col = 10)
    @rings << {
      x: x.to_f,
      y: y.to_f,
      r: 4.0,
      max_r: max_r.to_f,
      col: col
    }
  end

  def trigger_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def trigger_shake(frames, amp)
    @shake_timer = frames if frames > @shake_timer
    @shake_amp = amp if amp > @shake_amp
  end

  def trigger_flash(frames, col = 7)
    @flash_timer = frames
    @flash_col = col
  end

  def spawn_burst(x, y, count, cols, speed_min = 0.8, speed_max = 3.2, life = 18)
    i = 0
    while i < count
      ang = rand * 6.28318
      spd = speed_min + rand * (speed_max - speed_min)
      @particles << {
        x: x.to_f,
        y: y.to_f,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        col: cols[rand(cols.size)],
        life: life + rand(8),
        max_life: life + 8,
        size: 1 + rand(2)
      }
      i += 1
    end
  end

  def spawn_smoke(x, y, col = 6)
    @particles << {
      x: x.to_f + (rand * 4.0 - 2.0),
      y: y.to_f + (rand * 4.0 - 2.0),
      vx: (rand - 0.5) * 0.6,
      vy: -0.4 - rand * 0.5,
      col: col,
      life: 14 + rand(8),
      max_life: 22,
      size: 2
    }
  end

  def add_popup(text, x, y, col = 10)
    @popups << {
      text: text,
      x: x.to_f,
      y: y.to_f,
      col: col,
      life: 40
    }
  end

  def update
    @hitstop -= 1 if @hitstop > 0
    if @shake_timer > 0
      @shake_timer -= 1
      @shake_amp = 0 if @shake_timer <= 0
    end
    @flash_timer -= 1 if @flash_timer > 0

    kept_p = []
    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vx] *= 0.96
      p[:vy] *= 0.96
      p[:life] -= 1
      kept_p << p if p[:life] > 0
    end
    @particles = kept_p

    kept_t = []
    @popups.each do |t|
      t[:y] -= 0.45
      t[:life] -= 1
      kept_t << t if t[:life] > 0
    end
    @popups = kept_t

    kept_r = []
    @rings.each do |rg|
      rg[:r] += (rg[:max_r] - rg[:r]) * 0.25 + 1.4
      kept_r << rg if rg[:r] < rg[:max_r]
    end
    @rings = kept_r
  end

  def apply_camera
    if @shake_timer > 0 && @shake_amp > 0
      ox = rand(-@shake_amp..@shake_amp)
      oy = rand(-@shake_amp..@shake_amp)
      camera(ox, oy)
    else
      camera(0, 0)
    end
  end

  def draw_particles
    @rings.each do |rg|
      circ(rg[:x].to_i, rg[:y].to_i, rg[:r].to_i, rg[:col], 0.85)
    end
    @particles.each do |p|
      if p[:size] >= 2
        circfill(p[:x].to_i, p[:y].to_i, 1, p[:col])
      else
        pset(p[:x].to_i, p[:y].to_i, p[:col])
      end
    end
  end

  def draw_popups
    @popups.each do |t|
      px = t[:x].to_i
      py = t[:y].to_i
      w = text_width(t[:text])
      px = 4 if px - w / 2 < 4
      px = 252 - w / 2 if px + w / 2 > 252
      py = 20 if py < 20
      print_text(t[:text], px, py, t[:col], 8, 1.0, :center, 0)
    end
  end

  def draw_flash
    return if @flash_timer <= 0
    rectfill(0, 0, 256, 256, @flash_col, 0.28)
  end
end

# -----------------------------------------------------------------------------
# BotInput: 人間風ボット (:human) および反証ボット (:idle / :mash / :hold / :camp)
# -----------------------------------------------------------------------------
class BotInput
  KEYS = [:left, :right, :up, :down, 1, 2]

  def initialize(mode)
    @mode = mode
    @timer = 0
    @cur = {}
    @prev = {}
    @hold = {}
    @charge_plan = 0
    @charging = false
    @aim_dir = :up
  end

  def update(scene)
    return if @mode == :none
    KEYS.each { |k| @prev[k] = @cur[k] ? true : false }
    @cur = {}

    if @mode == :idle
      return
    elsif @mode == :mash
      @cur[(scene.frame / 24) % 2 == 0 ? :right : :left] = true
      @cur[1] = true if scene.frame % 4 < 2
      return
    elsif @mode == :hold
      @cur[1] = true
      return
    elsif @mode == :camp
      # 画面左端・一定高度に張り付き、定期的に真右へ撃つだけの定位置ボット
      @cur[:left] = true if scene.px > 26
      @cur[:up] = true if scene.py > 120
      @cur[:down] = true if scene.py < 110
      phase = scene.frame % 48
      @cur[1] = true if phase >= 10 && phase < 32
      @cur[:right] = true if phase >= 10 && phase < 32
      return
    end

    # :human ボット（反応遅延・判断間隔・見落としあり）
    update_human(scene)
  end

  def update_human(scene)
    if scene.state == :cannonball
      @charging = false
      # 飛行中: ターゲットヘリまたは味方ボートへわずかにエアステア
      tx = scene.bot_air_target_x
      if tx
        @cur[:left] = true if tx < scene.px - 6
        @cur[:right] = true if tx > scene.px + 6
      end
      if scene.bot_should_airbrake?
        @cur[2] = true
      end
      return
    end

    if @charging
      @charge_plan -= 1
      if @charge_plan > 0
        @cur[1] = true
        apply_aim_keys(@aim_dir)
      else
        # 離して発射！
        @charging = false
      end
      return
    end

    @timer -= 1
    if @timer <= 0
      @timer = 8 + rand(6) # 8〜13F の判断間隔
      @hold = {}
      unless rand(100) < 12 # 12% 見落とし
        plan = scene.bot_plan_shot
        if plan
          @charging = true
          @charge_plan = plan[:frames]
          @aim_dir = plan[:dir]
          @cur[1] = true
          apply_aim_keys(@aim_dir)
          return
        end
        move_dir = scene.bot_evade_dir
        @hold[move_dir] = true if move_dir && move_dir != :none
        @hold[2] = true if scene.bot_should_flare?
      end
    end
    @hold.each { |k, v| @cur[k] = v }
  end

  def apply_aim_keys(dir)
    if dir == :up_left
      @cur[:up] = true
      @cur[:left] = true
    elsif dir == :up_right
      @cur[:up] = true
      @cur[:right] = true
    elsif dir == :down_left
      @cur[:down] = true
      @cur[:left] = true
    elsif dir == :down_right
      @cur[:down] = true
      @cur[:right] = true
    elsif dir == :up || dir == :down || dir == :left || dir == :right
      @cur[dir] = true
    end
  end

  def down?(key)
    return btn(key) if @mode == :none
    @cur[key] ? true : false
  end

  def pressed?(key)
    return btnp(key) if @mode == :none
    (@cur[key] ? true : false) && !(@prev[key] ? true : false)
  end
end

# -----------------------------------------------------------------------------
# TitleScene
# -----------------------------------------------------------------------------
class TitleScene
  def initialize
    @tick = 0
  end

  def update
    @tick += 1
    if btnp(1) || btnp(:enter) || btnp(:space)
      sfx(:confirm)
      run GameScene.new($cfg[:stage])
    end
  end

  def draw
    # 青空グラデーション背景
    cls(12)
    rectfill(0, 0, 256, 72, 1)
    rectfill(0, 72, 256, 56, 12)
    rectfill(0, 128, 256, 94, 6, 0.25)
    rectfill(0, 222, 256, 34, 1)
    rectfill(0, 222, 256, 4, 12)

    # 流れる雲
    i = 0
    while i < 4
      cx = ((i * 76 + @tick * 0.4) % 290) - 20
      cy = 34 + (i % 3) * 34
      ovalfill(cx.to_i, cy, 18, 6, 7, 0.8)
      ovalfill(cx.to_i + 10, cy + 2, 12, 5, 7, 0.8)
      i += 1
    end

    # デモ演出: ヘリと人間砲弾の軌跡
    hx = ((@tick * 1.1) % 300) - 24
    hy = 78 + (Math.sin(@tick * 0.08) * 5).to_i
    spr(:heli_green, hx.to_i, hy, false)
    # ローター回転線
    rw = (@tick % 4 < 2) ? 14 : 6
    line(hx.to_i + 12 - rw, hy - 1, hx.to_i + 12 + rw, hy - 1, 7)

    # 下部キャノンボート
    bx = 112 + (Math.sin(@tick * 0.03) * 32).to_i
    spr(:boat, bx, 210)

    # タイトルロゴ
    rectfill(22, 26, 212, 42, 0, 0.55)
    rect(22, 26, 212, 42, 10, 1)
    print_text("CANNON HIJACK", 128, 34, 10, 16, 1.0, :center, 0)
    print_text("HELI-TO-HELI CANNON ACTION", 128, 56, 7, 8, 1.0, :center, 0)

    # 操作説明パネル
    rectfill(16, 118, 224, 66, 0, 0.65)
    rect(16, 118, 224, 66, 6, 1)
    print_text("ARROWS : FLY HELI / AIM CANNON", 24, 126, 7)
    print_text("HOLD Z : CHARGE & LAUNCH!", 24, 140, 10)
    print_text("PRESS X: FLARE / AIR BRAKE", 24, 154, 12)
    print_text("JUMP INTO HELIS BEFORE FUEL=0!", 24, 168, 9)

    # 点滅プロンプト（高デューティ比＋明度差で撮り逃し防止）
    col = (@tick % 40) < 30 ? 10 : 7
    print_text("PRESS [Z] TO LAUNCH!", 128, 196, col, 8, 1.0, :center, 0)
  end
end

# -----------------------------------------------------------------------------
# GameScene
# -----------------------------------------------------------------------------
class GameScene
  attr_reader :px, :py, :vx, :vy, :hp, :max_hp, :score, :frame, :state
  attr_reader :survived_frames, :hit_count, :hijack_count, :wreck_kill_count
  attr_reader :air_star_count, :max_combo, :wave, :total_spawned, :dead

  def initialize(stage = $cfg[:stage])
    @wave = stage.to_i
    @wave = 1 if @wave < 1
    @hp = 3
    @max_hp = 3
    @score = 0
    @combo = 0
    @max_combo = 0
    @frame = 0
    @survived_frames = 0
    @hit_count = 0
    @hijack_count = 0
    @wreck_kill_count = 0
    @air_star_count = 0
    @total_spawned = 0
    @dead = false
    @game_over_timer = 0

    @fx = EffectSystem.new
    @bot = BotInput.new($cfg[:bot])

    # 味方キャノン・ボート
    @boat_x = 128.0
    @boat_vx = 0.0
    @boat_stay_timer = 0

    # プレイヤー初期状態: 最初のヘリに搭乗して開始（開幕から空を飛べる！）
    @state = :heli
    @px = 128.0
    @py = 132.0
    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @heli_kind = :green
    @fuel = MAX_FUEL_BASE
    @max_fuel = MAX_FUEL_BASE

    # 大砲チャージ関連
    @charging = false
    @charge_frames = 0
    @aim_angle = -0.9 # ラジアン（斜め右上デフォルト）
    @launch_x = 128.0
    @launch_y = 132.0
    @launch_fuel_ratio = 1.0
    @air_brake_used = false
    @air_brake_active = false
    @air_frames = 0
    @trail = []

    # 防御・回避関連
    @inv_timer = 45
    @flare_cd = 0
    @flare_timer = 0

    # エンティティ配列
    @helis = []
    @wrecks = []
    @bullets = []
    @stars = []
    @spawn_timer = 15
    @star_timer = 40
    @aa_timer = 115

    # 初期ヘリを2機配置して開幕の空白時間をゼロにする
    spawn_heli(true, 64.0, 1)
    spawn_heli(true, 108.0, -1)
    spawn_star

    music(:bgm_sky) if $cfg[:bot] == :none
  end

  def update
    @frame += 1
    @fx.update

    if @dead
      @game_over_timer += 1
      if @game_over_timer > 30 && (btnp(1) || btnp(:enter))
        sfx(:confirm)
        run GameScene.new($cfg[:stage])
      end
      return
    end

    @survived_frames += 1

    # ヒットストップ中はゲームロジックを停止
    if @fx.hitstop > 0
      return
    end

    @bot.update(self)

    @inv_timer -= 1 if @inv_timer > 0
    @flare_cd -= 1 if @flare_cd > 0
    @flare_timer -= 1 if @flare_timer > 0

    update_boat
    update_spawners
    update_player
    update_helis
    update_wrecks
    update_bullets
    update_stars

    # トレース記録（通常プレイ時は no-op）
    trace({
      wave: @wave,
      state: @state.to_s,
      px: @px.to_i,
      py: @py.to_i,
      hp: @hp,
      fuel: @fuel.to_i,
      score: @score,
      combo: @combo
    })
  end

  def update_boat
    if @state == :boat
      # ボート搭乗中は左右キーで移動
      if @bot.down?(:left)
        @boat_x -= 1.8
      elsif @bot.down?(:right)
        @boat_x += 1.8
      end
      @boat_x = 24.0 if @boat_x < 24.0
      @boat_x = 232.0 if @boat_x > 232.0
    else
      # 自律往復パトロール（落下時の受け皿）
      @boat_x += Math.cos(@frame * 0.018) * 1.1
      @boat_x = 32.0 if @boat_x < 32.0
      @boat_x = 224.0 if @boat_x > 224.0
    end
  end

  def update_spawners
    @spawn_timer -= 1
    max_helis = @wave >= 2 ? 4 : 3
    if @spawn_timer <= 0 && @helis.size < max_helis
      spawn_heli(false, nil, nil)
      interval = 72 - @wave * 4
      interval = 42 if interval < 42
      @spawn_timer = interval + rand(20)
    end

    # 空にヘリが1機もいなくなる空白時間を防ぐ
    if @helis.size < 2 && @spawn_timer > 18
      @spawn_timer = 18
    end

    @star_timer -= 1
    if @star_timer <= 0 && @stars.size < 3
      spawn_star
      @star_timer = 110 + rand(50)
    end

    # 海上からの狙い撃ち対空弾（放置・定位置対策 + Wave上昇で密度アップ）
    @aa_timer -= 1
    if @aa_timer <= 0
      fire_aa_bullet
      fire_aa_bullet if @wave >= 3 && rand(100) < 55
      base_aa = 105 - @wave * 11
      base_aa = 34 if base_aa < 34
      @aa_timer = base_aa + rand(20)
    end
  end

  def spawn_heli(initial = false, force_y = nil, force_dir = nil)
    dir = force_dir ? force_dir : (rand(2) == 0 ? 1 : -1)
    y = force_y ? force_y : (36.0 + rand(128))
    x = if initial
          dir == 1 ? (52.0 + rand(50)) : (154.0 + rand(50))
        else
          dir == 1 ? -18.0 : 274.0
        end

    # 種類決定（ウェーブが上がると高速黄・武装赤が増える）
    r = rand(100)
    red_chance = 12 + @wave * 7
    red_chance = 45 if red_chance > 45
    yel_chance = 24 + @wave * 4
    yel_chance = 38 if yel_chance > 38

    kind = if r < red_chance && !initial
             :red
           elsif r < red_chance + yel_chance
             :yellow
           else
             :green
           end

    base_spd = 0.85 + @wave * 0.14
    base_spd = 2.0 if base_spd > 2.0
    spd = if kind == :yellow
            base_spd * 1.45
          elsif kind == :red
            base_spd * 1.05
          else
            base_spd
          end

    @helis << {
      x: x,
      y: y,
      base_y: y,
      vx: dir * spd,
      dir: dir,
      kind: kind,
      phase: rand * 6.28,
      shoot_cd: 55 + rand(50)
    }
    @total_spawned += 1
  end

  def spawn_star
    @stars << {
      x: 36.0 + rand(184),
      y: 40.0 + rand(110),
      phase: rand * 6.28,
      life: 480
    }
  end

  def fire_aa_bullet
    sx = 24.0 + rand(208)
    sy = SEA_Y - 4.0
    dx = @px - sx
    dy = @py - sy
    dist = Math.sqrt(dx * dx + dy * dy)
    dist = 1.0 if dist < 1.0
    spd = 1.45 + @wave * 0.16
    spd = 2.75 if spd > 2.75
    @bullets << {
      x: sx,
      y: sy,
      vx: (dx / dist) * spd,
      vy: (dy / dist) * spd,
      from_aa: true,
      life: 220
    }
    @fx.spawn_burst(sx, sy, 4, [9, 10, 7], 0.4, 1.4, 10)
  end

  def update_player
    if @state == :heli
      update_player_heli
    elsif @state == :boat
      update_player_boat
    elsif @state == :cannonball
      update_player_cannonball
    end
  end

  def update_player_heli
    # 燃料消費（ウェーブが進むほど早い）
    drain = 1.0 + (@wave - 1) * 0.22
    drain = 2.4 if drain > 2.4
    @fuel -= drain

    # 残り燃料が少ないと煙
    if @fuel < @max_fuel * 0.28 && @frame % 5 == 0
      @fx.spawn_smoke(@px, @py, @frame % 10 < 5 ? 8 : 5)
    end

    # 燃料切れ → 機体爆発して緊急射出（1ダメージ）
    if @fuel <= 0
      @fuel = 0
      sfx(:explode)
      @fx.spawn_burst(@px, @py, 14, [8, 9, 10, 7], 1.0, 3.4, 22)
      @fx.trigger_shake(8, 3)
      @fx.add_popup("FUEL OUT!", @px, @py - 10, 8)
      damage_player(:fuel_out)
      return if @dead
      # 真下に放り出される
      @state = :cannonball
      @charging = false
      @charge_frames = 0
      @vx = @facing * 0.8
      @vy = -1.2
      @air_brake_used = false
      @air_brake_active = false
      @air_frames = 0
      return
    end

    # ボタン2: 緊急回避フレア
    if @bot.pressed?(2) && @flare_cd <= 0
      @flare_cd = 85
      @flare_timer = 18
      @inv_timer = 22 if @inv_timer < 22
      sfx(:dash)
      @fx.spawn_burst(@px, @py, 10, [7, 10, 12], 1.2, 3.0, 14)
      # 近くの敵弾をそらす
      @bullets.each do |b|
        dx = b[:x] - @px
        dy = b[:y] - @py
        if dx * dx + dy * dy < 44 * 44
          b[:vx] = -b[:vx] * 1.1
          b[:vy] = -b[:vy] * 1.1
        end
      end
    end

    # チャージ中は移動が遅くなり、方向キーで砲身エイム
    move_spd = @heli_kind == :yellow ? 2.15 : 1.7
    move_spd *= 0.45 if @charging
    move_spd *= 1.55 if @flare_timer > 0

    ix = 0.0
    iy = 0.0
    ix -= 1.0 if @bot.down?(:left)
    ix += 1.0 if @bot.down?(:right)
    iy -= 1.0 if @bot.down?(:up)
    iy += 1.0 if @bot.down?(:down)

    if @charging
      update_aim_from_input(ix, iy)
    end

    if ix != 0.0 || iy != 0.0
      len = Math.sqrt(ix * ix + iy * iy)
      @px += (ix / len) * move_spd
      @py += (iy / len) * move_spd
      @facing = ix < 0 ? -1 : 1 if ix != 0.0
    end

    # 画面内クランプ
    @px = 16.0 if @px < 16.0
    @px = 240.0 if @px > 240.0
    @py = 26.0 if @py < 26.0
    @py = 192.0 if @py > 192.0

    # ボタン1: 人間大砲チャージ＆発射
    if @bot.down?(1)
      unless @charging
        @charging = true
        @charge_frames = 0
        @aim_angle = @facing >= 0 ? -0.85 : -2.29
      end
      @charge_frames += 1
      if @charge_frames >= OVERHEAT_FRAMES
        # 過充電暴発（:hold 対策）
        sfx(:miss)
        @fx.spawn_burst(@px, @py, 10, [8, 9, 5], 0.8, 2.5, 16)
        @fx.add_popup("OVERHEAT!", @px, @py - 12, 8)
        @charging = false
        @charge_frames = 0
        launch_from_heli(1.6) # 失速発射
      end
    elsif @charging
      # 離した瞬間に発射！
      ratio = @charge_frames.to_f / CHARGE_MAX_FRAMES.to_f
      ratio = 1.0 if ratio > 1.0
      spd = MIN_LAUNCH_SPEED + (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED) * ratio
      @charging = false
      @charge_frames = 0
      launch_from_heli(spd)
    end
  end

  def update_player_boat
    @px = @boat_x
    @py = BOAT_Y
    @boat_stay_timer += 1

    # ボート放置対策: 一定時間以上居座ると警告→強制対空直撃
    if @boat_stay_timer >= 240
      @boat_stay_timer = 120
      fire_aa_bullet
      damage_player(:boat_camp)
      return if @dead
    end

    ix = 0.0
    iy = -1.0
    ix -= 1.0 if @bot.down?(:left)
    ix += 1.0 if @bot.down?(:right)
    iy = -1.0

    if @bot.down?(1)
      unless @charging
        @charging = true
        @charge_frames = 0
        @aim_angle = -1.57 # 真上デフォルト
      end
      # ボートからは上方向 (-2.65 .. -0.49) にエイム
      if ix < 0
        @aim_angle -= 0.055
      elsif ix > 0
        @aim_angle += 0.055
      end
      @aim_angle = -2.65 if @aim_angle < -2.65
      @aim_angle = -0.49 if @aim_angle > -0.49

      @charge_frames += 1
      if @charge_frames >= OVERHEAT_FRAMES
        sfx(:miss)
        @fx.add_popup("OVERHEAT!", @px, @py - 14, 8)
        @charging = false
        @charge_frames = 0
        launch_from_boat(2.0)
      end
    elsif @charging
      ratio = @charge_frames.to_f / CHARGE_MAX_FRAMES.to_f
      ratio = 1.0 if ratio > 1.0
      spd = MIN_LAUNCH_SPEED + (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED) * ratio
      @charging = false
      @charge_frames = 0
      launch_from_boat(spd)
    end
  end

  def update_aim_from_input(ix, iy)
    return if ix == 0.0 && iy == 0.0
    @aim_angle = Math.atan2(iy, ix)
  end

  def launch_from_heli(speed)
    # 乗り捨てた旧ヘリを慣性ミサイル（wreck）として残す
    @wrecks << {
      x: @px,
      y: @py,
      vx: @facing * 1.6 - Math.cos(@aim_angle) * 0.8,
      vy: 0.4 - Math.sin(@aim_angle) * 0.4,
      kind: @heli_kind,
      life: 75
    }

    @launch_x = @px
    @launch_y = @py
    @launch_fuel_ratio = @fuel / @max_fuel
    @vx = Math.cos(@aim_angle) * speed
    @vy = Math.sin(@aim_angle) * speed
    @state = :cannonball
    @air_brake_used = false
    @air_brake_active = false
    @air_frames = 0
    @trail = []

    sfx(:cannon)
    @fx.trigger_shake(4, 2)
    @fx.spawn_burst(@px, @py, 9, [7, 10, 9], 0.8, 2.8, 16)
    trace_event(:launch, { speed: (speed * 10).to_i, from: :heli })
  end

  def launch_from_boat(speed)
    @launch_x = @px
    @launch_y = @py
    @launch_fuel_ratio = 1.0
    @vx = Math.cos(@aim_angle) * speed
    @vy = Math.sin(@aim_angle) * speed
    @state = :cannonball
    @boat_stay_timer = 0
    @air_brake_used = false
    @air_brake_active = false
    @air_frames = 0
    @trail = []

    sfx(:cannon)
    @fx.trigger_shake(5, 2)
    @fx.spawn_burst(@px, @py - 6, 10, [7, 10, 9], 0.8, 3.0, 16)
    trace_event(:launch, { speed: (speed * 10).to_i, from: :boat })
  end

  def update_player_cannonball
    @air_frames += 1

    # わずかな空中ステア
    @vx -= 0.08 if @bot.down?(:left)
    @vx += 0.08 if @bot.down?(:right)

    # ボタン2: パラシュート・エアブレーキ（落下タイミング微調整）
    if @bot.down?(2) && !@air_brake_used && @vy > -0.5
      @air_brake_active = true
      @vy *= 0.82
      @vx *= 0.94
    elsif @air_brake_active && !@bot.down?(2)
      @air_brake_active = false
      @air_brake_used = true
    end

    @vy += @air_brake_active ? (GRAVITY * 0.35) : GRAVITY
    @px += @vx
    @py += @vy

    @trail << [@px.to_i, @py.to_i]
    @trail.shift if @trail.size > 9

    # 砲弾の煙トレイル
    if @frame % 2 == 0
      @fx.spawn_smoke(@px, @py, @air_brake_active ? 12 : 7)
    end

    # 左右端で軽く跳ね返る（画面外ロスト防止）
    if @px < 8.0
      @px = 8.0
      @vx = @vx.abs * 0.65
    elsif @px > 248.0
      @px = 248.0
      @vx = -@vx.abs * 0.65
    end
    if @py < 12.0
      @py = 12.0
      @vy = @vy.abs * 0.35
    end

    # ヘリへの乗り込み判定（発射直後4Fは自機巻き込み防止）
    if @air_frames >= 4
      hijacked_idx = nil
      @helis.each_with_index do |h, idx|
        dx = h[:x] - @px
        dy = h[:y] - @py
        d2 = dx * dx + dy * dy
        if d2 <= HIJACK_RADIUS * HIJACK_RADIUS
          hijacked_idx = idx
          break
        elsif d2 <= 32.0 * 32.0
          # コクピット付近の軽い吸い寄せ（手触りアシスト）
          d = Math.sqrt(d2)
          @vx += (dx / d) * 0.22
          @vy += (dy / d) * 0.22
        end
      end

      if hijacked_idx
        h = @helis.delete_at(hijacked_idx)
        complete_hijack(h)
        return
      end
    end

    # キャノン・ボートへの生還着地判定
    if @vy > 0 && @py >= BOAT_Y - 8.0 && @py <= SEA_Y
      if (@px - @boat_x).abs <= 22.0
        @state = :boat
        @px = @boat_x
        @py = BOAT_Y
        @vx = 0.0
        @vy = 0.0
        @combo = 0
        @boat_stay_timer = 0
        sfx(:reload)
        @fx.spawn_burst(@boat_x, BOAT_Y - 4, 8, [11, 7, 10], 0.6, 2.0, 14)
        @fx.add_popup("RELOAD!", @boat_x, BOAT_Y - 16, 11)
        trace_event(:cannon_catch, { x: @boat_x.to_i })
        return
      end
    end

    # 海面落下 → ライフ減少してボート復帰
    if @py >= SEA_Y
      sfx(:splash)
      @fx.spawn_burst(@px, SEA_Y, 14, [12, 7, 6], 0.8, 3.0, 20)
      @fx.add_popup("SPLASH!", @px, SEA_Y - 14, 12)
      @combo = 0
      damage_player(:sea_fall)
      return if @dead
      @state = :boat
      @px = @boat_x
      @py = BOAT_Y
      @vx = 0.0
      @vy = 0.0
      @boat_stay_timer = 0
    end
  end

  def complete_hijack(h)
    @state = :heli
    @px = h[:x]
    @py = h[:y]
    @vx = 0.0
    @vy = 0.0
    @facing = h[:dir]
    @heli_kind = h[:kind]
    @max_fuel = h[:kind] == :yellow ? 250.0 : MAX_FUEL_BASE
    @fuel = @max_fuel
    @inv_timer = 26

    @combo += 1
    @max_combo = @combo if @combo > @max_combo
    @hijack_count += 1

    # スコア計算（機体倍率 + LONG SHOT + CLUTCH）
    kind_mult = h[:kind] == :red ? 2.0 : (h[:kind] == :yellow ? 1.5 : 1.0)
    pts = (100 * @combo * kind_mult).to_i

    dx = @px - @launch_x
    dy = @py - @launch_y
    dist = Math.sqrt(dx * dx + dy * dy)
    bonus_label = "HIJACK x#{@combo}!"
    if dist >= 74.0
      pts += 150
      bonus_label = "LONG HIJACK!"
    elsif @launch_fuel_ratio <= 0.28
      pts += 100
      bonus_label = "CLUTCH HIJACK!"
    end
    @score += pts

    # 赤ヘリ奪取時は周囲64pxの敵弾を衝撃波で消去！
    if h[:kind] == :red
      kept_b = []
      cleared = 0
      @bullets.each do |b|
        bdx = b[:x] - @px
        bdy = b[:y] - @py
        if bdx * bdx + bdy * bdy <= 64.0 * 64.0
          cleared += 1
          @fx.spawn_burst(b[:x], b[:y], 4, [8, 10, 7], 0.5, 1.8, 10)
        else
          kept_b << b
        end
      end
      @bullets = kept_b
      if cleared > 0
        @score += cleared * 50
        @fx.add_popup("GUNSHIP CLEAR!", @px, @py - 22, 8)
      end
    end

    sfx(:hijack, -1, 1.0, 1.0 + (@combo > 6 ? 0.6 : @combo * 0.08))
    @fx.trigger_hitstop(4)
    @fx.trigger_shake(6, 3)
    @fx.trigger_flash(3, 10)
    @fx.spawn_ring(@px, @py, 32, 10)
    @fx.spawn_burst(@px, @py, 14, [10, 7, 11, 9], 1.0, 3.6, 20)
    @fx.add_popup("#{bonus_label} +#{pts}", @px, @py - 12, 10)

    trace_event(:hijack, { combo: @combo, kind: h[:kind].to_s, dist: dist.to_i, pts: pts })

    # 5回乗り込みごとにウェーブ上昇
    new_wave = 1 + (@hijack_count / 5)
    if new_wave > @wave
      @wave = new_wave
      sfx(:wave_up)
      @fx.add_popup("WAVE #{@wave}!", 128, 60, 11)
      trace_event(:wave_up, { wave: @wave })
    end
  end

  def update_helis
    kept = []
    @helis.each do |h|
      h[:x] += h[:vx]
      h[:phase] += 0.07
      h[:y] = h[:base_y] + Math.sin(h[:phase]) * 4.5

      # 武装赤ヘリはときどきプレイヤーを狙い撃つ
      if h[:kind] == :red
        h[:shoot_cd] -= 1
        if h[:shoot_cd] <= 0 && h[:x] > 16 && h[:x] < 240
          dx = @px - h[:x]
          dy = @py - h[:y]
          d = Math.sqrt(dx * dx + dy * dy)
          if d > 24.0
            spd = 1.65 + @wave * 0.14
            spd = 2.8 if spd > 2.8
            @bullets << {
              x: h[:x],
              y: h[:y] + 4.0,
              vx: (dx / d) * spd,
              vy: (dy / d) * spd,
              from_aa: false,
              life: 200
            }
          end
          h[:shoot_cd] = 85 - @wave * 4
          h[:shoot_cd] = 42 if h[:shoot_cd] < 42
        end
      end

      kept << h if h[:x] > -34.0 && h[:x] < 290.0
    end
    @helis = kept
  end

  def update_wrecks
    kept = []
    @wrecks.each do |w|
      w[:vy] += GRAVITY * 0.55
      w[:x] += w[:vx]
      w[:y] += w[:vy]
      w[:life] -= 1
      @fx.spawn_smoke(w[:x], w[:y], 5) if @frame % 3 == 0

      exploded = false

      # 敵弾を巻き込んで撃破
      kept_b = []
      @bullets.each do |b|
        dx = b[:x] - w[:x]
        dy = b[:y] - w[:y]
        if dx * dx + dy * dy < 20 * 20
          @wreck_kill_count += 1
          pts = 120 * (@combo > 0 ? @combo : 1)
          @score += pts
          @fx.spawn_burst(b[:x], b[:y], 8, [9, 10, 7], 0.8, 2.5, 14)
          @fx.add_popup("WRECK +#{pts}", w[:x], w[:y] - 10, 9)
          trace_event(:wreck_kill, { target: :bullet, pts: pts })
        else
          kept_b << b
        end
      end
      @bullets = kept_b

      # 武装赤ヘリに体当たり爆撃！
      kept_h = []
      @helis.each do |h|
        dx = h[:x] - w[:x]
        dy = h[:y] - w[:y]
        if !exploded && h[:kind] == :red && dx * dx + dy * dy < 22 * 22
          exploded = true
          @wreck_kill_count += 1
          pts = 250 * (@combo > 0 ? @combo : 1)
          @score += pts
          sfx(:explode)
          @fx.trigger_hitstop(3)
          @fx.trigger_shake(6, 3)
          @fx.spawn_burst(h[:x], h[:y], 16, [8, 9, 10, 7], 1.2, 3.6, 22)
          @fx.add_popup("BOOM +#{pts}!", h[:x], h[:y] - 12, 9)
          trace_event(:wreck_kill, { target: :red_heli, pts: pts })
        else
          kept_h << h
        end
      end
      @helis = kept_h

      if w[:y] >= SEA_Y
        exploded = true
        @fx.spawn_burst(w[:x], SEA_Y, 10, [12, 7, 9], 0.8, 2.6, 16)
      end

      kept << w if !exploded && w[:life] > 0 && w[:x] > -24 && w[:x] < 280
    end
    @wrecks = kept
  end

  def update_bullets
    kept = []
    @bullets.each do |b|
      b[:x] += b[:vx]
      b[:y] += b[:vy]
      b[:life] -= 1

      hit = false
      if @inv_timer <= 0
        dx = b[:x] - @px
        dy = b[:y] - @py
        hit_r = @state == :cannonball ? 7.0 : 10.0
        if dx * dx + dy * dy <= hit_r * hit_r
          hit = true
          damage_player(:bullet)
        end
      end

      kept << b if !hit && b[:life] > 0 && b[:x] > -8 && b[:x] < 264 && b[:y] > -8 && b[:y] < 248
    end
    @bullets = kept
  end

  def update_stars
    kept = []
    @stars.each do |s|
      s[:phase] += 0.1
      s[:life] -= 1
      dx = s[:x] - @px
      dy = s[:y] - @py
      # 空中大砲飛行中は大きめ判定で気持ちよく回収（ヘリ搭乗中も回収可だが砲弾中ボーナス大）
      r = @state == :cannonball ? 16.0 : 12.0
      if dx * dx + dy * dy <= r * r
        @air_star_count += 1
        mult = @state == :cannonball ? 2 : 1
        pts = 80 * mult * (@combo > 0 ? @combo : 1)
        @score += pts
        @fuel += 45.0 if @state == :heli
        @fuel = @max_fuel if @fuel > @max_fuel
        sfx(:star)
        @fx.spawn_burst(s[:x], s[:y], 8, [10, 7], 0.8, 2.4, 14)
        @fx.add_popup(mult == 2 ? "AIR STAR +#{pts}" : "+#{pts}", s[:x], s[:y] - 8, 10)
        trace_event(:air_star, { airborne: @state == :cannonball, pts: pts })
      elsif s[:life] > 0
        kept << s
      end
    end
    @stars = kept
  end

  def damage_player(reason)
    return if $cfg[:god]
    @hit_count += 1
    @hp -= 1
    @inv_timer = 55
    @combo = 0
    sfx(:hit)
    @fx.trigger_hitstop(4)
    @fx.trigger_shake(8, 4)
    @fx.trigger_flash(4, 8)
    trace_event(:hit, { reason: reason.to_s, hp: @hp })

    if @hp <= 0
      @hp = 0
      @dead = true
      stop_music
      sfx(:gameover)
      trace_event(:dead, { frame: @frame, score: @score, hijacks: @hijack_count })
    end
  end

  # --- 人間風ボット用ヘルパー ---
  def bot_plan_shot
    return nil if @helis.empty?
    # 燃料が60%以上残っていてヘリ搭乗中なら、まだ急いで撃たない（ただしチャンスがあれば撃つ）
    urgent = (@state == :boat) || (@fuel < @max_fuel * 0.52)
    return nil if !urgent && rand(100) < 55

    # 画面内の狙いやすいヘリを探索
    best = nil
    best_dist = 9999.0
    @helis.each do |h|
      next if h[:x] < 24 || h[:x] > 232
      dx = h[:x] - @px
      dy = h[:y] - @py
      dist = Math.sqrt(dx * dx + dy * dy)
      next if dist < 24.0 || dist > 155.0
      if dist < best_dist
        best_dist = dist
        best = h
      end
    end
    return nil unless best

    # 偏差先読み（おおよそ18F後の位置を狙う）
    t = (best_dist / 4.8)
    t = 10.0 if t < 10.0
    t = 28.0 if t > 28.0
    tx = best[:x] + best[:vx] * t
    ty = best[:y] - 0.5 * GRAVITY * t * t * 0.72
    dx = tx - @px
    dy = ty - @py

    if @state == :boat
      # ボートは上方向のみ
      dir = dx < -18 ? :left : (dx > 18 ? :right : :up)
      frames = (16 + (best_dist / 9.5).to_i)
      frames = 32 if frames > 32
      return { dir: dir, frames: frames }
    end

    dir = quantize_dir(dx, dy)
    req_spd = Math.sqrt(dx * dx + dy * dy) / t
    ratio = (req_spd - MIN_LAUNCH_SPEED) / (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED)
    ratio = 0.25 if ratio < 0.25
    ratio = 0.95 if ratio > 0.95
    frames = (ratio * CHARGE_MAX_FRAMES).to_i
    frames = 8 if frames < 8
    { dir: dir, frames: frames }
  end

  def quantize_dir(dx, dy)
    ang = Math.atan2(dy, dx)
    # 8方向へ量子化
    deg = ang * 57.2958
    if deg >= -22.5 && deg < 22.5
      :right
    elsif deg >= 22.5 && deg < 67.5
      :down_right
    elsif deg >= 67.5 && deg < 112.5
      :down
    elsif deg >= 112.5 && deg < 157.5
      :down_left
    elsif deg >= -67.5 && deg < -22.5
      :up_right
    elsif deg >= -112.5 && deg < -67.5
      :up
    elsif deg >= -157.5 && deg < -112.5
      :up_left
    else
      :left
    end
  end

  def bot_evade_dir
    # 最も近い弾から逃げる
    nearest = nil
    nd2 = 46.0 * 46.0
    @bullets.each do |b|
      dx = @px - b[:x]
      dy = @py - b[:y]
      d2 = dx * dx + dy * dy
      if d2 < nd2
        nd2 = d2
        nearest = b
      end
    end
    if nearest
      return (@px < nearest[:x]) ? :left : :right
    end
    # 中央寄りを維持
    return :right if @px < 64
    return :left if @px > 192
    return :down if @py < 70
    return :up if @py > 155
    :none
  end

  def bot_should_flare?
    return false if @flare_cd > 0
    @bullets.any? do |b|
      dx = b[:x] - @px
      dy = b[:y] - @py
      dx * dx + dy * dy < 26 * 26
    end
  end

  def bot_air_target_x
    # 最も近いヘリ、なければボート
    best = nil
    best_d = 9999.0
    @helis.each do |h|
      d = (h[:x] - @px).abs + (h[:y] - @py).abs
      if d < best_d
        best_d = d
        best = h
      end
    end
    return best[:x] if best && best_d < 90
    @boat_x
  end

  def bot_should_airbrake?
    return false if @air_brake_used || @vy < 0.8
    @helis.any? { |h| (h[:x] - @px).abs < 24 && (h[:y] - @py) > 0 && (h[:y] - @py) < 28 }
  end

  # --- 描画 ---
  def draw
    @fx.apply_camera
    draw_sky_and_sea
    draw_stars
    draw_wrecks
    draw_helis
    draw_boat
    draw_player
    draw_aim_preview
    draw_bullets
    @fx.draw_particles
    @fx.draw_popups
    @fx.draw_flash

    camera(0, 0)
    draw_hud
    draw_game_over if @dead
  end

  def draw_sky_and_sea
    # ウェーブに応じた空の色変化（青空 → 夕暮れ → 夜景 → 成層圏）
    theme = (@wave - 1) % 4
    if theme == 0
      cls(12)
      rectfill(0, 0, 256, 68, 1)
      rectfill(0, 148, 256, 82, 6, 0.22)
    elsif theme == 1
      cls(9)
      rectfill(0, 0, 256, 68, 2)
      rectfill(0, 68, 256, 56, 8, 0.55)
    elsif theme == 2
      cls(1)
      rectfill(0, 0, 256, 90, 0, 0.45)
    else
      cls(2)
      rectfill(0, 0, 256, 80, 0, 0.5)
      rectfill(0, 150, 256, 80, 1, 0.5)
    end

    # 遠景の雲（パララックス）
    i = 0
    while i < 5
      cx = ((i * 64 + @frame * (0.25 + (i % 2) * 0.2)) % 300) - 22
      cy = 34 + (i % 3) * 44
      cloud_col = theme == 2 ? 13 : (theme == 1 ? 15 : 7)
      ovalfill(cx.to_i, cy, 16, 5, cloud_col, 0.45)
      i += 1
    end

    # 海面と波
    rectfill(0, 228, 256, 28, 1)
    rectfill(0, 228, 256, 3, 12)
    wx = (@frame % 16)
    x = -16 + wx
    while x < 260
      line(x, 236, x + 8, 236, 12, 1, 0.5)
      line(x + 6, 244, x + 12, 244, 6, 1, 0.35)
      x += 20
    end
  end

  def draw_stars
    @stars.each do |s|
      bob = (Math.sin(s[:phase]) * 2.5).to_i
      spr(:star, s[:x].to_i - 4, s[:y].to_i - 4 + bob)
    end
  end

  def draw_wrecks
    @wrecks.each do |w|
      sym = heli_sprite_for(w[:kind])
      spr_ext(sym, w[:x].to_i - 12, w[:y].to_i - 8, (@frame * 14) % 360, 1.0, 1.0, false, false, nil, 0.85)
    end
  end

  def draw_helis
    @helis.each do |h|
      sym = heli_sprite_for(h[:kind])
      flip = h[:dir] < 0
      hx = h[:x].to_i
      hy = h[:y].to_i
      spr(sym, hx - 12, hy - 8, flip)
      # ローター回転表現
      rw = (@frame % 4 < 2) ? 13 : 5
      line(hx - rw, hy - 9, hx + rw, hy - 9, 7)
      # 乗り込み可能リング（大砲飛行中はターゲットをわかりやすく強調）
      if @state == :cannonball
        ring_col = h[:kind] == :red ? 8 : (h[:kind] == :yellow ? 10 : 11)
        circ(hx, hy, 14 + (@frame % 6) / 2, ring_col, 0.7)
      end
    end
  end

  def draw_boat
    bx = @boat_x.to_i
    by = BOAT_Y.to_i
    spr(:boat, bx - 16, by - 6)
    # 砲身
    ang = @state == :boat ? @aim_angle : -1.57
    tx = bx + (Math.cos(ang) * 12).to_i
    ty = by - 4 + (Math.sin(ang) * 12).to_i
    line(bx, by - 4, tx, ty, 5, 4)
    line(bx, by - 4, tx, ty, 6, 2)
    # 砲弾落下中のリロード誘導ガイド
    if @state == :cannonball && @vy > 0.2
      gcol = (@frame % 12) < 8 ? 11 : 7
      rect(bx - 18, by - 14, 36, 4, gcol, 1, 0.7)
    end
  end

  def draw_player
    # 無敵点滅
    return if @inv_timer > 0 && (@inv_timer / 3) % 2 == 0 && @state != :boat

    px = @px.to_i
    py = @py.to_i

    if @state == :heli
      sym = heli_sprite_for(@heli_kind)
      spr(sym, px - 12, py - 8, @facing < 0)
      # ローター
      rw = (@frame % 4 < 2) ? 14 : 6
      line(px - rw, py - 9, px + rw, py - 9, 10)
      # 自機マーカー＆燃料ミニバー
      circ(px, py, 14, 10, 0.55) if @flare_timer > 0
      # 人間大砲バレル（ヘリ側面）
      if @charging
        tx = px + (Math.cos(@aim_angle) * 12).to_i
        ty = py + (Math.sin(@aim_angle) * 12).to_i
        bar_col = @charge_frames > CHARGE_MAX_FRAMES ? 8 : 10
        line(px, py, tx, ty, 0, 5)
        line(px, py, tx, ty, bar_col, 3)
      end
      # 機体下の燃料ゲージ
      fw = ((@fuel / @max_fuel) * 20).to_i
      fw = 0 if fw < 0
      fcol = @fuel < @max_fuel * 0.28 ? ((@frame % 8 < 4) ? 8 : 9) : 11
      rectfill(px - 10, py + 11, 20, 3, 0)
      rectfill(px - 10, py + 11, fw, 3, fcol) if fw > 0
    elsif @state == :cannonball
      # 大砲飛行の軌跡リボン
      if @trail.size >= 2
        polyline(@trail, 10, 3, 0.55)
        polyline(@trail, 7, 1, 0.85)
      end
      # パラシュート（エアブレーキ中）
      if @air_brake_active
        ovalfill(px, py - 9, 8, 4, 7)
        line(px - 6, py - 7, px, py - 2, 6)
        line(px + 6, py - 7, px, py - 2, 6)
      end
      ang = Math.atan2(@vy, @vx) * 57.2958
      spr_ext(:pilot_ball, px - 6, py - 6, ang, 1.0, 1.0)
    elsif @state == :boat
      # ボート砲口から顔を出すパイロット
      spr(:pilot_ball, px - 6, py - 14)
    end
  end

  def draw_aim_preview
    return unless @charging
    ratio = @charge_frames.to_f / CHARGE_MAX_FRAMES.to_f
    ratio = 1.0 if ratio > 1.0
    spd = MIN_LAUNCH_SPEED + (MAX_LAUNCH_SPEED - MIN_LAUNCH_SPEED) * ratio
    vx = Math.cos(@aim_angle) * spd
    vy = Math.sin(@aim_angle) * spd
    col = @charge_frames > CHARGE_MAX_FRAMES ? ((@frame % 6 < 3) ? 8 : 7) : 10

    # 放物線プレビュー（8点）
    step = 1
    while step <= 8
      t = step * 3.0
      dx = @px + vx * t
      dy = @py + vy * t + 0.5 * GRAVITY * t * t
      circfill(dx.to_i, dy.to_i, step <= 4 ? 2 : 1, col, 0.85)
      step += 1
    end

    # チャージゲージ
    gw = ((@charge_frames.to_f / CHARGE_MAX_FRAMES.to_f) * 24).to_i
    gw = 24 if gw > 24
    rectfill(@px.to_i - 12, @py.to_i - 18, 24, 3, 0)
    rectfill(@px.to_i - 12, @py.to_i - 18, gw, 3, col)
  end

  def draw_bullets
    @bullets.each do |b|
      spr(:bullet, b[:x].to_i - 4, b[:y].to_i - 4)
    end
  end

  def draw_hud
    rectfill(0, 0, 256, 16, 0, 0.72)
    # SCORE
    print_text(sprintf("SC:%06d", @score), 4, 4, 7)
    # WAVE & COMBO
    print_text("W#{@wave}", 76, 4, 12)
    if @combo > 1
      print_text("x#{@combo}", 96, 4, 10)
    end
    # ライフ（ハート）
    i = 0
    while i < @max_hp
      hx = 212 + i * 12
      if i < @hp
        spr(:heart, hx, 4)
      else
        rectfill(hx + 2, 6, 4, 4, 5)
      end
      i += 1
    end
    # フレア準備アイコン
    if @state == :heli
      fl_txt = @flare_cd <= 0 ? "FLARE:OK" : "FLARE:.."
      fl_col = @flare_cd <= 0 ? 11 : 5
      print_text(fl_txt, 144, 4, fl_col)
    elsif @state == :cannonball
      ab_txt = @air_brake_used ? "CHUTE:--" : "CHUTE:OK"
      print_text(ab_txt, 144, 4, @air_brake_used ? 5 : 12)
    else
      print_text("AIM & Z!", 144, 4, 10)
    end
  end

  def draw_game_over
    rectfill(32, 74, 192, 108, 0, 0.85)
    rect(32, 74, 192, 108, 8, 2)
    print_text("GAME OVER", 128, 86, 8, 16, 1.0, :center, 0)
    print_text("SCORE  : #{@score}", 128, 112, 7, 8, 1.0, :center)
    print_text("HIJACKS: #{@hijack_count}  MAX x#{@max_combo}", 128, 126, 10, 8, 1.0, :center)
    print_text("WAVE   : #{@wave}", 128, 140, 12, 8, 1.0, :center)
    col = (@game_over_timer % 40) < 30 ? 10 : 7
    print_text("PRESS [Z] TO RETRY", 128, 160, col, 8, 1.0, :center)
  end

  def heli_sprite_for(kind)
    return :heli_red if kind == :red
    return :heli_yellow if kind == :yellow
    :heli_green
  end
end

# -----------------------------------------------------------------------------
# 不変条件検証 (uk_verify_once / uk_verify / check_balance)
# -----------------------------------------------------------------------------
def uk_verify_once(scene)
  # 1. 物理到達性証明: ボート(y=218)から最大チャージ真上撃ちで最高高度レーン(y=48)へ届く
  max_rise = (MAX_LAUNCH_SPEED * MAX_LAUNCH_SPEED) / (2.0 * GRAVITY)
  apex_y = BOAT_Y - max_rise
  raise "Max cannon launch cannot reach top heli lane (apex_y=#{apex_y})" if apex_y > 40.0

  # 2. 連打対策の物理証明: 最小チャージ(初速2.6)ではボートから中高度ヘリ(y=120)へ届かない
  min_rise = (MIN_LAUNCH_SPEED * MIN_LAUNCH_SPEED) / (2.0 * GRAVITY)
  min_apex_y = BOAT_Y - min_rise
  raise "Min cannon launch reaches too high (min_apex_y=#{min_apex_y})" if min_apex_y < 140.0

  # 3. 必須スプライト解決チェック
  [:heli_green, :heli_yellow, :heli_red, :boat, :pilot_ball, :bullet, :star, :heart].each do |sym|
    raise "Missing sprite #{sym}" if spr_id(sym).nil?
  end

  true
end

def uk_verify(scene)
  if scene.is_a?(GameScene)
    raise "Invalid HP: #{scene.hp}" if scene.hp < 0 || scene.hp > scene.max_hp
    raise "Invalid score: #{scene.score}" if scene.score < 0
    raise "Player out of bounds: (#{scene.px}, #{scene.py})" if scene.px < -32 || scene.px > 288 || scene.py < -32 || scene.py > 288
  end
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  return false if scene.total_spawned == 0 && scene.frame > 60
  {
    score: scene.score,
    survived_frames: scene.survived_frames,
    hijacks: scene.hijack_count,
    wreck_kills: scene.wreck_kill_count,
    air_stars: scene.air_star_count,
    hits: scene.hit_count,
    max_combo: scene.max_combo,
    wave: scene.wave,
    dead: scene.dead ? 1 : 0
  }
end

# 初回シーン起動
run($cfg[:scene] == :play ? GameScene.new($cfg[:stage]) : TitleScene.new)

__END__

# === SPRITES (Standard PICO-8 Palette 0) ===

@SPRITE :heli_green 24x16
...........00...........
..........0660..........
.........00BB0000.......
..00....0BBBB7CCC0......
.0B30..0BBBBB77CCC0.....
0B3B0000BBBBBB7CCCC0....
.0000000BBBBBBBBBBB0....
....00003333BBBBBB30....
........00033333300.....
..........00....00......
........000000000000....
.......06666666666660...
........000000000000....
........................
........................
........................

@SPRITE :heli_yellow 24x16
...........00...........
..........0660..........
.........00AA0000.......
..00....0AAAA7CCC0......
.0A90..0AAAAA77CCC0.....
0A9A0000AAAAAA7CCCC0....
.0000000AAAAAAAAAAA0....
....00009999AAAAAA90....
........00099999900.....
..........00....00......
........000000000000....
.......06666666666660...
........000000000000....
........................
........................
........................

@SPRITE :heli_red 24x16
...........00...........
..........0660..........
.........00880000.......
..00....088887AAA0......
.0820..08888877AAA0.....
082800008888887AAAA0....
.0000000888888888880....
....0000222288888820....
........00022222200.....
..........00....00......
........000000000000....
.......05555555555550...
........000000000000....
........................
........................
........................

@SPRITE :boat 32x12
...........0000000000...........
..........066777776660..........
.........0666CCCCC66660.........
.000000000555555555555000000000.
08888888888888888888888888888880
08877777777777777777777777777880
.088888888888888888888888888880.
..0222222222222222222222222220..
...00000000000000000000000000...
................................
................................
................................

@SPRITE :pilot_ball 12x12
...000000...
..08877880..
.0887FF7880.
088FFFFFF880
088F0FF0F880
088FFFFFF880
000CCCCCC000
.00CCAA0C00.
..0CCCCCC0..
...000000...
............
............

@SPRITE :bullet 8x8
..0000..
.087780.
08777780
08899880
089AA980
.089980.
..0000..
........

@SPRITE :star 8x8
...00...
..0AA0..
00A77A00
0AA77AA0
.0AAAA0.
.0A99A0.
0A0..0A0
00....00

@SPRITE :heart 8x8
.00..00.
08800880
08788880
08888880
.088880.
..0880..
...00...
........

# === SFX ===

@SFX :cannon
wave:noise freq:220->60 dur:0.16 env:punch vol:0.85

@SFX :hijack
wave:square freq:330->660->990 dur:0.16 env:arp vol:0.75

@SFX :reload
wave:triangle freq:260->520 dur:0.12 env:decay vol:0.7

@SFX :star
wave:pulse freq:780->1170 dur:0.10 env:decay vol:0.65

@SFX :wave_up
wave:square freq:440->554->659->880 dur:0.28 env:arp vol:0.75

@SFX :hit
wave:noise freq:180->50 dur:0.18 env:drop vol:0.85

@SFX :explode
wave:noise freq:140->35 dur:0.28 env:decay vol:0.9

@SFX :splash
wave:noise freq:500->120 dur:0.22 env:decay vol:0.7

@SFX :dash
wave:pulse12 freq:600->1200 dur:0.09 env:decay vol:0.6

@SFX :miss
wave:saw freq:240->120 dur:0.16 env:drop vol:0.7

@SFX :confirm
wave:square freq:523->784 dur:0.12 env:decay vol:0.7

@SFX :gameover
wave:saw freq:330->220->146 dur:0.45 env:drop vol:0.8

# === MUSIC ===

@MUSIC :bgm_sky
ch0 wave=pulse12 vol=4 T138 L8 O5 e8 g8 > c8 < g8 a8 > c8 < g4 f8 a8 g8 e8 d4 r4 e8 g8 > c8 d8 e8 c8 < a4 g8 a8 b8 > d8 c4 r4
ch1 wave=square  vol=3 T138 L8 O4 c4 e4 f4 e4 d4 c4 < b4 > r4 c4 e4 f4 f4 d4 g4 e4 r4
ch2 wave=triangle vol=5 T138 L4 O3 c g f c d e g g c g f a g g c r
ch3 wave=noise   vol=2 T138 L8 O4 c r c r c r c r c r c r c r c r c r c r c r c r c r c r c r c r
