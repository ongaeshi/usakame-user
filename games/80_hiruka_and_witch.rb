# ==============================================================================
# 80. 魔女とヒルカの旅 (HIRUKA & THE WITCH)
# ------------------------------------------------------------------------------
# 剣を拾って旅立ち、ダイヤで剣を鍛え、魔女シルクの力を借りて巨大フタビーの
# 「頭の二葉」弱点をジャンプ斬りで撃破する横スクロール・バディヘルプアクション
# 320x240 / 全3ステージ / 1ファイル完結 / クラスベースシーン構成
# 4ch道中＆ボスBGM / タップ [PLAY]・[AUTO DEMO] / uk browser --pad 対応
#
# 【操作方法】
#   ← / →           : ヒルカの移動（お店では ↑/↓ で選択）
#   Z (ボタン1)     : 剣攻撃（お店では購入・決定）
#   X (ボタン2)     : ジャンプ（お店では出る）
#   Z + X 同時長押し: 魔女シルクを呼ぶ（ピンチ時回復／戦闘時レーザー／非ピンチ時ヒント）
#   マウス / タップ : タイトル画面 [PLAY] / [AUTO DEMO]、デモ中の隅タップで復帰
# ==============================================================================

config(
  width: 320,
  height: 240,
  scale: 2.0,
  title: "80. 魔女とヒルカの旅",
  save_id: "hiruka_and_witch_80",
  save_salt: "uk_80_hiruka"
)

# --- Shallow Config & Balance Table (Hot-Reload Friendly) ---
$cfg = {
  w: 320,
  h: 240,
  scene: arg(:scene, :title),     # :title | :play
  stage: arg(:stage, 1),          # 1..3
  phase: arg(:phase, :start),     # :start | :sword | :shop | :silk_tut | :boss
  bot: arg(:bot, :none),          # :none | :idle | :mash | :human
  god: arg(:god, false),

  # Physics & Player
  ground_y: 196,
  move_speed: 2.50,
  air_speed: 2.30,
  chant_speed: 0.40,
  jump_vy: -7.2,
  gravity: 0.30,
  coyote_max: 6,
  jump_buf_max: 7,
  slash_buf_max: 6,
  slash_dur: 13,
  slash_cd: 18,
  max_hp: 100,
  inv_frames: 54,

  # Sword Tiers (Lv1..Lv4)
  # [damage, reach_x, reach_y, cost_to_next, name]
  sword_lv1_dmg: 6,   sword_lv1_reach: 26, sword_lv1_cost: 0,
  sword_lv2_dmg: 12,  sword_lv2_reach: 31, sword_lv2_cost: 5,
  sword_lv3_dmg: 18,  sword_lv3_reach: 36, sword_lv3_cost: 8,
  sword_lv4_dmg: 25,  sword_lv4_reach: 40, sword_lv4_cost: 12,

  # Weakpoint vs Body damage
  boss_body_dmg: 1,               # Armored penguin body resists ground mashing
  boss_weak_mult: 1.5,            # Two-leaf head weakpoint multiplier

  # Silk System (Buddy Help)
  silk_cast_frames: 100,          # ~1.67s hold (configurable up to 300F = 5.0s)
  silk_hold_grace: 6,             # Short grace frames when both 1+2 held on ground
  silk_max_charges: 3,
  silk_pinch_hp_ratio: 0.52,      # <= 52% HP triggers heal priority
  silk_heal_amount: 65,
  silk_laser_dmg: 40,
  silk_shop_refill_cost: 3,
  silk_shop_heal_cost: 2,

  # Tutorial Silk
  silk_tut_hp: 22,
  silk_tut_shot_cd: 72,

  # Enemies & Bosses
  slime_hp: 10,
  slime_dmg: 10,
  small_futabi_hp: 15,
  small_futabi_dmg: 10,
  small_futabi_beam_dmg: 11,
  boss_contact_dmg: 13,
  boss_beam_dmg: 14,
  boss_wave_dmg: 12,

  # Human-like Bot parameters
  bot_react_min: 10,
  bot_react_max: 17,
  bot_cadence_min: 6,
  bot_cadence_max: 11,
  bot_miss_rate: 15
}

$sword_names = [
  "",
  "木の剣",
  "鉄の剣",
  "輝きの剣",
  "聖光の剣"
]

$sword_colors = [7, 4, 6, 10, 12]

# Stage Definitions (All 3 Stages)
# Coordinates are world pixels. Ground is at $cfg[:ground_y] (196).
$stages = [
  {
    id: 1,
    name: "STAGE 1: はじまりの森",
    bg: :forest,
    bg_tint: nil,
    bg_dim: 0.35,
    ground_col: 3,
    earth_col: 4,
    width: 1240,
    sword_x: 106,
    shop_x: 340,
    silk_tut_x: 560,
    boss_arena_x: 920,
    boss_spawn_x: 1150,
    boss_name: "巨大フタビー",
    boss_hp: 75,
    boss_speed: 1.00,
    boss_beam_cd: 110,
    boss_hop_cd: 160,
    boss_pal: 3,
    platforms: [
      { x: 185, y: 152, w: 64 },
      { x: 265, y: 136, w: 48 },
      { x: 430, y: 148, w: 64 },
      { x: 700, y: 150, w: 64 },
      { x: 800, y: 134, w: 64 },
      { x: 985, y: 148, w: 48 }
    ],
    diamonds: [
      [155, 178], [200, 134], [224, 134], [280, 118], [312, 178],
      [410, 178], [450, 130], [474, 130], [650, 178], [720, 132],
      [820, 116], [844, 116], [885, 178]
    ],
    enemies: [
      { kind: :slime, x: 215 },
      { kind: :slime, x: 295 },
      { kind: :slime, x: 460 },
      { kind: :futabi, x: 725 },
      { kind: :slime, x: 790 },
      { kind: :futabi, x: 865 }
    ]
  },
  {
    id: 2,
    name: "STAGE 2: 夕暮れの渓谷",
    bg: :mountain,
    bg_tint: "#FFB080",
    bg_dim: 0.38,
    ground_col: 9,
    earth_col: 4,
    width: 1120,
    sword_x: nil,
    shop_x: 360,
    silk_tut_x: nil,
    boss_arena_x: 800,
    boss_spawn_x: 1030,
    boss_name: "夕陽の巨大フタビー",
    boss_hp: 105,
    boss_speed: 1.22,
    boss_beam_cd: 94,
    boss_hop_cd: 138,
    boss_pal: 3,
    platforms: [
      { x: 130, y: 150, w: 64 },
      { x: 235, y: 132, w: 64 },
      { x: 460, y: 148, w: 64 },
      { x: 580, y: 132, w: 64 },
      { x: 690, y: 148, w: 64 },
      { x: 865, y: 146, w: 48 }
    ],
    diamonds: [
      [100, 178], [150, 132], [174, 132], [255, 114], [279, 114],
      [325, 178], [480, 130], [504, 130], [600, 114], [624, 114],
      [710, 130], [755, 178]
    ],
    enemies: [
      { kind: :slime, x: 175 },
      { kind: :futabi, x: 275 },
      { kind: :slime, x: 485 },
      { kind: :futabi, x: 605 },
      { kind: :futabi, x: 735 }
    ]
  },
  {
    id: 3,
    name: "STAGE 3: 星降る遺跡",
    bg: :sky,
    bg_tint: "#7888E0",
    bg_dim: 0.45,
    ground_col: 13,
    earth_col: 1,
    width: 1140,
    sword_x: nil,
    shop_x: 370,
    silk_tut_x: nil,
    boss_arena_x: 820,
    boss_spawn_x: 1050,
    boss_name: "星詠みの巨大フタビー",
    boss_hp: 135,
    boss_speed: 1.38,
    boss_beam_cd: 82,
    boss_hop_cd: 124,
    boss_pal: 3,
    platforms: [
      { x: 130, y: 150, w: 64 },
      { x: 235, y: 130, w: 64 },
      { x: 470, y: 146, w: 64 },
      { x: 590, y: 130, w: 64 },
      { x: 705, y: 146, w: 64 },
      { x: 885, y: 146, w: 48 }
    ],
    diamonds: [
      [100, 178], [150, 132], [174, 132], [255, 112], [279, 112],
      [330, 178], [490, 128], [514, 128], [610, 112], [634, 112],
      [725, 128], [775, 178]
    ],
    enemies: [
      { kind: :futabi, x: 195 },
      { kind: :slime, x: 295 },
      { kind: :futabi, x: 505 },
      { kind: :slime, x: 605 },
      { kind: :futabi, x: 745 }
    ]
  }
]

def sword_dmg_for(lv)
  return $cfg[:sword_lv1_dmg] if lv <= 1
  return $cfg[:sword_lv2_dmg] if lv == 2
  return $cfg[:sword_lv3_dmg] if lv == 3
  $cfg[:sword_lv4_dmg]
end

def sword_reach_for(lv)
  return $cfg[:sword_lv1_reach] if lv <= 1
  return $cfg[:sword_lv2_reach] if lv == 2
  return $cfg[:sword_lv3_reach] if lv == 3
  $cfg[:sword_lv4_reach]
end

def sword_next_cost(lv)
  return $cfg[:sword_lv2_cost] if lv == 1
  return $cfg[:sword_lv3_cost] if lv == 2
  return $cfg[:sword_lv4_cost] if lv == 3
  nil
end

# Physics helper: max height Hiruka's jump-slash can reach (used by uk_verify_once)
def hiruka_max_jump_rise
  vy = $cfg[:jump_vy].to_f
  g  = $cfg[:gravity].to_f
  (vy * vy) / (2.0 * g)
end

def fmt_time(frames)
  total_ds = ((frames * 10) / 60).to_i
  ds = total_ds % 10
  total_s = total_ds / 10
  sec = total_s % 60
  min = total_s / 60
  sprintf("%02d:%02d.%d", min, sec, ds)
end

# ==============================================================================
# EffectSystem: Hitstop, Screen Shake, Flash, Particles, Popups
# ==============================================================================
class EffectSystem
  attr_reader :hitstop, :shake_t

  def initialize
    @hitstop = 0
    @shake_t = 0
    @shake_amt = 0
    @flash_t = 0
    @flash_col = 7
    @particles = []
    @popups = []
    @slashes = []
  end

  def add_hitstop(f)
    @hitstop = f if f > @hitstop
  end

  def add_shake(f, amt)
    @shake_t = f if f > @shake_t
    @shake_amt = amt if amt > @shake_amt
  end

  def add_flash(f, col = 7)
    @flash_t = f
    @flash_col = col
  end

  def spawn_burst(x, y, col, count = 8, spd = 2.4, life = 18)
    count.times do
      ang = rand * Math::PI * 2.0
      v = (0.35 + rand * 0.85) * spd
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * v, vy: sin(ang) * v - 0.5,
        col: col, life: life + rand(8), max_life: life + 8,
        sz: (rand(3) == 0 ? 2 : 1)
      }
    end
  end

  def spawn_spark(x, y, col = 6, count = 5)
    count.times do
      ang = rand * Math::PI * 2.0
      v = 1.2 + rand * 1.8
      @particles << {
        x: x.to_f, y: y.to_f,
        vx: cos(ang) * v, vy: sin(ang) * v - 0.8,
        col: col, life: 10 + rand(6), max_life: 16, sz: 1
      }
    end
  end

  def add_slash_arc(x, y, dir, reach, col)
    @slashes << { x: x.to_f, y: y.to_f, dir: dir, reach: reach, col: col, life: 8, max_life: 8 }
  end

  def add_popup(x, y, text, col = 7)
    @popups << { x: x.to_f, y: y.to_f, text: text, col: col, life: 42 }
  end

  def update
    @hitstop -= 1 if @hitstop > 0
    if @shake_t > 0
      @shake_t -= 1
      @shake_amt = 0 if @shake_t == 0
    end
    @flash_t -= 1 if @flash_t > 0

    @particles.each do |p|
      p[:x] += p[:vx]
      p[:y] += p[:vy]
      p[:vy] += 0.09
      p[:life] -= 1
    end
    @particles.reject! { |p| p[:life] <= 0 }

    @slashes.each { |s| s[:life] -= 1 }
    @slashes.reject! { |s| s[:life] <= 0 }

    @popups.each do |pop|
      pop[:y] -= 0.45
      pop[:life] -= 1
    end
    @popups.reject! { |pop| pop[:life] <= 0 }
  end

  def shake_offset
    return [0, 0] if @shake_t <= 0 || @shake_amt <= 0
    a = @shake_amt
    [rand(-a..a), rand(-a..a)]
  end

  def draw_world(cam_x = 0.0)
    @slashes.each do |s|
      t = s[:life].to_f / s[:max_life].to_f
      r = s[:reach].to_f
      pts = []
      6.times do |i|
        ang = -1.1 + (2.2 * i / 5.0)
        ax = s[:x] + cos(ang) * r * s[:dir]
        ay = s[:y] + sin(ang) * (r * 0.72)
        pts << [ax, ay]
      end
      blend(:add)
      polyline(pts, s[:col], 4, t * 0.75)
      polyline(pts, 7, 2, t * 0.95)
      blend(:normal)
    end

    @particles.each do |p|
      a = p[:life].to_f / p[:max_life].to_f
      a = 1.0 if a > 1.0
      if p[:sz] > 1
        rectfill(p[:x] - 1, p[:y] - 1, 2, 2, p[:col], a)
      else
        pset(p[:x], p[:y], p[:col], a)
      end
    end

    @popups.each do |pop|
      next if pop[:x] < cam_x + 28 || pop[:x] > cam_x + 292
      a = pop[:life] < 12 ? (pop[:life] / 12.0) : 1.0
      print_text(pop[:text], pop[:x].to_i, pop[:y].to_i, pop[:col], 8, a, :center, 0)
    end
  end

  def draw_screen_flash
    if @flash_t > 0
      blend(:add)
      rectfill(0, 0, $cfg[:w], $cfg[:h], @flash_col, 0.25)
      blend(:normal)
    end
  end
end

# ==============================================================================
# BotInput: :none (Human) / :idle / :mash / :human (Human-like with delay/miss)
# ==============================================================================
class BotInput
  attr_reader :mode

  def initialize(mode)
    @mode = mode
    @cur = {}
    @prev = {}
    @timer = 0
    @chant_lock = 0
    @shop_cd = 0
    @hint_tested = false
  end

  def set_btn(k, v)
    @cur[k] = v
  end

  def down?(k)
    return btn(k) if @mode == :none
    @cur[k] ? true : false
  end

  def pressed?(k)
    return btnp(k) if @mode == :none
    (@cur[k] ? true : false) && !(@prev[k] ? true : false)
  end

  def update(scene)
    return if @mode == :none
    @prev = {}
    @cur.each { |k, v| @prev[k] = v }
    @cur = {}

    if @mode == :idle
      return
    end

    if @mode == :mash
      # Mindless walk right + mash sword button 1 on ground (no jump-slash, no shop, no silk)
      set_btn(:right, true) if (scene.frame % 90) < 75
      set_btn(:left, true) if (scene.frame % 90) >= 75
      set_btn(1, (scene.frame % 4) < 2)
      return
    end

    # :human bot with realistic reaction cadence & miss rate
    @shop_cd -= 1 if @shop_cd > 0
    if scene.in_shop
      update_human_shop(scene)
      return
    end

    # Continue active Silk chant if locked
    if @chant_lock > 0
      @chant_lock -= 1
      if scene.grounded
        set_btn(1, true)
        set_btn(2, true)
      else
        @chant_lock = 0
      end
      return
    end

    # Mid-air jump-slash trigger during Giant Futabi fight (natural human reflex near jump apex)
    if scene.boss_active && !scene.boss_transforming && !scene.grounded && scene.py < ($cfg[:ground_y] - 34)
      leaf_x = scene.boss_x + 24
      reach = sword_reach_for(scene.sword_lv)
      if (leaf_x - scene.px).abs <= reach + 18 && @air_slashed_this_jump != true
        @air_slashed_this_jump = true
        set_btn(leaf_x >= scene.px ? :right : :left, true)
        set_btn(1, true)
        return
      end
    end
    @air_slashed_this_jump = false if scene.grounded

    @timer -= 1
    if @timer <= 0
      @timer = $cfg[:bot_cadence_min] + rand($cfg[:bot_cadence_max] - $cfg[:bot_cadence_min] + 1)
      decide_human(scene)
    else
      # Maintain previous directional & jump intent smoothly between decisions
      set_btn(:right, @last_dir == :right)
      set_btn(:left, @last_dir == :left)
      set_btn(2, @hold_jump) if @hold_jump
      if @want_slash
        set_btn(1, true)
        @want_slash = false
      end
      if @want_up
        set_btn(:up, true)
        @want_up = false
      end
    end
  end

  def update_human_shop(scene)
    # Buy sword upgrade if affordable, else refill silk/heal if needed, else exit
    next_cost = sword_next_cost(scene.sword_lv)
    if next_cost && scene.diamonds >= next_cost
      if scene.shop_cursor == 0
        set_btn(1, (scene.frame % 8) == 0)
      else
        set_btn(:up, (scene.frame % 6) == 0)
      end
    elsif scene.hp < 70 && scene.diamonds >= $cfg[:silk_shop_heal_cost]
      if scene.shop_cursor == 1
        set_btn(1, (scene.frame % 8) == 0)
      elsif scene.shop_cursor < 1
        set_btn(:down, (scene.frame % 6) == 0)
      else
        set_btn(:up, (scene.frame % 6) == 0)
      end
    elsif scene.silk_unlocked && scene.silk_charges < $cfg[:silk_max_charges] && scene.diamonds >= $cfg[:silk_shop_refill_cost]
      if scene.shop_cursor == 2
        set_btn(1, (scene.frame % 8) == 0)
      else
        set_btn(:down, (scene.frame % 6) == 0)
      end
    else
      set_btn(2, (scene.frame % 6) == 0)
      @shop_cd = 150
    end
  end

  def decide_human(scene)
    @last_dir = :none
    @hold_jump = false
    @want_slash = false
    @want_up = false

    # Miss rate (15% chance to hesitate briefly)
    if rand(100) < $cfg[:bot_miss_rate]
      @last_dir = :right if !scene.boss_active && !scene.silk_tut_active
      set_btn(:right, @last_dir == :right)
      return
    end

    # 1. If sword not yet picked up, walk right to pedestal
    if !scene.has_sword
      @last_dir = :right
      set_btn(:right, true)
      return
    end

    # 2. If Silk unlocked & pinch HP or Boss fight with charges, chant Silk!
    if scene.silk_unlocked && scene.silk_charges > 0 && scene.grounded
      need_heal = scene.hp <= ($cfg[:max_hp] * $cfg[:silk_pinch_hp_ratio]).to_i
      boss_laser = scene.boss_active && !scene.boss_transforming && scene.boss_hp > 35 && rand(100) < 28
      if need_heal || boss_laser
        # Safe distance check before chanting
        safe = true
        if scene.boss_active && (scene.boss_x + 24 - scene.px).abs < 90
          safe = false
        end
        scene.projectiles.each do |pr|
          if (pr[:x] - scene.px).abs < 50 && (pr[:y] - (scene.py - 10)).abs < 24
            safe = false
          end
        end
        if safe
          @chant_lock = $cfg[:silk_cast_frames] + $cfg[:silk_hold_grace] + 8
          set_btn(1, true)
          set_btn(2, true)
          return
        end
      end
    end

    # 2b. Once per run when safe after Silk joins, trigger a non-pinch Silk hint!
    if scene.silk_unlocked && !@hint_tested && !scene.boss_active && !scene.silk_tut_active && scene.grounded && scene.hp > 60
      near_threat = false
      scene.enemies.each do |e|
        near_threat = true if (e[:x] - scene.px).abs < 95
      end
      if !near_threat && scene.px > (scene.stage_def[:silk_tut_x] || 120) + 40
        @hint_tested = true
        @chant_lock = $cfg[:silk_cast_frames] + $cfg[:silk_hold_grace] + 8
        set_btn(1, true)
        set_btn(2, true)
        return
      end
    end

    # 3. Dodge incoming projectile by jumping
    scene.projectiles.each do |pr|
      dx = pr[:x] - scene.px
      approaching = (pr[:vx] < 0 && dx > 0 && dx < 62) || (pr[:vx] > 0 && dx < 0 && dx > -62)
      if approaching && (pr[:y] - (scene.py - 10)).abs < 22 && scene.grounded
        @hold_jump = true
        @last_dir = pr[:vx] < 0 ? :right : :left
        set_btn(2, true)
        set_btn(@last_dir, true)
        return
      end
    end

    # 4. Tutorial Silk battle
    if scene.silk_tut_active
      dx = scene.silk_x - scene.px
      reach = sword_reach_for(scene.sword_lv)
      if dx.abs > reach + 8
        @last_dir = dx > 0 ? :right : :left
      elsif dx.abs < 14
        @last_dir = dx > 0 ? :left : :right
      else
        @last_dir = dx > 0 ? :right : :left
        if (scene.silk_y - (scene.py - 12)).abs > 16 && scene.grounded
          @hold_jump = true
        end
        @want_slash = true
      end
      set_btn(@last_dir, true) if @last_dir != :none
      set_btn(2, true) if @hold_jump
      set_btn(1, true) if @want_slash
      return
    end

    # 5. Giant Futabi Boss Battle: Jump-slash the Two-Leaf weakpoint!
    if scene.boss_active
      if scene.boss_transforming
        @last_dir = :left if scene.px > scene.boss_x - 80
        set_btn(@last_dir, true) if @last_dir != :none
        return
      end
      leaf_x = scene.boss_x + 24
      dx = leaf_x - scene.px
      reach = sword_reach_for(scene.sword_lv)
      # If boss is telegraphing beam on ground, jump over or back off
      if scene.boss_state == :beam_warn && dx.abs < 120 && scene.grounded
        @hold_jump = true
        @last_dir = dx > 0 ? :right : :left
        set_btn(2, true)
        set_btn(@last_dir, true)
        return
      end
      # Optimal jump-slash zone: stand ~26-44px from boss center, jump, then slash at apex
      if dx.abs > reach + 24
        @last_dir = dx > 0 ? :right : :left
      elsif dx.abs < 20
        # Too close to body; back away
        @last_dir = dx > 0 ? :left : :right
      else
        @last_dir = dx > 0 ? :right : :left
        if scene.grounded
          @hold_jump = true
        elsif scene.py < ($cfg[:ground_y] - 26)
          @want_slash = true
        end
      end
      set_btn(@last_dir, true) if @last_dir != :none
      set_btn(2, true) if @hold_jump
      set_btn(1, true) if @want_slash
      return
    end

    # 6. Shop visit if near shop and can upgrade sword
    shop_x = scene.stage_def[:shop_x]
    next_cost = sword_next_cost(scene.sword_lv)
    if shop_x && @shop_cd <= 0 && next_cost && scene.diamonds >= next_cost
      if (scene.px - (shop_x + 16)).abs < 18 && scene.grounded
        @want_up = true
        set_btn(:up, true)
        return
      end
    end

    # 7. Combat with road enemies
    nearest = nil
    nearest_d = 9999
    scene.enemies.each do |e|
      d = (e[:x] - scene.px).abs
      if d < nearest_d
        nearest_d = d
        nearest = e
      end
    end
    reach = sword_reach_for(scene.sword_lv)
    if nearest && nearest_d < reach + 16
      @last_dir = nearest[:x] >= scene.px ? :right : :left
      @want_slash = true
      set_btn(@last_dir, true)
      set_btn(1, true)
      return
    end

    # 8. Collect nearby elevated diamonds by jumping onto platforms
    scene.diamonds_list.each do |dm|
      if !dm[:got] && (dm[:x] - scene.px).abs < 28 && dm[:y] < scene.py - 18 && scene.grounded
        @hold_jump = true
        @last_dir = dm[:x] >= scene.px ? :right : :left
        set_btn(2, true)
        set_btn(@last_dir, true)
        return
      end
    end

    # 9. Default: march right toward goal/boss
    @last_dir = :right
    set_btn(:right, true)
  end
end

# ==============================================================================
# Medal Evaluation (0: none, 1: bronze, 2: silver, 3: gold)
# ==============================================================================
def evaluate_medal(cleared, total_frames, hp, max_hp)
  return 0 unless cleared
  return 3 if total_frames <= 7200 || hp >= (max_hp * 0.7).to_i
  return 2 if total_frames <= 10800 || hp >= (max_hp * 0.4).to_i
  1
end

def medal_label(rank)
  return "GOLD MEDAL" if rank == 3
  return "SILVER MEDAL" if rank == 2
  return "BRONZE MEDAL" if rank == 1
  ""
end

def medal_short(rank)
  return "GOLD" if rank == 3
  return "SILVER" if rank == 2
  return "BRONZE" if rank == 1
  ""
end

def medal_color(rank)
  return 10 if rank == 3
  return 7 if rank == 2
  9
end

# ==============================================================================
# TitleScene (320x240, Tap [PLAY] & [AUTO DEMO], High-Duty Blink, Save Summary)
# ==============================================================================
class TitleScene
  def initialize
    @tick = 0
    @best_stage = save_get(:best_stage, 1).to_i
    @clears = save_get(:clears, 0).to_i
    @best_sword = save_get(:best_sword, 1).to_i
    @best_time = save_get(:best_time, 0).to_i
    @best_medal = save_get(:best_medal, 0).to_i
    stop_music
  end

  def update
    @tick += 1
    if btnp(1) || btnp(:enter) || btnp(:space)
      sfx(:ui_ok)
      run GameScene.new($cfg[:stage], $cfg[:phase], :none)
      return
    end
    if btnp(2)
      sfx(:ui_ok)
      run GameScene.new(1, :start, :human, true)
      return
    end
    if btnp(:mouse_l)
      mx = mouse_x
      my = mouse_y
      # [ PLAY ] button: x 48..154, y 126..150
      if mx >= 48 && mx <= 154 && my >= 126 && my <= 150
        sfx(:ui_ok)
        run GameScene.new($cfg[:stage], $cfg[:phase], :none)
        return
      end
      # [ AUTO DEMO ] button: x 166..272, y 126..150
      if mx >= 166 && mx <= 272 && my >= 126 && my <= 150
        sfx(:ui_ok)
        run GameScene.new(1, :start, :human, true)
        return
      end
    end
  end

  def draw
    cls(1)
    bg(:forest, dim: 0.45, scroll_x: @tick * 0.25, loop_x: true)

    # Decorative forest ground strip (lower so title showcase characters have full stage)
    rectfill(0, 212, 320, 28, 4)
    rectfill(0, 212, 320, 4, 3)
    rectfill(0, 212, 320, 2, 11)

    # Showcase characters standing cleanly below the buttons
    bob = (sin(@tick * 0.08) * 3.0).to_i
    spr(spr_id(:hiruka_idle, (@tick / 18) % 2), 62, 196)
    spr(:sword_pedestal, 90, 196)
    spr(spr_id(:silk_float, (@tick / 14) % 2), 124, 180 + bob)
    spr(:futabi_giant, 216, 164)
    spr(:futabi_leaf, 232, 150 + (sin(@tick * 0.12) * 1.5).to_i)

    # Title Banner
    rectfill(24, 12, 272, 60, 1, 0.80)
    rect(24, 12, 272, 60, 10, 2)
    rect(27, 15, 266, 54, 7, 1, 0.5)
    print_text("魔女とヒルカの旅", 160, 20, 10, 16, 1.0, :center, 0)
    print_text("HIRUKA & THE WITCH", 160, 41, 7, 8, 1.0, :center, 0)
    print_text("剣を鍛え、シルクを呼んで巨大フタビーを斬れ！", 160, 56, 14, 8, 1.0, :center, 0)

    # Controls hint strip
    rectfill(24, 78, 272, 42, 0, 0.68)
    rect(24, 78, 272, 42, 12, 1)
    print_text("←→:移動   Z(1):剣   X(2):ジャンプ", 160, 84, 7, 8, 1.0, :center, 0)
    print_text("Z+X同時長押し: 魔女シルクを呼ぶ", 160, 96, 14, 8, 1.0, :center, 0)
    print_text("巨大フタビーの『頭の二葉』をジャンプ斬り！", 160, 108, 11, 8, 1.0, :center, 0)

    # Tap Buttons: [ PLAY ] and [ AUTO DEMO ]
    # High-duty color pulse (never disappears completely -> no blink miss in screenshots)
    pulse_col = (@tick % 40) < 30 ? 10 : 7
    rectfill(48, 126, 106, 24, 1, 0.92)
    rect(48, 126, 106, 24, pulse_col, 2)
    print_text("[ PLAY ]", 101, 134, pulse_col, 8, 1.0, :center, 0)

    rectfill(166, 126, 106, 24, 2, 0.92)
    rect(166, 126, 106, 24, 14, 2)
    print_text("[ AUTO DEMO ]", 219, 134, 7, 8, 1.0, :center, 0)

    # Persistent record footer
    rec = "BEST: ST#{@best_stage} / SWD Lv#{@best_sword} / CLR:#{@clears}"
    rec += " (#{fmt_time(@best_time)})" if @best_time > 0
    rec += " [#{medal_short(@best_medal)}]" if @best_medal > 0
    print_text(rec, 160, 224, @best_medal > 0 ? medal_color(@best_medal) : 6, 8, 1.0, :center, 0)
  end
end

# ==============================================================================
# GameScene: Side-Scrolling Action + Shop + Silk System + Giant Futabi Boss
# ==============================================================================
class GameScene
  attr_reader :px, :py, :vx, :vy, :facing, :grounded, :hp, :max_hp
  attr_reader :sword_lv, :diamonds, :has_sword, :silk_unlocked, :silk_charges
  attr_reader :in_shop, :shop_cursor, :stage_num, :stage_def, :frame
  attr_reader :score, :hits, :kills, :weak_hits, :body_hits, :silk_uses, :silk_hints
  attr_reader :cleared, :dead, :enemies, :diamonds_list, :projectiles
  attr_reader :silk_tut_active, :silk_x, :silk_y
  attr_reader :boss_active, :boss_transforming, :boss_x, :boss_y, :boss_hp, :boss_max_hp, :boss_state

  def initialize(stage_num = 1, start_phase = :start, bot_mode = $cfg[:bot], demo_mode = false)
    @stage_num = stage_num.clamp(1, 3)
    @start_phase = start_phase
    @demo_mode = demo_mode
    @bot = BotInput.new(bot_mode)
    @fx = EffectSystem.new

    @frame = 0
    @total_frames = 0
    @score = 0
    @hits = 0
    @kills = 0
    @weak_hits = 0
    @body_hits = 0
    @silk_uses = 0
    @silk_hints = 0
    @cleared = false
    @dead = false
    @medal_rank = 0
    @end_timer = 0
    @stage_clear_timer = 0

    @max_hp = $cfg[:max_hp]
    @hp = @max_hp
    @sword_lv = 1
    @diamonds = 0
    @has_sword = (@stage_num > 1 || start_phase != :start)
    @silk_unlocked = (@stage_num > 1 || start_phase == :boss)
    @silk_charges = $cfg[:silk_max_charges]

    @msg_text = nil
    @msg_speaker = nil
    @msg_timer = 0

    load_stage(@stage_num, start_phase)
  end

  def load_stage(num, phase = :start)
    @stage_num = num
    @stage_def = $stages[num - 1]
    @cam_x = 0.0
    @cam_locked = false

    @px = 42.0
    @py = $cfg[:ground_y].to_f
    @vx = 0.0
    @vy = 0.0
    @facing = 1
    @grounded = true
    @coyote = 0
    @jump_buf = 0
    @slash_buf = 0
    @slash_timer = 0
    @slash_cd = 0
    @slash_hit_ids = {}
    @inv_timer = 0

    # Silk chant state
    @chant_hold = 0
    @chant_progress = 0
    @silk_fx_timer = 0
    @silk_fx_kind = nil
    @silk_fx_x = 0.0
    @silk_fx_y = 0.0
    @silk_laser_y = 0.0

    # Shop state
    @in_shop = false
    @shop_cursor = 0
    @shop_msg = nil
    @shop_msg_t = 0

    # Sword pedestal (Stage 1 only)
    @sword_pedestal_x = @stage_def[:sword_x]
    @has_sword = true if @stage_num > 1 || phase != :start

    # Diamonds
    @diamonds_list = []
    @stage_def[:diamonds].each_with_index do |pair, idx|
      @diamonds_list << { id: idx, x: pair[0].to_f, y: pair[1].to_f, got: false, bob: idx * 0.7 }
    end

    # Road enemies
    @enemies = []
    @next_eid = 1
    @stage_def[:enemies].each do |ed|
      spawn_enemy(ed[:kind], ed[:x].to_f)
    end
    @projectiles = []

    # Silk Tutorial (Stage 1 only)
    @silk_tut_done = (@stage_num > 1 || phase == :boss)
    @silk_tut_active = false
    @silk_tut_hp = $cfg[:silk_tut_hp]
    @silk_x = (@stage_def[:silk_tut_x] || 680).to_f
    @silk_y = ($cfg[:ground_y] - 42).to_f
    @silk_vx = 1.1
    @silk_shot_t = 40
    @silk_hurt_t = 0

    # Giant Futabi Boss
    @boss_active = false
    @boss_transforming = false
    @boss_transform_t = 0
    @boss_defeated = false
    @boss_x = @stage_def[:boss_spawn_x].to_f
    @boss_y = ($cfg[:ground_y] - 48).to_f
    @boss_vy = 0.0
    @boss_dir = -1
    @boss_hp = @stage_def[:boss_hp]
    @boss_max_hp = @stage_def[:boss_hp]
    @boss_state = :walk
    @boss_state_t = 60
    @boss_beam_t = @stage_def[:boss_beam_cd]
    @boss_hop_t = @stage_def[:boss_hop_cd]
    @boss_hurt_t = 0
    @boss_leaf_flash = 0
    @boss_body_flash = 0

    # Apply debug/test phase shortcuts
    if phase == :shop && @stage_def[:shop_x]
      @px = @stage_def[:shop_x].to_f - 24.0
      @diamonds = 10
      @has_sword = true
      music(:bgm_field, true, 0.75)
    elsif phase == :silk_tut && @stage_def[:silk_tut_x]
      @px = @stage_def[:silk_tut_x].to_f - 90.0
      @has_sword = true
      @sword_lv = 2
      music(:bgm_field, true, 0.75)
    elsif phase == :boss
      @px = @stage_def[:boss_arena_x].to_f + 40.0
      @has_sword = true
      @silk_unlocked = true
      @silk_tut_done = true
      @sword_lv = (@stage_num + 1).clamp(2, 4)
      @diamonds = 4
      @cam_x = @stage_def[:boss_arena_x].to_f
      start_boss_encounter
    else
      if @has_sword
        music(:bgm_field, true, 0.75)
        show_msg("ヒルカ", "#{@stage_def[:name]} へ進もう！", 140)
      else
        stop_music
        show_msg("ヒルカ", "森の入口に剣が刺さっている… 右へ歩いて拾おう！", 210)
      end
    end

    # Update persistent best stage
    best_st = save_get(:best_stage, 1).to_i
    save_set(:best_stage, @stage_num) if @stage_num > best_st
  end

  def spawn_enemy(kind, x)
    hp = kind == :slime ? ($cfg[:slime_hp] + (@stage_num - 1) * 4) : ($cfg[:small_futabi_hp] + (@stage_num - 1) * 5)
    @enemies << {
      id: @next_eid,
      kind: kind,
      x: x,
      y: ($cfg[:ground_y] - 16).to_f,
      vx: -0.75 - (@stage_num - 1) * 0.15,
      dir: -1,
      hp: hp,
      max_hp: hp,
      hurt_t: 0,
      beam_t: 70 + rand(50),
      warn_t: 0,
      patrol_min: x - 56,
      patrol_max: x + 56
    }
    @next_eid += 1
  end

  def show_msg(speaker, text, dur = 150)
    @msg_speaker = speaker
    @msg_text = text
    @msg_timer = dur
  end

  def start_boss_encounter
    return if @boss_active || @boss_defeated
    @boss_active = true
    @cam_locked = true
    @boss_transforming = true
    @boss_transform_t = 76
    @boss_x = @stage_def[:boss_spawn_x].to_f
    @boss_y = ($cfg[:ground_y] - 48).to_f
    @enemies.clear
    @projectiles.clear
    sfx(:transform)
    @fx.add_shake(24, 3)
    show_msg("シルク", "気をつけて！フタビーが巨大化するわ！頭の二葉をジャンプで斬るのよ！", 190)
    trace_event(:futabi_transform, { stage: @stage_num, boss_hp: @boss_hp })
    music(:bgm_boss, true, 0.8)
  end

  def update
    @frame += 1
    @total_frames += 1

    # Demo mode exit on corner tap or button 2
    if @demo_mode
      if btnp(:mouse_l) && mouse_x < 96 && mouse_y < 40
        stop_music
        run TitleScene.new
        return
      end
      if btnp(:esc)
        stop_music
        run TitleScene.new
        return
      end
    end

    # Game Over / Clear end screen handling
    if @dead || @cleared
      @fx.update
      @end_timer += 1
      if @demo_mode && @end_timer > 150
        run TitleScene.new
        return
      end
      if !@demo_mode && @end_timer > 30 && (btnp(1) || btnp(:mouse_l))
        run TitleScene.new
        return
      end
      return
    end

    # Stage clear transition
    if @stage_clear_timer > 0
      @fx.update
      @stage_clear_timer -= 1
      if @stage_clear_timer == 0
        if @stage_num < 3
          @hp = (@hp + 50).clamp(1, @max_hp)
          @silk_charges = $cfg[:silk_max_charges]
          load_stage(@stage_num + 1, :start)
        else
          @cleared = true
          @end_timer = 0
          stop_music
          sfx(:stage_clear)
          clears = save_get(:clears, 0).to_i + 1
          save_set(:clears, clears)
          best_t = save_get(:best_time, 0).to_i
          save_set(:best_time, @total_frames) if best_t == 0 || @total_frames < best_t
          best_sw = save_get(:best_sword, 1).to_i
          save_set(:best_sword, @sword_lv) if @sword_lv > best_sw
          @medal_rank = evaluate_medal(true, @total_frames, @hp, @max_hp)
          prev_medal = save_get(:best_medal, 0).to_i
          save_set(:best_medal, @medal_rank) if @medal_rank > prev_medal
          trace_event(:clear, { stage: @stage_num, score: @score, frames: @total_frames, sword_lv: @sword_lv, medal: @medal_rank })
        end
      end
      return
    end

    @bot.update(self)
    @fx.update
    @msg_timer -= 1 if @msg_timer > 0
    @shop_msg_t -= 1 if @shop_msg_t > 0

    # Hitstop freezes gameplay physics briefly for crisp impact
    return if @fx.hitstop > 0

    if @in_shop
      update_shop
      return
    end

    update_player
    update_silk_fx
    update_diamonds
    update_enemies
    update_silk_tutorial
    update_boss
    update_projectiles
    update_camera

    trace({
      stage: @stage_num,
      px: @px.to_i,
      py: @py.to_i,
      hp: @hp,
      boss_hp: @boss_active ? @boss_hp : 0,
      sword_lv: @sword_lv,
      score: @score
    })
  end

  def update_shop
    if @bot.pressed?(:up)
      @shop_cursor = (@shop_cursor - 1) % 4
      sfx(:ui_ok, -1, 0.5, 1.1)
    elsif @bot.pressed?(:down)
      @shop_cursor = (@shop_cursor + 1) % 4
      sfx(:ui_ok, -1, 0.5, 0.95)
    elsif @bot.pressed?(2) || @bot.pressed?(:left)
      @in_shop = false
      sfx(:ui_ok, -1, 0.5, 0.8)
      return
    elsif @bot.pressed?(1)
      if @shop_cursor == 0
        cost = sword_next_cost(@sword_lv)
        if cost.nil?
          @shop_msg = "これ以上は鍛えられないよ！"
          @shop_msg_t = 70
        elsif @diamonds >= cost
          @diamonds -= cost
          @sword_lv += 1
          @score += 200
          sfx(:upgrade)
          @fx.spawn_burst(@px, @py - 10, 10, 14, 2.8, 22)
          @shop_msg = "#{$sword_names[@sword_lv]} に強化した！"
          @shop_msg_t = 90
          best_sw = save_get(:best_sword, 1).to_i
          save_set(:best_sword, @sword_lv) if @sword_lv > best_sw
          trace_event(:sword_upgrade, { lv: @sword_lv, diamonds: @diamonds })
        else
          @shop_msg = "ダイヤが足りないよ！（必要: #{cost}）"
          @shop_msg_t = 70
          sfx(:body_clank, -1, 0.5)
        end
      elsif @shop_cursor == 1
        cost = $cfg[:silk_shop_heal_cost]
        if @hp >= @max_hp
          @shop_msg = "体力はもう満タンだよ！"
          @shop_msg_t = 70
        elsif @diamonds >= cost
          @diamonds -= cost
          @hp = (@hp + 50).clamp(1, @max_hp)
          sfx(:silk_heal)
          @shop_msg = "体力が回復した！"
          @shop_msg_t = 70
        else
          @shop_msg = "ダイヤが足りないよ！"
          @shop_msg_t = 70
        end
      elsif @shop_cursor == 2
        cost = $cfg[:silk_shop_refill_cost]
        if !@silk_unlocked
          @shop_msg = "まだシルクと出会っていないよ"
          @shop_msg_t = 70
        elsif @silk_charges >= $cfg[:silk_max_charges]
          @shop_msg = "シルクの魔力は満タンだよ！"
          @shop_msg_t = 70
        elsif @diamonds >= cost
          @diamonds -= cost
          @silk_charges = $cfg[:silk_max_charges]
          sfx(:upgrade, -1, 0.8, 1.25)
          @shop_msg = "シルクの呼出回数を補充した！"
          @shop_msg_t = 70
        else
          @shop_msg = "ダイヤが足りないよ！"
          @shop_msg_t = 70
        end
      else
        @in_shop = false
        sfx(:ui_ok, -1, 0.5, 0.8)
      end
    end
  end

  def update_player
    @inv_timer -= 1 if @inv_timer > 0
    @slash_cd -= 1 if @slash_cd > 0
    @slash_timer -= 1 if @slash_timer > 0
    @coyote -= 1 if @coyote > 0
    @jump_buf -= 1 if @jump_buf > 0
    @slash_buf -= 1 if @slash_buf > 0

    # Silk simultaneous 1+2 hold chanting (ground only; airborne 1+2 stays a jump-slash!)
    both_down = @bot.down?(1) && @bot.down?(2)
    chant_intent = @silk_unlocked && both_down && @grounded
    chanting = false
    if chant_intent
      @chant_hold += 1
      @jump_buf = 0
      @slash_buf = 0
      if @chant_hold >= $cfg[:silk_hold_grace]
        chanting = true
        if @chant_progress == 0
          sfx(:silk_chant, -1, 0.55)
        end
        @chant_progress += 1
        if @chant_progress >= $cfg[:silk_cast_frames]
          trigger_silk_summon
          @chant_hold = 0
          @chant_progress = 0
        end
      end
    else
      @chant_hold = 0
      @chant_progress = (@chant_progress - 4).clamp(0, $cfg[:silk_cast_frames])
    end

    # Horizontal movement
    spd = chant_intent ? $cfg[:chant_speed] : (@grounded ? $cfg[:move_speed] : $cfg[:air_speed])
    @vx = 0.0
    if @bot.down?(:left)
      @vx = -spd
      @facing = -1
    elsif @bot.down?(:right)
      @vx = spd
      @facing = 1
    end

    # Enter Shop (press :up near shop door)
    shop_x = @stage_def[:shop_x]
    if shop_x && !@boss_active && !@silk_tut_active && @grounded && @bot.pressed?(:up)
      if (@px - (shop_x + 16)).abs < 24
        @in_shop = true
        @shop_cursor = 0
        sfx(:ui_ok)
        return
      end
    end

    # Jump input buffer & coyote time (suppressed when holding 1+2 on ground to chant)
    @jump_buf = $cfg[:jump_buf_max] if @bot.pressed?(2) && !chant_intent
    if @jump_buf > 0 && (@grounded || @coyote > 0) && !chant_intent
      @vy = $cfg[:jump_vy].to_f
      @grounded = false
      @coyote = 0
      @jump_buf = 0
      sfx(:jump)
      @fx.spawn_spark(@px, @py, 7, 4)
    end
    # Variable jump height on early release
    if !@bot.down?(2) && @vy < -2.6 && !chant_intent
      @vy *= 0.80
    end

    # Sword slash input buffer (airborne 1 ALWAYS slashes, even while holding 2)
    @slash_buf = $cfg[:slash_buf_max] if @bot.pressed?(1) && @has_sword && !chant_intent
    if @slash_buf > 0 && @slash_cd <= 0 && @has_sword && !chant_intent
      @slash_timer = $cfg[:slash_dur]
      @slash_cd = $cfg[:slash_cd]
      @slash_buf = 0
      @slash_hit_ids = {}
      reach = sword_reach_for(@sword_lv)
      sfx(:slash, -1, 0.75, 0.95 + @sword_lv * 0.08)
      @fx.add_slash_arc(@px + @facing * 6, @py - 10, @facing, reach, $sword_colors[@sword_lv])
    end

    # Apply velocity & gravity
    prev_y = @py
    @px += @vx
    @vy += $cfg[:gravity]
    @vy = 9.0 if @vy > 9.0
    @py += @vy

    # Clamp X to world or locked boss arena
    min_x = @cam_locked ? (@stage_def[:boss_arena_x] + 10) : 10
    max_x = @cam_locked ? (@stage_def[:boss_arena_x] + $cfg[:w] - 10) : (@stage_def[:width] - 10)
    @px = @px.clamp(min_x.to_f, max_x.to_f)

    # One-way platform landing
    was_grounded = @grounded
    @grounded = false
    if @vy >= 0.0
      @stage_def[:platforms].each do |pl|
        if @px >= (pl[:x] - 5) && @px <= (pl[:x] + pl[:w] + 5)
          if prev_y <= pl[:y] + 2 && @py >= pl[:y]
            @py = pl[:y].to_f
            @vy = 0.0
            @grounded = true
          end
        end
      end
    end

    # Ground landing
    gy = $cfg[:ground_y].to_f
    if @py >= gy
      @py = gy
      @vy = 0.0
      @grounded = true
    end

    @coyote = $cfg[:coyote_max] if was_grounded && !@grounded && @vy >= 0.0

    # Sword pickup check (Stage 1 opening)
    if !@has_sword && @sword_pedestal_x && (@px - @sword_pedestal_x).abs < 18
      @has_sword = true
      @score += 100
      sfx(:sword_get)
      @fx.add_flash(10, 10)
      @fx.spawn_burst(@sword_pedestal_x, $cfg[:ground_y] - 10, 10, 16, 2.8, 26)
      @fx.add_popup(@px, @py - 26, "剣を手に入れた！", 10)
      show_msg("ヒルカ", "剣を手に入れた！ Zで斬り、Xでジャンプだ！右へ進もう！", 200)
      trace_event(:sword_get, { x: @px.to_i, frame: @frame })
      music(:bgm_field, true, 0.75)
    end

    # Trigger Silk tutorial when approaching silk_tut_x
    if !@silk_tut_done && !@silk_tut_active && @stage_def[:silk_tut_x]
      if @px >= @stage_def[:silk_tut_x] - 105
        @silk_tut_active = true
        show_msg("シルク", "おや、剣を持った旅人？ ちょっと腕試しさせてもらうわよ！", 180)
      end
    end

    # Trigger Giant Futabi Boss when entering boss arena
    if !@boss_active && !@boss_defeated && @px >= @stage_def[:boss_arena_x] + 24
      start_boss_encounter
    end

    # Check active sword hitbox against targets
    check_sword_hits if @slash_timer > 4
  end

  def trigger_silk_summon
    hp_pinch = @hp <= (@max_hp * $cfg[:silk_pinch_hp_ratio]).to_i
    threat_near = @boss_active && !@boss_transforming
    if !threat_near
      @enemies.each do |e|
        threat_near = true if (e[:x] - @px).abs < 120
      end
    end

    if hp_pinch || threat_near
      if @silk_charges <= 0
        @silk_fx_kind = :empty
        @silk_fx_timer = 75
        @silk_fx_x = @px - @facing * 24
        @silk_fx_y = @py - 28
        sfx(:silk_hint)
        show_msg("シルク", "魔力が切れてるわ！ お店で補充するか次のエリアまで待って！", 150)
        return
      end

      @silk_charges -= 1
      @silk_uses += 1

      if hp_pinch
        # Priority 1: Healing Magic (+ protective knockback if enemies near)
        heal = $cfg[:silk_heal_amount]
        @hp = (@hp + heal).clamp(1, @max_hp)
        @inv_timer = 45
        @silk_fx_kind = :heal
        @silk_fx_timer = 65
        @silk_fx_x = @px - @facing * 20
        @silk_fx_y = @py - 28
        sfx(:silk_heal)
        @fx.add_flash(8, 11)
        @fx.spawn_burst(@px, @py - 12, 11, 18, 2.5, 24)
        @fx.add_popup(@px, @py - 26, "+#{heal} HP!", 11)
        show_msg("シルク", "大丈夫！？ 今すぐ回復してあげるわ！", 140)
        # Clear nearby projectiles safely
        @projectiles.clear
        trace_event(:silk_help, { kind: :heal, hp: @hp, charges: @silk_charges })
      else
        # Priority 2: Magic Laser across screen!
        @silk_fx_kind = :laser
        @silk_fx_timer = 55
        @silk_fx_x = @cam_x + 22
        @silk_fx_y = @py - 24
        @silk_laser_y = @py - 18
        sfx(:silk_laser)
        @fx.add_shake(18, 4)
        @fx.add_flash(8, 14)
        dmg = $cfg[:silk_laser_dmg]
        # Pierce all enemies on screen
        @enemies.each do |e|
          if (e[:x] - @cam_x) >= -16 && (e[:x] - @cam_x) <= $cfg[:w] + 16
            e[:hp] -= dmg
            e[:hurt_t] = 12
            @fx.spawn_burst(e[:x], e[:y] + 8, 14, 10, 2.4, 18)
          end
        end
        # Damage Giant Futabi directly (pierces armor!)
        if @boss_active && !@boss_transforming && !@boss_defeated
          @boss_hp -= dmg
          @boss_hurt_t = 14
          @boss_leaf_flash = 14
          @fx.spawn_burst(@boss_x + 24, @boss_y + 20, 14, 18, 3.0, 22)
          @fx.add_popup(@boss_x + 24, @boss_y, "-#{dmg}!", 14)
          check_boss_defeated
        end
        show_msg("シルク", "くらえ！ スターライト・レーザー！！", 140)
        trace_event(:silk_help, { kind: :laser, boss_hp: @boss_hp, charges: @silk_charges })
      end
    else
      # Priority 3: Not a pinch! Do NOT consume charge, give contextual hint!
      @silk_hints += 1
      @silk_fx_kind = :hint
      @silk_fx_timer = 90
      @silk_fx_x = @px - @facing * 24
      @silk_fx_y = @py - 26
      sfx(:silk_hint)
      hint = build_silk_hint
      show_msg("シルク", "今はピンチじゃないでしょ！ #{hint}", 190)
      trace_event(:silk_hint, { stage: @stage_num, x: @px.to_i })
    end
  end

  def build_silk_hint
    shop_x = @stage_def[:shop_x]
    next_cost = sword_next_cost(@sword_lv)
    if shop_x && next_cost && @diamonds >= next_cost && @px < shop_x + 80
      "お店でダイヤを使って剣を鍛えなよ！"
    elsif @px < @stage_def[:boss_arena_x] - 60
      "この先に巨大フタビーがいるわ。頭の二葉をジャンプ斬りよ！"
    else
      "ピンチの時に呼んでよね！ 剣とジャンプを忘れないで！"
    end
  end

  def update_silk_fx
    @silk_fx_timer -= 1 if @silk_fx_timer > 0
  end

  def check_sword_hits
    reach = sword_reach_for(@sword_lv)
    dmg = sword_dmg_for(@sword_lv)
    sx0 = @facing > 0 ? @px : (@px - reach)
    sx1 = @facing > 0 ? (@px + reach) : @px
    sy0 = @py - 26
    sy1 = @py + 2

    # 1. Road enemies
    @enemies.each do |e|
      next if @slash_hit_ids.has_key?(e[:id])
      if sx1 >= e[:x] - 8 && sx0 <= e[:x] + 8 && sy1 >= e[:y] && sy0 <= e[:y] + 16
        @slash_hit_ids[e[:id]] = true
        e[:hp] -= dmg
        e[:hurt_t] = 10
        e[:x] += @facing * 6
        @fx.add_hitstop(2)
        @fx.spawn_burst(e[:x], e[:y] + 8, 10, 7, 2.0, 14)
        @fx.add_popup(e[:x], e[:y] - 4, "-#{dmg}", 7)
        sfx(:weak_hit, -1, 0.7, 1.1)
      end
    end

    # 2. Silk Tutorial
    if @silk_tut_active && !@slash_hit_ids.has_key?(:silk_tut)
      if sx1 >= @silk_x - 10 && sx0 <= @silk_x + 10 && sy1 >= @silk_y && sy0 <= @silk_y + 18
        @slash_hit_ids[:silk_tut] = true
        @silk_tut_hp -= dmg
        @silk_hurt_t = 12
        @fx.add_hitstop(3)
        @fx.spawn_burst(@silk_x, @silk_y + 8, 14, 9, 2.2, 16)
        @fx.add_popup(@silk_x, @silk_y - 4, "-#{dmg}", 14)
        sfx(:weak_hit, -1, 0.75, 1.2)
        if @silk_tut_hp <= 0
          @silk_tut_active = false
          @silk_tut_done = true
          @silk_unlocked = true
          @silk_charges = $cfg[:silk_max_charges]
          @score += 300
          @projectiles.clear
          sfx(:upgrade)
          @fx.add_flash(8, 14)
          show_msg("シルク", "やるじゃない！私も同行するわ。ピンチの時は Z+X同時長押し で呼んでね！", 230)
          trace_event(:silk_join, { frame: @frame })
        end
      end
    end

    # 3. Giant Futabi Boss: Check Two-Leaf Weakpoint FIRST!
    if @boss_active && !@boss_transforming && !@boss_defeated
      # Leaf hitbox: sits on top of Giant Futabi's head (16x16 centered at boss_x + 24, y = boss_y - 18..boss_y + 8)
      lx0 = @boss_x + 10
      lx1 = @boss_x + 38
      ly0 = @boss_y - 18
      ly1 = @boss_y + 8

      if !@slash_hit_ids.has_key?(:boss_leaf) && !@slash_hit_ids.has_key?(:boss_body)
        if sx1 >= lx0 && sx0 <= lx1 && sy1 >= ly0 && sy0 <= ly1
          @slash_hit_ids[:boss_leaf] = true
          wdmg = (dmg * $cfg[:boss_weak_mult]).round
          @boss_hp -= wdmg
          @boss_hurt_t = 12
          @boss_leaf_flash = 14
          @weak_hits += 1
          @score += 120
          # Satisfying pogo-bounce lift off the Two-Leaf weakpoint!
          @vy = -3.8 if !@grounded && @vy > -2.0
          @inv_timer = 14 if @inv_timer < 14
          @fx.add_hitstop(5)
          @fx.add_shake(10, 4)
          @fx.spawn_burst(@boss_x + 24, @boss_y - 4, 11, 14, 2.8, 20)
          @fx.spawn_burst(@boss_x + 24, @boss_y - 4, 10, 8, 2.2, 16)
          @fx.add_popup(@boss_x + 24, @boss_y - 18, "WEAK -#{wdmg}!", 10)
          sfx(:weak_hit)
          trace_event(:weak_hit, { stage: @stage_num, dmg: wdmg, boss_hp: @boss_hp })
          check_boss_defeated
        elsif sx1 >= @boss_x + 4 && sx0 <= @boss_x + 44 && sy1 >= @boss_y + 6 && sy0 <= @boss_y + 48
          # Hard body hit: heavily reduced damage + metallic clank!
          @slash_hit_ids[:boss_body] = true
          bdmg = $cfg[:boss_body_dmg]
          @boss_hp -= bdmg
          @boss_body_flash = 8
          @body_hits += 1
          @fx.add_hitstop(2)
          @fx.spawn_spark(@boss_x + 24 - @facing * 12, @py - 10, 6, 7)
          @fx.add_popup(@boss_x + 24, @py - 16, "硬い -#{bdmg}", 6)
          sfx(:body_clank)
          check_boss_defeated
        end
      end
    end
  end

  def check_boss_defeated
    return if @boss_hp > 0 || @boss_defeated
    @boss_hp = 0
    @boss_defeated = true
    @boss_active = false
    @projectiles.clear
    @score += 1000 * @stage_num
    @kills += 1
    sfx(:stage_clear)
    @fx.add_hitstop(8)
    @fx.add_shake(24, 5)
    @fx.add_flash(12, 7)
    @fx.spawn_burst(@boss_x + 24, @boss_y + 24, 10, 26, 3.4, 34)
    @fx.spawn_burst(@boss_x + 24, @boss_y + 10, 11, 18, 2.8, 28)
    show_msg("シルク", "#{@stage_def[:boss_name]} を撃破したわ！ 次の旅へ進もう！", 140)
    trace_event(:stage_clear, { stage: @stage_num, score: @score, weak_hits: @weak_hits })
    @stage_clear_timer = 95
  end

  def damage_player(amount, knock_dir = -1)
    return if @inv_timer > 0 || $cfg[:god] || @dead || @cleared
    @hp = (@hp - amount).clamp(0, @max_hp)
    @inv_timer = $cfg[:inv_frames]
    @hits += 1
    @vy = -3.4
    @px += knock_dir * 8
    # Taking a hit interrupts Silk chant partially
    @chant_progress = (@chant_progress * 0.4).to_i
    sfx(:hurt)
    @fx.add_hitstop(4)
    @fx.add_shake(10, 3)
    @fx.add_flash(6, 8)
    @fx.spawn_burst(@px, @py - 10, 8, 10, 2.2, 16)
    @fx.add_popup(@px, @py - 22, "-#{amount}", 8)
    trace_event(:hit, { hp: @hp, stage: @stage_num, x: @px.to_i })

    if @hp <= 0
      @dead = true
      @end_timer = 0
      stop_music
      sfx(:dead)
      trace_event(:dead, { frame: @frame, stage: @stage_num, x: @px.to_i })
    end
  end

  def update_diamonds
    @diamonds_list.each do |dm|
      next if dm[:got]
      if (@px - dm[:x]).abs < 13 && ((@py - 10) - dm[:y]).abs < 15
        dm[:got] = true
        @diamonds += 1
        @score += 50
        sfx(:diamond, -1, 0.7, 0.95 + (@diamonds % 6) * 0.06)
        @fx.spawn_spark(dm[:x], dm[:y], 12, 6)
        @fx.add_popup(dm[:x], dm[:y] - 8, "+1", 12)
      end
    end
  end

  def update_enemies
    dead_enemies = []
    @enemies.each do |e|
      e[:hurt_t] -= 1 if e[:hurt_t] > 0
      if e[:hp] <= 0
        dead_enemies << e
        next
      end

      # Only activate enemies within 260px of Hiruka (first slime also wanders if player stalls > 180F)
      if e[:id] == 1 && @frame > 180 && (@px - e[:x]).abs < 240
        e[:patrol_min] = 20.0
      end
      next if (e[:x] - @px).abs > 260

      if e[:kind] == :slime
        e[:x] += e[:vx]
        if e[:x] < e[:patrol_min]
          e[:vx] = e[:vx].abs
          e[:dir] = 1
        elsif e[:x] > e[:patrol_max]
          e[:vx] = -e[:vx].abs
          e[:dir] = -1
        end
      else
        # Small Futabi: patrols and telegraphs head-beam!
        if e[:warn_t] > 0
          e[:warn_t] -= 1
          if e[:warn_t] == 0
            bdir = @px < e[:x] ? -1 : 1
            e[:dir] = bdir
            @projectiles << {
              x: e[:x] + bdir * 6,
              y: e[:y] + 4,
              vx: bdir * (2.6 + (@stage_num - 1) * 0.35),
              vy: 0.0,
              dmg: $cfg[:small_futabi_beam_dmg],
              col: 11,
              r: 4,
              life: 110,
              kind: :beam
            }
            sfx(:futabi_beam, -1, 0.65)
          end
        else
          e[:x] += e[:vx] * 0.75
          if e[:x] < e[:patrol_min]
            e[:vx] = e[:vx].abs
            e[:dir] = 1
          elsif e[:x] > e[:patrol_max]
            e[:vx] = -e[:vx].abs
            e[:dir] = -1
          end
          e[:beam_t] -= 1
          if e[:beam_t] <= 0 && (e[:x] - @px).abs < 180
            e[:warn_t] = 24
            e[:beam_t] = 95 - (@stage_num - 1) * 12
          end
        end
      end

      # Contact damage with Hiruka
      if (@px - e[:x]).abs < 12 && ((@py - 8) - (e[:y] + 8)).abs < 12
        dmg = e[:kind] == :slime ? $cfg[:slime_dmg] : $cfg[:small_futabi_dmg]
        damage_player(dmg, @px < e[:x] ? -1 : 1)
      end
    end

    dead_enemies.each do |e|
      @kills += 1
      @score += (e[:kind] == :futabi ? 150 : 80)
      @fx.spawn_burst(e[:x], e[:y] + 8, e[:kind] == :futabi ? 11 : 12, 12, 2.3, 18)
      # Drop 1..2 diamonds
      drops = e[:kind] == :futabi ? 2 : 1
      drops.times do |i|
        @diamonds_list << { id: 900 + @next_eid + i, x: e[:x] + (i - 0.5) * 12, y: $cfg[:ground_y] - 14.0, got: false, bob: i.to_f }
      end
    end
    @enemies.reject! { |e| e[:hp] <= 0 }
  end

  def update_silk_tutorial
    return unless @silk_tut_active
    @silk_hurt_t -= 1 if @silk_hurt_t > 0
    cx = @stage_def[:silk_tut_x].to_f
    @silk_x += @silk_vx
    @silk_vx = -1.1 if @silk_x > cx + 48
    @silk_vx = 1.1 if @silk_x < cx - 36
    @silk_y = ($cfg[:ground_y] - 32 + sin(@frame * 0.08) * 10.0)

    @silk_shot_t -= 1
    if @silk_shot_t <= 0
      @silk_shot_t = $cfg[:silk_tut_shot_cd]
      dir = @px < @silk_x ? -1 : 1
      @projectiles << {
        x: @silk_x,
        y: @silk_y + 10,
        vx: dir * 2.1,
        vy: 0.0,
        dmg: 10,
        col: 14,
        r: 4,
        life: 130,
        kind: :orb
      }
      sfx(:futabi_beam, -1, 0.5, 1.35)
    end
  end

  def update_boss
    return unless @boss_active && !@boss_defeated

    if @boss_transforming
      @boss_transform_t -= 1
      @fx.spawn_spark(@boss_x + 24 + rand(-18..18), @boss_y + 24 + rand(-18..18), 11, 1) if (@frame % 3) == 0
      if @boss_transform_t <= 0
        @boss_transforming = false
        @fx.add_flash(8, 11)
        @fx.add_shake(14, 4)
      end
      return
    end

    @boss_hurt_t -= 1 if @boss_hurt_t > 0
    @boss_leaf_flash -= 1 if @boss_leaf_flash > 0
    @boss_body_flash -= 1 if @boss_body_flash > 0

    arena_l = @stage_def[:boss_arena_x].to_f + 16.0
    arena_r = @stage_def[:boss_arena_x].to_f + $cfg[:w] - 64.0
    gy = ($cfg[:ground_y] - 48).to_f

    # Boss gravity
    @boss_vy += 0.28
    @boss_y += @boss_vy
    if @boss_y >= gy
      was_air = @boss_vy > 2.5
      @boss_y = gy
      @boss_vy = 0.0
      if was_air
        @fx.add_shake(10, 3)
        # Shockwave along ground on Stage 2+
        if @stage_num >= 2
          [-1, 1].each do |d|
            @projectiles << {
              x: @boss_x + 24,
              y: $cfg[:ground_y] - 6.0,
              vx: d * (2.2 + @stage_num * 0.3),
              vy: 0.0,
              dmg: $cfg[:boss_wave_dmg],
              col: 9,
              r: 5,
              life: 95,
              kind: :wave
            }
          end
        end
      end
    end

    if @boss_state == :beam_warn
      @boss_state_t -= 1
      if @boss_state_t <= 0
        # Fire Giant Futabi Head Beam!
        bdir = (@px < @boss_x + 24) ? -1 : 1
        @boss_dir = bdir
        count = @stage_num >= 3 ? 3 : 1
        count.times do |i|
          vy_off = (count == 3) ? ((i - 1) * 0.55) : 0.0
          @projectiles << {
            x: @boss_x + 24 + bdir * 16,
            y: @boss_y + 12,
            vx: bdir * (2.8 + (@stage_num - 1) * 0.35),
            vy: vy_off,
            dmg: $cfg[:boss_beam_dmg],
            col: 11,
            r: 5,
            life: 120,
            kind: :beam
          }
        end
        sfx(:futabi_beam)
        @fx.add_shake(6, 2)
        @boss_state = :walk
        @boss_beam_t = @stage_def[:boss_beam_cd]
      end
    else
      # Patrol / pursue Hiruka
      target_dir = (@px < @boss_x + 24) ? -1 : 1
      @boss_dir = target_dir
      @boss_x += @boss_dir * @stage_def[:boss_speed]
      @boss_x = @boss_x.clamp(arena_l, arena_r)

      @boss_beam_t -= 1
      if @boss_beam_t <= 0 && @boss_y >= gy - 1
        @boss_state = :beam_warn
        @boss_state_t = 30
      end

      @boss_hop_t -= 1
      if @boss_hop_t <= 0 && @boss_y >= gy - 1
        @boss_vy = -5.6
        @boss_hop_t = @stage_def[:boss_hop_cd]
        sfx(:jump, -1, 0.65, 0.55)
      end
    end

    # Contact damage with Giant Futabi body (fair hurtbox below the head/shoulders)
    if @px >= @boss_x + 10 && @px <= @boss_x + 38 && (@py - 8) >= @boss_y + 18 && (@py - 8) <= @boss_y + 48
      damage_player($cfg[:boss_contact_dmg], @px < @boss_x + 24 ? -1 : 1)
    end
  end

  def update_projectiles
    @projectiles.each do |pr|
      pr[:x] += pr[:vx]
      pr[:y] += pr[:vy]
      pr[:life] -= 1
      if (pr[:x] - @px).abs < (pr[:r] + 6) && (pr[:y] - (@py - 10)).abs < (pr[:r] + 9)
        damage_player(pr[:dmg], pr[:vx] < 0 ? -1 : 1)
        pr[:life] = 0
      end
    end
    @projectiles.reject! { |pr| pr[:life] <= 0 }
  end

  def update_camera
    if @cam_locked
      target = @stage_def[:boss_arena_x].to_f
      @cam_x += (target - @cam_x) * 0.15
    else
      target = (@px - 110.0).clamp(0.0, (@stage_def[:width] - $cfg[:w]).to_f)
      @cam_x += (target - @cam_x) * 0.16
    end
  end

  def draw
    cls(1)
    bg(@stage_def[:bg], dim: @stage_def[:bg_dim], tint: @stage_def[:bg_tint], scroll_x: @cam_x * 0.35, loop_x: true)

    sh = @fx.shake_offset
    camera((@cam_x + sh[0]).to_i, sh[1].to_i)

    draw_world
    draw_entities
    @fx.draw_world(@cam_x)

    # Reset camera for HUD & overlays
    camera(0, 0)
    @fx.draw_screen_flash
    draw_hud
    draw_message_box if @msg_timer > 0 && !@in_shop
    draw_shop_ui if @in_shop
    draw_end_overlay if @dead || @cleared
  end

  def draw_world
    gy = $cfg[:ground_y]
    w = @stage_def[:width]
    # Ground earth + tiled surface
    rectfill(0, gy, w, 44, @stage_def[:earth_col])
    tx = (@cam_x / 16).to_i - 1
    tx1 = tx + 23
    while tx <= tx1
      spr(:ground_tile, tx * 16, gy) if tx >= 0 && tx * 16 < w
      tx += 1
    end

    # Platforms
    @stage_def[:platforms].each do |pl|
      px = pl[:x]
      while px < pl[:x] + pl[:w]
        spr(:platform_tile, px, pl[:y])
        px += 16
      end
    end

    # Sword Pedestal (Stage 1 before pickup)
    if !@has_sword && @sword_pedestal_x
      sx = @sword_pedestal_x - 8
      sy = gy - 16
      # Golden aura beacon
      blend(:add)
      circfill(@sword_pedestal_x, gy - 10, 10 + sin(@frame * 0.12) * 2.5, 10, 0.35)
      blend(:normal)
      spr(:sword_pedestal, sx, sy)
      if (@frame % 40) < 30
        print_text("GET!", @sword_pedestal_x, gy - 28, 10, 8, 1.0, :center, 0)
      end
    end

    # Shop building
    if @stage_def[:shop_x]
      shx = @stage_def[:shop_x]
      spr(:shop, shx, gy - 32)
      if (@px - (shx + 16)).abs < 36 && !@boss_active
        print_text("↑:お店", shx + 16, gy - 42, 10, 8, 1.0, :center, 0)
      end
    end

    # Boss arena sign
    bax = @stage_def[:boss_arena_x]
    if !@boss_active && !@boss_defeated && bax >= @cam_x + 20 && bax <= @cam_x + 300
      rectfill(bax - 2, gy - 20, 4, 20, 4)
      rectfill(bax - 10, gy - 26, 20, 10, 8)
      print_text("BOSS", bax, gy - 25, 7, 8, 1.0, :center)
    end
  end

  def draw_entities
    # Diamonds
    @diamonds_list.each do |dm|
      next if dm[:got]
      by = dm[:y] + sin(@frame * 0.12 + dm[:bob]) * 2.0
      spr(:diamond, dm[:x] - 4, by - 4)
    end

    # Road enemies
    @enemies.each do |e|
      pal_id = e[:hurt_t] > 0 ? nil : (e[:kind] == :futabi ? 3 : 0)
      if e[:kind] == :slime
        sp = spr_id(:slime, (@frame / 14) % 2)
        spr(sp, e[:x] - 8, e[:y], e[:dir] > 0)
      else
        sp = spr_id(:futabi_small, e[:warn_t] > 0 ? 1 : ((@frame / 12) % 2))
        spr(sp, e[:x] - 8, e[:y], e[:dir] > 0, pal_id)
        if e[:warn_t] > 0
          blend(:add)
          circfill(e[:x], e[:y] + 2, 4 + (24 - e[:warn_t]) * 0.15, 11, 0.7)
          blend(:normal)
        end
      end
    end

    # Tutorial Silk
    if @silk_tut_active
      bob = sin(@frame * 0.1) * 2.0
      spr(spr_id(:silk_float, (@frame / 10) % 2), @silk_x - 8, @silk_y + bob, @px < @silk_x)
      # Small HP bar above Silk
      rectfill(@silk_x - 12, @silk_y - 8, 24, 3, 0)
      w = (24.0 * @silk_tut_hp / $cfg[:silk_tut_hp]).to_i.clamp(0, 24)
      rectfill(@silk_x - 12, @silk_y - 8, w, 3, 14)
    end

    # Giant Futabi Boss
    if @boss_active && !@boss_defeated
      if @boss_transforming
        # Grow animation from small Futabi (scale 1.0 -> 3.0)
        prog = 1.0 - (@boss_transform_t.to_f / 76.0)
        sc = 1.0 + prog * 2.0
        spr_ext(:futabi_small, @boss_x + 24, $cfg[:ground_y] - 8 * sc, 0, sc, sc, false, false, 3)
        blend(:add)
        circfill(@boss_x + 24, $cfg[:ground_y] - 18, 12 + prog * 20, 11, 0.35)
        blend(:normal)
      else
        flip = @boss_dir > 0
        # Body (flashes grey on clank)
        if @boss_body_flash > 0 && (@boss_body_flash % 2) == 0
          pal(12, 6)
          spr(:futabi_giant, @boss_x, @boss_y, flip)
          pal()
        else
          spr(:futabi_giant, @boss_x, @boss_y, flip)
        end

        # Independent Two-Leaf Weakpoint on head!
        leaf_bob = (sin(@frame * 0.16) * 1.5).to_i
        lx = @boss_x + 16
        ly = @boss_y - 14 + leaf_bob
        if @boss_leaf_flash > 0 && (@boss_leaf_flash % 2) == 0
          blend(:add)
          circfill(lx + 8, ly + 8, 11, 10, 0.7)
          blend(:normal)
        end
        spr(:futabi_leaf, lx, ly, flip)
        # Pulsing weakpoint callout on Stage 1 so players immediately read the Two-Leaf gimmick
        if @stage_num == 1 && @weak_hits < 2 && (@frame % 36) < 28 && (lx + 8) >= @cam_x + 28 && (lx + 8) <= @cam_x + 292
          print_text("▼二葉!", lx + 8, ly - 10, 10, 8, 1.0, :center, 0)
        end

        # Telegraph glow when charging head beam
        if @boss_state == :beam_warn
          blend(:add)
          circfill(@boss_x + 24, @boss_y + 10, 8 + sin(@frame * 0.5) * 3, 11, 0.65)
          blend(:normal)
        end
      end
    end

    # Active Silk Buddy Summon FX
    if @silk_fx_timer > 0
      if @silk_fx_kind == :laser
        spr(:silk_cast, @silk_fx_x - 8, @silk_fx_y - 8, false)
        blend(:add)
        t = @silk_fx_timer / 55.0
        rectfill(@silk_fx_x + 6, @silk_laser_y - 10 * t, 310, 20 * t, 14, 0.65)
        rectfill(@silk_fx_x + 6, @silk_laser_y - 4 * t, 310, 8 * t, 7, 0.9)
        blend(:normal)
      elsif @silk_fx_kind == :heal
        spr(:silk_cast, @silk_fx_x - 8, @silk_fx_y - 8, @px < @silk_fx_x)
        blend(:add)
        circ(@px, @py - 10, 14 + (65 - @silk_fx_timer) * 0.25, 11, 0.7)
        blend(:normal)
      else
        spr(:silk_hint, @silk_fx_x - 8, @silk_fx_y - 8, @px < @silk_fx_x)
      end
    end

    # Projectiles
    @projectiles.each do |pr|
      blend(:add)
      circfill(pr[:x], pr[:y], pr[:r] + 2, pr[:col], 0.45)
      blend(:normal)
      circfill(pr[:x], pr[:y], pr[:r], pr[:col])
      circfill(pr[:x], pr[:y], (pr[:r] - 2).clamp(1, 4), 7)
    end

    # Hiruka (Player)
    draw_hiruka
  end

  def draw_hiruka
    return if @inv_timer > 0 && ((@inv_timer / 4) % 2) == 0

    chanting = @chant_progress > 0
    # Magic circle while chanting Silk
    if chanting
      ratio = @chant_progress.to_f / $cfg[:silk_cast_frames].to_f
      blend(:add)
      circ(@px, @py - 8, 12 + ratio * 6, 14, 0.75)
      circ(@px, @py - 8, 8 + sin(@frame * 0.3) * 2, 10, 0.6)
      blend(:normal)
      # Overhead chant gauge
      rectfill(@px - 14, @py - 26, 28, 4, 0)
      rectfill(@px - 14, @py - 26, (28 * ratio).to_i, 4, 14)
      rect(@px - 14, @py - 26, 28, 4, 7)
    end

    sp = if chanting
           :hiruka_chant
         elsif @slash_timer > 0
           :hiruka_slash
         elsif !@grounded
           :hiruka_jump
         elsif @vx.abs > 0.1
           spr_id(:hiruka_walk, (@frame / 7) % 2)
         else
           spr_id(:hiruka_idle, (@frame / 20) % 2)
         end

    spr(sp, @px - 8, @py - 16, @facing < 0)
  end

  def draw_hud
    # Top HUD bar
    rectfill(0, 0, 320, 24, 0, 0.72)
    line(0, 24, 320, 24, 13, 1)

    # HP bar + heart
    spr(:heart, 5, 4)
    rectfill(16, 5, 68, 7, 2)
    hp_w = (68.0 * @hp / @max_hp).to_i.clamp(0, 68)
    hp_col = @hp <= ($cfg[:max_hp] * $cfg[:silk_pinch_hp_ratio]).to_i ? 8 : 11
    rectfill(16, 5, hp_w, 7, hp_col)
    rect(16, 5, 68, 7, 7)
    print_text("#{@hp}/#{@max_hp}", 18, 14, 7, 8)

    # Sword Level & Diamonds
    sw_txt = @has_sword ? "剣Lv#{@sword_lv}" : "素手"
    print_text(sw_txt, 94, 4, $sword_colors[@sword_lv], 8)
    spr(:diamond, 94, 14)
    print_text("x#{@diamonds}", 104, 14, 12, 8)

    # Silk Charges
    if @silk_unlocked
      print_text("SILK", 142, 4, 14, 8)
      $cfg[:silk_max_charges].times do |i|
        if i < @silk_charges
          spr(:silk_icon, 142 + i * 10, 13)
        else
          rect(143 + i * 10, 14, 6, 6, 5)
        end
      end
    else
      print_text("ST#{@stage_num}", 146, 8, 6, 8)
    end

    # Score & Stage
    print_text("ST#{@stage_num} SCORE:#{@score}", 314, 4, 10, 8, 1.0, :right)
    if @demo_mode
      print_text("[DEMO:左上タップで戻る]", 314, 14, 14, 8, 1.0, :right)
    else
      print_text("Z+X長押し:シルク", 314, 14, 6, 8, 1.0, :right) if @silk_unlocked
    end

    # Boss HP Bar (when boss active)
    if @boss_active && !@boss_defeated
      rectfill(40, 28, 240, 14, 0, 0.78)
      rect(40, 28, 240, 14, 8)
      bw = (236.0 * @boss_hp / @boss_max_hp).to_i.clamp(0, 236)
      rectfill(42, 30, bw, 10, 8)
      print_text("#{@stage_def[:boss_name]} #{@boss_hp}/#{@boss_max_hp}", 160, 31, 7, 8, 1.0, :center, 0)
    end
  end

  def draw_message_box
    rectfill(8, 202, 304, 34, 1, 0.90)
    rect(8, 202, 304, 34, 7, 2)
    spk = @msg_speaker || "メモ"
    spk_col = spk == "シルク" ? 14 : 10
    print_text("【#{spk}】", 14, 206, spk_col, 8)
    print_text(@msg_text, 14, 218, 7, 8)
  end

  def draw_shop_ui
    rectfill(36, 44, 248, 148, 1, 0.94)
    rect(36, 44, 248, 148, 10, 2)
    print_text("旅の鍛冶屋＆道具店 (ダイヤ: #{@diamonds})", 160, 52, 10, 8, 1.0, :center, 0)

    next_cost = sword_next_cost(@sword_lv)
    sw_item = next_cost ? "剣を鍛える→#{$sword_names[@sword_lv + 1]} (#{next_cost}💎)" : "剣は最大強化済み (MAX)"
    items = [
      sw_item,
      "体力回復 +50HP (#{$cfg[:silk_shop_heal_cost]}💎)",
      "シルク魔力補充 MAX (#{$cfg[:silk_shop_refill_cost]}💎)",
      "お店を出る (X/←)"
    ]
    items.each_with_index do |label, idx|
      y = 74 + idx * 22
      sel = (idx == @shop_cursor)
      rectfill(46, y - 2, 228, 18, 13, 0.55) if sel
      col = sel ? 10 : 7
      prefix = sel ? "▶ " : "  "
      print_text("#{prefix}#{label}", 52, y + 3, col, 8)
    end

    if @shop_msg_t > 0 && @shop_msg
      print_text(@shop_msg, 160, 166, 11, 8, 1.0, :center, 0)
    else
      print_text("↑↓:選択  Z(1):購入  X(2):出る", 160, 174, 6, 8, 1.0, :center)
    end
  end

  def draw_end_overlay
    rectfill(36, 58, 248, 124, 0, 0.88)
    border = @cleared ? 10 : 8
    rect(36, 58, 248, 124, border, 2)
    if @cleared
      print_text("旅の完全クリア！", 160, 68, 10, 16, 1.0, :center, 0)
      print_text("魔女シルクとヒルカの冒険は続く…", 160, 92, 14, 8, 1.0, :center)
    else
      print_text("GAME OVER", 160, 68, 8, 16, 1.0, :center, 0)
      print_text("剣を鍛え、二葉を狙ってリベンジだ！", 160, 92, 7, 8, 1.0, :center)
    end
    print_text("SCORE: #{@score}  SWD:Lv#{@sword_lv}  WEAK:#{@weak_hits}", 160, 112, 7, 8, 1.0, :center)
    print_text("TIME: #{fmt_time(@total_frames)}  STAGE: #{@stage_num}/3", 160, 126, 12, 8, 1.0, :center)
    if @medal_rank > 0
      print_text("EARNED: #{medal_label(@medal_rank)}", 160, 142, medal_color(@medal_rank), 8, 1.0, :center, 0)
    end
    print_text("PRESS Z / TAP TO TITLE", 160, 162, 10, 8, 1.0, :center)
  end
end

# ==============================================================================
# Verification Hooks (Phase 7 Standard: 1-arg scene)
# ==============================================================================
def uk_verify_once(_scene)
  # 1. Verify all 3 stages layout & ordering invariants
  $stages.each do |st|
    raise "Stage #{st[:id]} width too small" if st[:width] < 640
    if st[:sword_x] && st[:shop_x]
      raise "Stage #{st[:id]} sword must be before shop" unless st[:sword_x] < st[:shop_x]
    end
    if st[:shop_x] && st[:silk_tut_x]
      raise "Stage #{st[:id]} shop must be before silk_tut" unless st[:shop_x] < st[:silk_tut_x]
    end
    if st[:shop_x]
      raise "Stage #{st[:id]} shop must be before boss arena" unless st[:shop_x] < st[:boss_arena_x]
    end
    raise "Stage #{st[:id]} boss_spawn out of arena" if st[:boss_spawn_x] < st[:boss_arena_x] || st[:boss_spawn_x] > st[:width] - 32
  end

  # 2. Physics Reachability Invariant:
  # Verify Hiruka's jump-slash can reliably reach Giant Futabi's Two-Leaf weakpoint!
  # Giant Futabi sits at boss_y = ground_y - 48.
  # Leaf weakpoint hitbox is [boss_y - 15 .. boss_y + 5], i.e., ground_y - 63 .. ground_y - 43.
  # At jump apex, Hiruka's foot py = ground_y - hiruka_max_jump_rise,
  # and slash vertical range is [py - 26 .. py + 2].
  rise = hiruka_max_jump_rise
  gy = $cfg[:ground_y].to_f
  slash_top_at_apex = (gy - rise) - 26.0
  leaf_bottom = (gy - 48.0) + 5.0
  if slash_top_at_apex > leaf_bottom - 12.0
    raise "Giant Futabi leaf weakpoint unreachable! slash_top=#{slash_top_at_apex}, leaf_bottom=#{leaf_bottom}"
  end

  # Also verify ground standing slash CANNOT hit the leaf (forces jump-slash!)
  standing_slash_top = gy - 26.0
  if standing_slash_top <= leaf_bottom
    raise "Standing slash should not reach Giant Futabi leaf weakpoint! standing_top=#{standing_slash_top}, leaf_bottom=#{leaf_bottom}"
  end

  # 3. Medal evaluation rules
  raise "Medal none failed" unless evaluate_medal(false, 1000, 100, 100) == 0
  raise "Medal bronze failed" unless evaluate_medal(true, 12000, 20, 100) == 1
  raise "Medal silver failed" unless evaluate_medal(true, 9000, 30, 100) == 2
  raise "Medal gold (time) failed" unless evaluate_medal(true, 6000, 20, 100) == 3
  raise "Medal gold (hp) failed" unless evaluate_medal(true, 12000, 80, 100) == 3

  true
end

def uk_verify(scene)
  return true unless scene.is_a?(GameScene)
  raise "Invalid HP: #{scene.hp}" if scene.hp < 0 || scene.hp > scene.max_hp
  raise "Invalid sword_lv: #{scene.sword_lv}" if scene.sword_lv < 1 || scene.sword_lv > 4
  raise "Invalid silk_charges: #{scene.silk_charges}" if scene.silk_charges < 0
  w = scene.stage_def[:width]
  raise "Hiruka out of X bounds: #{scene.px}" if scene.px < -16 || scene.px > w + 16
  raise "Hiruka out of Y bounds: #{scene.py}" if scene.py < -64 || scene.py > 260
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  {
    score: scene.score,
    hits: scene.hits,
    kills: scene.kills,
    weak_hits: scene.weak_hits,
    body_hits: scene.body_hits,
    silk_uses: scene.silk_uses,
    silk_hints: scene.silk_hints,
    sword_lv: scene.sword_lv,
    diamonds: scene.diamonds,
    stage_reached: scene.stage_num,
    cleared: scene.cleared ? 1 : 0
  }
end

# ==============================================================================
# Entry Point
# ==============================================================================
run($cfg[:scene] == :play ? GameScene.new($cfg[:stage], $cfg[:phase], $cfg[:bot]) : TitleScene.new)

__END__
# ==============================================================================
# Custom Palettes (@PALETTE 1..3)
# ==============================================================================
@PALETTE 1
1: #161428
4: #A0522D
6: #B8C4D8
7: #FFF8F0
9: #D98A1C
A: #FFD94A
C: #3498DB
D: #1F5FA8
F: #FFD0B0

@PALETTE 2
1: #181028
2: #582078
6: #C8C0E0
7: #F8F4FF
A: #FFE048
D: #9048C8
E: #FF88CC
F: #FFE0C8

@PALETTE 3
1: #12182C
3: #0C9030
6: #D0D8E8
7: #FFFFFF
9: #FF9020
A: #FFD840
B: #28E850
C: #2C4888
D: #4870B8
E: #A8FF68

# ==============================================================================
# Hero Sprites: Hiruka (16x16 pal:1)
# ==============================================================================
@SPRITE :hiruka_idle 16x16 pal:1
.....111111.....
....1AAAAAA1....
...1AA9AA9AA1...
...1A1FFFF1A1...
...1FF1FF1FF1...
....1FFFFFF1....
....11CCCC11....
...1CC7CC7CC1...
...1FCCCCCCF1...
....11DDDD11....
.....1D11D1.....
.....141141.....
....111..111....
................
................
................
---
................
.....111111.....
....1AAAAAA1....
...1AA9AA9AA1...
...1A1FFFF1A1...
...1FF1FF1FF1...
....1FFFFFF1....
....11CCCC11....
...1CC7CC7CC1...
...1FCCCCCCF1...
....11DDDD11....
.....1D11D1.....
....11411411....
................
................
................

@SPRITE :hiruka_walk 16x16 pal:1
.....111111.....
....1AAAAAA1....
...1AA9AA9AA1...
...1A1FFFF1A1...
...1FF1FF1FF1...
....1FFFFFF1....
....11CCCC11....
...1CC7CC7CC1...
..1FFCCCCCCF1...
....11DDDD11....
....1D1..1D1....
...141....141...
...11......11...
................
................
................
---
.....111111.....
....1AAAAAA1....
...1AA9AA9AA1...
...1A1FFFF1A1...
...1FF1FF1FF1...
....1FFFFFF1....
....11CCCC11....
...1CC7CC7CC1...
...1FCCCCCCFF1..
....11DDDD11....
.....1D11D1.....
.....141141.....
....11....11....
................
................
................

@SPRITE :hiruka_jump 16x16 pal:1
.....111111.....
....1AAAAAA1....
...1AA9AA9AA1...
...1A1FFFF1A1...
...1FF1FF1FF1...
...11FFFFFF11...
..1FF1CCCC1FF1..
..11.1C77C1.11..
.....1DDDD1.....
....1D1..1D1....
....141..141....
....11....11....
................
................
................
................

@SPRITE :hiruka_slash 16x16 pal:1
....111111......
...1AAAAAA1..11.
..1AA9AA9AA11671
..1A1FFFF1A1671.
..1FF1FF1FF161..
...1FFFFFF141...
...11CCCC1FF1...
..1CC7CC7CC1....
...11DDDD11.....
....1D1.1D1.....
...141...141....
...11.....11....
................
................
................
................

@SPRITE :hiruka_chant 16x16 pal:1
..11.111111.11..
.1F11AAAAAA11F1.
.1F1AA9AA9AA1F1.
..11A1FFFF1A11..
...1FF1FF1FF1...
....1FFFFFF1....
....11CCCC11....
....1CC77CC1....
....1CCCCCC1....
....11DDDD11....
.....1D11D1.....
.....141141.....
....111..111....
................
................
................

# ==============================================================================
# Witch Silk Sprites (16x16 pal:2)
# ==============================================================================
@SPRITE :silk_float 16x16 pal:2
.......11.......
......1221......
.....12DD21.....
....12DDDD21....
..1112AAAA2111..
.12222222222221.
...177FFFF771...
...17F1FF1F71...
....17FFFF71....
...122DDDD221...
..12D2E22E2D21..
..1222DDDD2221..
...1122DD2211...
.....11..11.....
................
................
---
.......11.......
......1221......
.....12DD21.....
....12DDDD21....
..1112AAAA2111..
.12222222222221.
...177FFFF771...
...17F1FF1F71...
....17FFFF71....
..1222DDDD2221..
.12DD2E22E2DD21.
..1222DDDD2221..
....11222211....
................
................
................

@SPRITE :silk_cast 16x16 pal:2
.......11....1A1
......1221..1A7A
.....12DD21..1A1
....12DDDD21.11.
..1112AAAA21121.
.1222222222221..
...177FFFF771...
...17F1FF1F71...
....17FFFF71....
...122DDDD22F1..
..12D2E22E2D1...
..1222DDDD221...
...1122DD2211...
................
................
................

@SPRITE :silk_hint 16x16 pal:2
.......11.......
......1221......
.....12DD21.....
....12DDDD21....
..1112AAAA2111..
.12222222222221.
...177FFFF771...
...17FEFFEF71...
....17F11F71....
...122DDDD221...
..1F22E22E22F1..
...112DDDD211...
....11222211....
................
................
................

# ==============================================================================
# Futabi (Small 16x16 & Giant Boss 48x48 + Independent Two-Leaf Weakpoint 16x16)
# ==============================================================================
@SPRITE :futabi_small 16x16 pal:3
....11....11....
...1BB1..1BB1...
...1B3B11B3B1...
....11133111....
...11CCCCCC11...
..1CCDDDDDDCC1..
..1CD177771DC1..
..1CD779977DC1..
..1CD77AA77DC1..
..1CC777777CC1..
..1C17777771C1..
...1C776677C1...
....11111111....
....19911991....
....111..111....
................
---
...11......11...
..1EB1....1BE1..
...1BB1111BB1...
....11E33E11....
...11CCCCCC11...
..1CCDDDDDDCC1..
..1CD177771DC1..
..1CD77AA77DC1..
..1CD779977DC1..
..1CC777777CC1..
..1C17777771C1..
...1C776677C1...
....11111111....
...1991..1991...
...111....111...
................

@SPRITE :futabi_leaf 16x16 pal:3
................
..111......111..
.1EEB1....1BEE1.
1EEBBB1..1BBBEE1
1EBBBB1..1BBBBE1
.1BB3BB11BB3BB1.
..1BB3B11B3BB1..
...113B11B311...
.....131131.....
......1331......
......1331......
......1331......
.....113311.....
.....111111.....
................
................

@SPRITE :futabi_giant 48x48 pal:3
................1111111111111111................
.............111CCCCCCCCCCCCCCCC111.............
...........11CCDDDDDDDDDDDDDDDDDDCC11...........
.........11CDDDDDDDDDDDDDDDDDDDDDDDDC11.........
........1CDDDDDDDDDDDDDDDDDDDDDDDDDDDDDC........
.......1CDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDC.......
......1CDDDDDD11111111111111111111DDDDDDDC......
.....1CDDDDD117777777777777777777711DDDDDDC.....
.....1CDDDD17777777777777777777777771DDDDDC.....
....1CDDDD1777777777777777777777777771DDDDC1....
....1CDDD177771117777777777777711177771DDDC1....
...1CDDDD177717111777777777777171117771DDDDC1...
...1CDDDD177711111777777777777111117771DDDDC1...
...1CDDDD177771117777111111777711177771DDDDC1...
...1CDDDD177777777771AAAAAA177777777771DDDDC1...
..1CCDDDD17777777771AAAAAAAA17777777771DDDDCC1..
..1CDDDDD1777777771AA999999AA1777777771DDDDDC1..
..1CDDDDD177777777719999999917777777771DDDDDC1..
.1CCDDDDDD1777777777119999117777777771DDDDDDCC1.
.1CDDDDDDD1777777777771111777777777771DDDDDDDC1.
.1CDDDDDDDD17777777777777777777777771DDDDDDDDC1.
1CCDDDDDDDD17777777777777777777777771DDDDDDDDCC1
1CDDDD11DDD17777777777777777777777771DDD11DDDDC1
1CDDD11CDDD17777777777777777777777771DDDC11DDDC1
1CDDD1CCDDD17777777777777777777777771DDDCC1DDDC1
1CDDD1CCDDD17777777777777777777777771DDDCC1DDDC1
1CDDD1CCDDD17777777777777777777777771DDDCC1DDDC1
1CDDD1CCDDD17777777777777777777777771DDDCC1DDDC1
1CDDD1CCDDD16777777777777777777777761DDDCC1DDDC1
1CCDD1CCDDD16677777777777777777777661DDDCC1DDCC1
.1CDD1CCDDD16667777777777777777776661DDDCC1DDC1.
.1CCC1CCDDDD166677777777777777776661DDDDCC1CCC1.
..111.1CDDDD166667777777777777766661DDDDC1.111..
......1CCDDDD1666667777777777666661DDDDCC1......
.......1CDDDDD16666666666666666661DDDDDC1.......
.......1CCDDDDD116666666666666611DDDDDCC1.......
........1CCDDDDDD11116666661111DDDDDDCC1........
.........11CCDDDDDDDD111111DDDDDDDDCC11.........
...........11CCCCCCCCCCCCCCCCCCCCCC11...........
.............11111CCCCCCCCCCCC11111.............
..............19991111111111119991..............
.............19AAA91........19AAA91.............
............199999991......199999991............
...........1999999991......1999999991...........
...........1111111111......1111111111...........
................................................
................................................
................................................

# ==============================================================================
# Fast Sprites (pal:0): Pedestal Sword, Diamond, Shop, Slime, Tiles, HUD Icons
# ==============================================================================
@SPRITE :sword_pedestal 16x16
.......00.......
......0770......
......0670......
......0670......
......0670......
......0670......
.....00AA00.....
....0AA99AA0....
.....004400.....
......0440......
....00055000....
...0566556650...
..055555555550..
..000000000000..
................
................

@SPRITE :diamond 8x8
...00...
..0C70..
.0CC7C0.
0CC77CC0
0CCCCCC0
.0CCCC0.
..0CC0..
...00...

@SPRITE :heart 8x8
.00..00.
08800880
08788880
08888880
.088880.
..0880..
...00...
........

@SPRITE :silk_icon 8x8
...00...
..0220..
.02DD20.
002AA200
02222220
..0EE0..
...00...
........

@SPRITE :slime 16x16
................
................
.....000000.....
...00BBBBBB00...
..0BB77BBBBBB0..
.0BBB7BBBBBBBB0.
.0BBB0BBBB0BBB0.
.0BBB0BBBB0BBB0.
.0BBBBBBBBBBBB0.
..033BBBBBB330..
...0000000000...
................
................
................
................
................
---
................
................
................
....00000000....
..00BBBBBBBB00..
.0BB77BBBBBBBB0.
0BBBB0BBBB0BBBB0
0BBBB0BBBB0BBBB0
0BBBBBBBBBBBBBB0
.033BBBBBBBB330.
..000000000000..
................
................
................
................
................

@SPRITE :shop 32x32
......00000000000000000000......
....008888777788887777888800....
...08888887777888877778888880...
..0888888877778888777788888880..
.088888888777788887777888888880.
.000000000000000000000000000000.
..0444444444444444444444444440..
..0444999999999999999999994440..
..0449900000000000000000099440..
..044990AA77AA77AA77AA77099440..
..044990A0770A770A770A77099440..
..0449900000000000000000099440..
..0444444444444444444444444440..
..0444000000000440000000004440..
..04440CCCCCC04440444444404440..
..04440C77CCC04440444444404440..
..04440C7CCCC0444044444A404440..
..04440CCCCCC04440444444404440..
..0444000000004440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0444444444444440444444404440..
..0555555555555555555555555550..
.055666666666666666666666666550.
.055555555555555555555555555550.
.000000000000000000000000000000.

@SPRITE :ground_tile 16x16
BBBBBBBBBBBBBBBB
B3BBBB3BBBB3BBBB
3333333333333333
4434444344443444
4444444444444444
4544444444544444
4444445444444444
4444444444444444
4445444444445444
4444444444444444
4444444454444444
4544444444444444
4444444444444444
4444544444444544
4444444444444444
4444444444444444

@SPRITE :platform_tile 16x16
0000000000000000
9999999999999999
4449444444494444
4444444444444444
0000000000000000
.0440......0440.
.0440......0440.
..00........00..
................
................
................
................
................
................
................
................

# ==============================================================================
# Sound Effects (@SFX) & 4ch Personalized BGM (@MUSIC)
# ==============================================================================
@SFX :ui_ok
wave:triangle freq:523->784 dur:0.09 env:decay vol:0.65

@SFX :sword_get
wave=pulse12 speed=2 c5 e5 g5 b5 c6:fade r g5 c6:fade

@SFX :slash
wave:noise freq:1100->340 dur:0.09 env:decay vol:0.55

@SFX :weak_hit
wave=pulse12 speed=1 g5 b5 d6 g6:fade

@SFX :body_clank
wave:square freq:220->140 dur:0.08 env:punch vol:0.50

@SFX :jump
wave:pulse12 freq:250->640 dur:0.13 env:decay vol:0.65

@SFX :diamond
wave=triangle speed=1 e5 b5 e6:fade

@SFX :upgrade
wave=pulse12 speed=2 d5 f#5 a5 d6:fade

@SFX :futabi_beam
wave:saw freq:780->280 dur:0.20 env:decay vol:0.55

@SFX :silk_chant
wave=sine speed=2 g4 b4 d5 g5:fade

@SFX :silk_heal
wave=triangle speed=2 c5 e5 g5 b5 c6:fade

@SFX :silk_laser
wave:phaser freq:980->320->880 dur:0.42 env:attack vol:0.75

@SFX :silk_hint
wave=pulse12 speed=2 e5 c5 g5:fade

@SFX :hurt
wave:noise freq:360->110 dur:0.16 env:punch vol:0.70

@SFX :transform
wave:saw freq:110->340->180 dur:0.55 env:attack vol:0.68

@SFX :stage_clear
wave=pulse12 speed=2 c5 e5 g5 c6 r g5 c6:fade

@SFX :dead
wave=sine speed=3 a4 g4 f4 d4 c4:fade

# Field Journey BGM: 4/4 Bright Celtic-JRPG March (G major, T136, 32 beats = 8 bars x 4 beats exact)
@MUSIC :bgm_field
ch0 wave=pulse12 vol=4 T136 L8 O5 g4 a8 b8 d4 b8 a8 g4 e8 d8 g4 r4 a4 b8 O6 c8 d4 O5 b8 a8 g4 a8 b8 a4 r4 g4 a8 b8 O6 d4 c8 O5 b8 a4 g8 e8 d4 g4 a4 b8 a8 g4 e8 d8 g2 r2
ch1 wave=triangle vol=3 T136 L4 O4 b4 d4 b4 g4 e4 g4 b4 d4 c4 e4 d4 f#4 b4 d4 d4 a4 b4 d4 O5 d4 O4 b4 c4 e4 d4 b4 c4 e4 d4 f#4 b4 d4 g4 r4
ch2 wave=saw vol=4 T136 L4 O3 g4 r4 d4 r4 e4 r4 b4 r4 c4 r4 d4 r4 g4 r4 d4 r4 g4 r4 b4 r4 c4 r4 g4 r4 c4 r4 d4 r4 g4 d4 g4 r4
ch3 wave=noise vol=1 T136 L8 O4 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8

# Boss Battle BGM: 4/4 Heroic Urgent Battle (D minor, T158, 32 beats = 8 bars x 4 beats exact)
@MUSIC :bgm_boss
ch0 wave=saw vol=4 T158 L8 O5 d4 f8 e8 d4 a4 g4 f8 e8 f4 d4 e4 g8 f8 e4 c4 d4 e8 f8 e4 r4 d4 f8 g8 a4 g8 f8 g4 a8 b-8 a4 g4 f4 e8 d8 e4 c#4 d2 r2
ch1 wave=pulse vol=3 T158 L8 O4 a8 f8 a8 f8 a8 f8 a8 f8 g8 e8 g8 e8 f8 d8 f8 d8 g8 e8 g8 e8 g8 e8 g8 e8 f8 d8 f8 d8 e8 c#8 e8 c#8 a8 f8 a8 f8 a8 f8 a8 f8 b-8 g8 b-8 g8 a8 f8 a8 f8 f8 d8 f8 d8 e8 c#8 e8 c#8 d4 f4 a4 r4
ch2 wave=triangle vol=5 T158 L8 O3 d8 d8 r8 d8 d8 d8 r8 d8 c8 c8 r8 c8 O2 b-8 b-8 r8 b-8 O3 c8 c8 r8 c8 c8 c8 r8 c8 O2 b-8 b-8 r8 b-8 a8 a8 r8 a8 O3 d8 d8 r8 d8 d8 d8 r8 d8 O2 g8 g8 r8 g8 a8 a8 r8 a8 b-8 b-8 r8 b-8 a8 a8 r8 a8 O3 d4 O2 a4 O3 d4 r4
ch3 wave=noise vol=2 T158 L8 O4 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8 c8 r8 c8 c8 r8 c8 c8 r8
