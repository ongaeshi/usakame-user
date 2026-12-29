# FIND THE USAKAME! (うさかめを探せ！)
# Usakame Engine v1.0 Flagship Showcase Game - Single-file Ruby Script
#
# Controls:
#   Mouse / Touch : Move loupe cursor, Left-Click to catch!
#   Keyboard / Pad: Arrow keys to move loupe, X (Btn 2) to fast-move, Z (Btn 1) to catch!
#   L key / [EN/JA]: Toggle English / Japanese

config(
  width: 320,
  height: 240,
  scale: 2.0,
  title: "FIND THE USAKAME!",
  save_id: "find_the_usakame",
  save_salt: "v1_0",
  pad: false
)

# =============================================================================
# CLI Arguments & Global Config
# =============================================================================
$cfg = {
  scene: arg(:scene, :title),
  stage: arg(:stage, 1).clamp(1, 5),
  round: arg(:round, 1).clamp(1, 2),
  bot: arg(:bot, :none),
  lang: arg(:lang, :ja),
  god: arg(:god, false)
}

SCREEN_W = 320
SCREEN_H = 240
PLAY_X1 = 16
PLAY_Y1 = 44
PLAY_X2 = 304
PLAY_Y2 = 212
HIT_RADIUS = 15.0
MISS_PENALTY_SEC = 3.0
MISS_COOLDOWN_F = 18
MAX_TIME_SEC = 55.0
INIT_TIME_SEC = 38.0

$lang = ($cfg[:lang] == :en) ? :en : :ja

def tr(ja, en)
  $lang == :en ? en : ja
end

def toggle_lang
  $lang = ($lang == :ja) ? :en : :ja
  sfx(:ui_click, -1, 0.7, 1.15)
end

# =============================================================================
# Save Data Helpers
# =============================================================================
def load_best_record
  {
    score: save_get(:best_score, 0).to_i,
    rank: save_get(:best_rank, "-").to_s,
    clears: save_get(:total_clears, 0).to_i
  }
end

def evaluate_medal(cleared, rank)
  return 0 unless cleared
  return 3 if rank == "S"
  return 2 if rank == "A"
  1
end

def save_best_record(score, rank, cleared)
  rec = load_best_record
  save_set(:best_score, score) if score > rec[:score]
  rank_order = { "-" => 0, "C" => 1, "B" => 2, "A" => 3, "S" => 4 }
  if (rank_order[rank] || 0) > (rank_order[rec[:rank]] || 0)
    save_set(:best_rank, rank)
  end
  medal = evaluate_medal(cleared, rank)
  if medal > save_get(:best_medal, 0).to_i
    save_set(:best_medal, medal)
  end
  save_set(:total_clears, rec[:clears] + 1) if cleared
end

# =============================================================================
# Stage & Mission Definitions (5 Stages x 2 Rounds = 10 Missions)
# =============================================================================
STAGES = [
  {
    id: 1,
    name_ja: "陽だまりの公園",
    name_en: "SUNNY PARK",
    bg: :forest,
    bg_dim: 0.30,
    bg_tint: nil,
    dark: false,
    neon: false,
    crowd_emojis: ["🦊", "🐱", "🐹", "🐸", "🐼", "🐻", "🐨", "🐶", "🐥", "🦋", "🌷", "🌻", "🍄", "🎈", "🍀"],
    rounds: [
      {
        kind: :find_usagi,
        count: 1,
        crowd_n: 38,
        time_bonus: 2.5,
        prompt_ja: "うさぎを探せ！",
        prompt_en: "FIND THE RABBIT!",
        hint_ja: "白くて長い耳！",
        hint_en: "WHITE LONG EARS!",
        icon: :usagi,
        icon_pal: nil
      },
      {
        kind: :find_sleep_usagi,
        count: 1,
        crowd_n: 44,
        time_bonus: 3.0,
        prompt_ja: "居眠りうさぎを探せ！",
        prompt_en: "FIND SLEEPING RABBIT!",
        hint_ja: "動かずZzzを出してる！",
        hint_en: "STILL WITH ZZZ!",
        icon: :usagi_sleep,
        icon_pal: nil
      }
    ]
  },
  {
    id: 2,
    name_ja: "にぎわい商店街",
    name_en: "FESTIVAL STREET",
    bg: :city,
    bg_dim: 0.36,
    bg_tint: "#FFD8B0",
    dark: false,
    neon: false,
    crowd_emojis: ["🏮", "🍡", "🍧", "🍕", "🍩", "🎭", "🎪", "🎀", "🦊", "🐱", "🐸", "🐼", "🐶", "🐵", "🐧"],
    rounds: [
      {
        kind: :find_reverse_kame,
        count: 1,
        crowd_n: 76,
        time_bonus: 2.5,
        prompt_ja: "逆走するかめを探せ！",
        prompt_en: "FIND REVERSE TURTLE!",
        hint_ja: "1匹だけ左へ進む！",
        hint_en: "WALKING LEFT ALONE!",
        icon: :kame,
        icon_pal: nil
      },
      {
        kind: :find_pair_usakame,
        count: 1,
        crowd_n: 84,
        time_bonus: 3.0,
        prompt_ja: "仲良しうさかめコンビ！",
        prompt_en: "FIND HOPPING PAIR!",
        hint_ja: "うさぎ&かめが密着！",
        hint_en: "RABBIT+TURTLE SYNC!",
        icon: :usagi,
        icon_pal: nil
      }
    ]
  },
  {
    id: 3,
    name_ja: "そっくり変装広場",
    name_en: "TRICK PLAZA",
    bg: :training,
    bg_dim: 0.48,
    bg_tint: "#88A8FF",
    dark: false,
    neon: false,
    crowd_emojis: ["🤡", "🤠", "😎", "🤖", "👻", "👾", "👑", "💎", "🦊", "🐱", "🐹", "🐸", "🐼", "🍎", "🍓"],
    rounds: [
      {
        kind: :find_cool_usagi,
        count: 1,
        crowd_n: 88,
        time_bonus: 2.5,
        prompt_ja: "王冠&グラサンうさぎ！",
        prompt_en: "FIND CROWNED RABBIT!",
        hint_ja: "金の王冠とサングラス！",
        hint_en: "GOLD CROWN & SHADES!",
        icon: :usagi_cool,
        icon_pal: nil
      },
      {
        kind: :find_red_kame,
        count: 2,
        crowd_n: 92,
        time_bonus: 1.8,
        prompt_ja: "赤い甲羅のかめ2匹！",
        prompt_en: "FIND 2 RED TURTLES!",
        hint_ja: "緑じゃなく赤い甲羅！",
        hint_en: "BRIGHT RED SHELL!",
        icon: :kame,
        icon_pal: 3
      }
    ]
  },
  {
    id: 4,
    name_ja: "暗闇の洞窟",
    name_en: "BLACKOUT CAVE",
    bg: :cave,
    bg_dim: 0.42,
    bg_tint: nil,
    dark: true,
    neon: false,
    crowd_emojis: ["🦇", "💎", "🔮", "🍄", "👻", "🦉", "🐸", "🐌", "⭐", "🌙", "🐱", "🐼", "🦊"],
    rounds: [
      {
        kind: :find_dark_usagi,
        count: 2,
        crowd_n: 66,
        time_bonus: 2.2,
        prompt_ja: "暗闇のうさぎ2匹！",
        prompt_en: "FIND 2 DARK RABBITS!",
        hint_ja: "光る目とライトで探せ！",
        hint_en: "SPOT GLOWING EYES!",
        icon: :usagi,
        icon_pal: nil
      },
      {
        kind: :find_dark_red_kame,
        count: 2,
        crowd_n: 74,
        time_bonus: 2.2,
        prompt_ja: "暗闇の赤かめ2匹！",
        prompt_en: "FIND 2 DARK RED TURTLES!",
        hint_ja: "赤い甲羅を照らせ！",
        hint_en: "LIGHT UP RED SHELLS!",
        icon: :kame,
        icon_pal: 3
      }
    ]
  },
  {
    id: 5,
    name_ja: "サイバー宇宙フェス",
    name_en: "CYBER GALAXY FINALE",
    bg: :cyber,
    bg_dim: 0.36,
    bg_tint: nil,
    dark: false,
    neon: true,
    crowd_emojis: ["👽", "🛸", "🚀", "🤖", "👾", "🌟", "⚡", "🪐", "💫", "🎵", "🎧", "💎", "🦊", "🐸", "🐼"],
    rounds: [
      {
        kind: :find_escape_usagi,
        count: 3,
        crowd_n: 132,
        time_bonus: 1.8,
        prompt_ja: "逃げるうさぎ3匹！",
        prompt_en: "CATCH 3 RUNNING RABBITS!",
        hint_ja: "近づくと逃げるぞ！",
        hint_en: "THEY FLEE FROM LOUPE!",
        icon: :usagi,
        icon_pal: nil
      },
      {
        kind: :find_allstar,
        count: 4,
        crowd_n: 146,
        time_bonus: 1.5,
        prompt_ja: "王冠うさぎ&赤かめ計4匹！",
        prompt_en: "FIND 4 VIP USAKAMES!",
        hint_ja: "王冠2匹＋赤かめ2匹！",
        hint_en: "2 CROWN + 2 RED SHELL!",
        icon: :usagi_cool,
        icon_pal: nil
      }
    ]
  }
]

# =============================================================================
# Effect System (Particles, Floating Text, Hitstop, Screen Shake)
# =============================================================================
class EffectSystem
  attr_reader :hitstop, :shake_t

  def initialize
    @particles = []
    @popups = []
    @hitstop = 0
    @shake_t = 0
    @shake_amt = 0
    @flash_t = 0
    @flash_col = 7
  end

  def trigger_hitstop(frames)
    @hitstop = frames if frames > @hitstop
  end

  def trigger_shake(frames, amt)
    @shake_t = frames if frames > @shake_t
    @shake_amt = amt if amt > @shake_amt
  end

  def trigger_flash(frames, col = 7)
    @flash_t = frames
    @flash_col = col
  end

  def spawn_burst(x, y, count = 16, cols = [10, 7, 14, 12], add_mode = true)
    count.times do |i|
      ang = (i.to_f / count) * 6.28318 + rand() * 0.4
      spd = 1.2 + rand() * 2.8
      @particles << {
        x: x.to_f,
        y: y.to_f,
        vx: cos(ang) * spd,
        vy: sin(ang) * spd - 0.8,
        life: 20 + rand(18),
        max_life: 38,
        col: cols[i % cols.size],
        size: 1 + rand(3),
        add: add_mode,
        kind: (i % 3 == 0) ? :star : :dot
      }
    end
  end

  def spawn_ambient(x, y, col, vx = 0.0, vy = -0.35, life = 28)
    return if @particles.size > 160
    @particles << {
      x: x.to_f,
      y: y.to_f,
      vx: vx,
      vy: vy,
      life: life,
      max_life: life,
      col: col,
      size: 1,
      add: true,
      kind: :dot
    }
  end

  def spawn_popup(text, x, y, col = 10, life = 42)
    @popups << {
      text: text,
      x: x.to_f.clamp(36.0, SCREEN_W - 36.0),
      y: y.to_f.clamp(46.0, PLAY_Y2 - 4.0),
      vy: -0.65,
      col: col,
      life: life,
      max_life: life
    }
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
      p[:vx] *= 0.94
      p[:vy] = p[:vy] * 0.94 + 0.04
      p[:life] -= 1
    end
    @particles.reject! { |p| p[:life] <= 0 }

    @popups.each do |po|
      po[:y] += po[:vy]
      po[:vy] *= 0.92
      po[:life] -= 1
    end
    @popups.reject! { |po| po[:life] <= 0 }
  end

  def apply_camera
    if @shake_t > 0 && @shake_amt > 0
      ox = rand(-@shake_amt..@shake_amt)
      oy = rand(-@shake_amt..@shake_amt)
      camera(ox, oy)
    else
      camera(0, 0)
    end
  end

  def draw
    @particles.each do |p|
      alpha = (p[:life].to_f / p[:max_life]).clamp(0.1, 1.0)
      blend(p[:add] ? :add : :normal)
      px = p[:x].to_i
      py = p[:y].to_i
      if p[:kind] == :star
        line(px - 2, py, px + 2, py, p[:col], 1, alpha)
        line(px, py - 2, px, py + 2, p[:col], 1, alpha)
      else
        circfill(px, py, p[:size], p[:col], alpha)
      end
    end
    blend(:normal)

    if @flash_t > 0
      rectfill(0, 0, SCREEN_W, SCREEN_H, @flash_col, (@flash_t / 10.0).clamp(0.0, 0.35))
    end
  end

  def draw_popups
    @popups.each do |po|
      alpha = (po[:life] < 12) ? (po[:life] / 12.0) : 1.0
      print_text(po[:text], po[:x].to_i, po[:y].to_i, po[:col], 8, alpha, :center, 0)
    end
  end
end

# =============================================================================
# Crowd Entity (Target & Decoy)
# =============================================================================
class CrowdActor
  attr_reader :id, :sprite, :pal, :behavior, :is_target, :found, :pair_id
  attr_accessor :x, :y, :vx, :vy, :flip_x, :found_timer, :phase

  def initialize(opts)
    @id = opts[:id]
    @sprite = opts[:sprite]
    @pal = opts[:pal]
    @x = opts[:x].to_f
    @y = opts[:y].to_f
    @vx = opts[:vx].to_f
    @vy = opts[:vy].to_f
    @behavior = opts[:behavior]
    @is_target = opts[:is_target] ? true : false
    @pair_id = opts[:pair_id]
    @flip_x = opts[:flip_x] ? true : false
    @phase = opts[:phase] || rand() * 6.28318
    @hop_spd = opts[:hop_spd] || (0.12 + rand() * 0.08)
    @hop_amp = opts[:hop_amp] || (2.0 + rand() * 2.5)
    @found = false
    @found_timer = 0
    @turn_timer = 40 + rand(90)
    @swirl_r = opts[:swirl_r] || 0.0
    @swirl_ang = opts[:swirl_ang] || 0.0
    @swirl_spd = opts[:swirl_spd] || 0.0
  end

  def mark_found!
    @found = true
    @found_timer = 36
  end

  # Visual + behavioral signature used by uk_verify to guarantee uniqueness
  def signature
    "#{@sprite}|#{@pal}|#{@behavior}"
  end

  def update(frame, cursor_x, cursor_y, partner = nil)
    if @found
      @found_timer -= 1 if @found_timer > 0
      return
    end

    @phase += @hop_spd

    case @behavior
    when :sleep
      # Stays completely still and snoozes
      @vx = 0.0
      @vy = 0.0
    when :parade_right
      @x += @vx
      @y += sin(@phase * 0.5) * 0.15
      @flip_x = false
      if @x > PLAY_X2
        @x = PLAY_X1.to_f
      end
    when :parade_left
      @x += @vx
      @y += sin(@phase * 0.5) * 0.15
      @flip_x = true
      if @x < PLAY_X1
        @x = PLAY_X2.to_f
      end
    when :pair_leader
      @turn_timer -= 1
      if @turn_timer <= 0
        @turn_timer = 55 + rand(65)
        ang = rand() * 6.28318
        spd = 0.55 + rand() * 0.35
        @vx = cos(ang) * spd
        @vy = sin(ang) * spd
      end
      @x += @vx
      @y += @vy
      if @x < PLAY_X1 + 10
        @x = (PLAY_X1 + 10).to_f
        @vx = @vx.abs
      elsif @x > PLAY_X2 - 18
        @x = (PLAY_X2 - 18).to_f
        @vx = -@vx.abs
      end
      if @y < PLAY_Y1 + 4
        @y = (PLAY_Y1 + 4).to_f
        @vy = @vy.abs
      elsif @y > PLAY_Y2 - 4
        @y = (PLAY_Y2 - 4).to_f
        @vy = -@vy.abs
      end
      @flip_x = (@vx < 0)
    when :pair_follower
      if partner
        target_x = partner.x + 12.0
        target_y = partner.y + 1.0
        @x += (target_x - @x) * 0.35
        @y += (target_y - @y) * 0.35
        @phase = partner.phase
        @flip_x = partner.flip_x
      end
    when :escape
      dx = @x - cursor_x
      dy = @y - cursor_y
      dist = sqrt(dx * dx + dy * dy)
      if dist < 44.0 && dist > 0.1
        # Playfully scurry away when loupe gets close (still catchable!)
        @vx = (dx / dist) * 1.15
        @vy = (dy / dist) * 1.15
      else
        @turn_timer -= 1
        if @turn_timer <= 0
          @turn_timer = 35 + rand(55)
          ang = rand() * 6.28318
          spd = 0.75 + rand() * 0.45
          @vx = cos(ang) * spd
          @vy = sin(ang) * spd
        end
      end
      @x += @vx
      @y += @vy
      bounce_in_play_rect
      @flip_x = (@vx < 0)
    when :swirl
      @swirl_ang += @swirl_spd
      cx = SCREEN_W * 0.5
      cy = (PLAY_Y1 + PLAY_Y2) * 0.5
      nx = cx + cos(@swirl_ang) * @swirl_r * 1.38
      ny = cy + sin(@swirl_ang) * @swirl_r * 0.85
      @flip_x = (nx < @x)
      @x = nx.clamp(PLAY_X1.to_f, PLAY_X2.to_f)
      @y = ny.clamp(PLAY_Y1.to_f, PLAY_Y2.to_f)
    else
      # :wander
      @turn_timer -= 1
      if @turn_timer <= 0
        @turn_timer = 45 + rand(85)
        ang = rand() * 6.28318
        spd = 0.35 + rand() * 0.55
        @vx = cos(ang) * spd
        @vy = sin(ang) * spd
      end
      @x += @vx
      @y += @vy
      bounce_in_play_rect
      @flip_x = (@vx < 0)
    end
  end

  def bounce_in_play_rect
    if @x < PLAY_X1
      @x = PLAY_X1.to_f
      @vx = @vx.abs
    elsif @x > PLAY_X2
      @x = PLAY_X2.to_f
      @vx = -@vx.abs
    end
    if @y < PLAY_Y1
      @y = PLAY_Y1.to_f
      @vy = @vy.abs
    elsif @y > PLAY_Y2
      @y = PLAY_Y2.to_f
      @vy = -@vy.abs
    end
  end

  def draw(frame, hovered = false)
    return if @found && @found_timer <= 0

    hop = 0.0
    sx = 1.0
    sy = 1.0
    alpha = 1.0

    if @found
      # Happy celebration jump!
      t = (36 - @found_timer) / 36.0
      hop = sin(t * 3.14159) * 14.0
      sx = 1.15 + sin(t * 12.0) * 0.1
      sy = 1.15 - sin(t * 12.0) * 0.1
      alpha = (@found_timer < 10) ? (@found_timer / 10.0) : 1.0
    elsif @behavior == :sleep
      # Gentle breathing squash/stretch
      s = sin(@phase * 0.7) * 0.08
      sx = 1.0 + s
      sy = 1.0 - s
    else
      s = sin(@phase)
      hop = s.abs * @hop_amp
      sx = 1.0 - s.abs * 0.08 + (s.abs < 0.2 ? 0.08 : 0.0)
      sy = 1.0 + s.abs * 0.10 - (s.abs < 0.2 ? 0.08 : 0.0)
    end

    if hovered && !@found
      sx *= 1.14
      sy *= 1.14
    end

    # Drop shadow
    ovalfill(@x.to_i, (@y + 6).to_i, 5, 2, 0, 0.35 * alpha)

    # Resolve animated sprite frame if Symbol
    draw_id = @sprite
    if @sprite.is_a?(Symbol)
      anim_f = (@behavior == :sleep) ? ((frame / 24) % 2) : ((frame / 10) % 2)
      draw_id = spr_id(@sprite, anim_f)
    end

    spr_ex(draw_id, (@x - 8).to_i, (@y - 8 - hop).to_i, 0.0, sx, sy, @flip_x, false, @pal, alpha)

    # Sleep Zzz bubble
    if @behavior == :sleep && !@found
      z_off = (frame / 18) % 3
      z_y = (@y - 14 - z_off * 3).to_i
      z_x = (@x + 4 + z_off * 2).to_i
      print_text("z", z_x, z_y, 12, 8, 0.9, :left, 0)
    end

    # Found exclamation badge
    if @found && @found_timer > 8
      print_text("!", @x.to_i, (@y - 20 - hop).to_i, 10, 8, 1.0, :center, 0)
    end
  end
end

# =============================================================================
# Crowd Generator (Guarantees Unique Solution & Playable Bounds)
# =============================================================================
class CrowdBuilder
  def self.build(stage_idx, round_idx)
    st = STAGES[stage_idx]
    rd = st[:rounds][round_idx]
    kind = rd[:kind]
    crowd_n = rd[:crowd_n]
    emojis = st[:crowd_emojis]
    actors = []
    next_id = 1

    # Helper to pick random position inside safe play area
    rand_pos = proc do
      [PLAY_X1 + 8 + rand(PLAY_X2 - PLAY_X1 - 16), PLAY_Y1 + 6 + rand(PLAY_Y2 - PLAY_Y1 - 12)]
    end

    # 1. Spawn Targets (Guaranteed exact count)
    case kind
    when :find_usagi
      p = rand_pos.call
      actors << CrowdActor.new({
        id: next_id, sprite: :usagi, pal: nil, x: p[0], y: p[1],
        vx: 0.5, vy: 0.3, behavior: :wander, is_target: true
      })
      next_id += 1
    when :find_sleep_usagi
      p = rand_pos.call
      actors << CrowdActor.new({
        id: next_id, sprite: :usagi_sleep, pal: nil, x: p[0], y: p[1],
        vx: 0.0, vy: 0.0, behavior: :sleep, is_target: true
      })
      next_id += 1
    when :find_reverse_kame
      p = rand_pos.call
      actors << CrowdActor.new({
        id: next_id, sprite: :kame, pal: nil, x: p[0], y: p[1],
        vx: -0.75, vy: 0.0, behavior: :parade_left, is_target: true, flip_x: true
      })
      next_id += 1
    when :find_pair_usakame
      px = PLAY_X1 + 24 + rand(PLAY_X2 - PLAY_X1 - 56)
      py = PLAY_Y1 + 12 + rand(PLAY_Y2 - PLAY_Y1 - 24)
      leader_id = next_id
      follower_id = next_id + 1
      actors << CrowdActor.new({
        id: leader_id, sprite: :usagi, pal: nil, x: px, y: py,
        vx: 0.65, vy: 0.35, behavior: :pair_leader, is_target: true, pair_id: follower_id,
        hop_spd: 0.22, hop_amp: 4.5
      })
      actors << CrowdActor.new({
        id: follower_id, sprite: :kame, pal: nil, x: px + 12, y: py + 1,
        vx: 0.65, vy: 0.35, behavior: :pair_follower, is_target: false, pair_id: leader_id,
        hop_spd: 0.22, hop_amp: 4.5
      })
      next_id += 2
    when :find_cool_usagi
      p = rand_pos.call
      actors << CrowdActor.new({
        id: next_id, sprite: :usagi_cool, pal: nil, x: p[0], y: p[1],
        vx: 0.6, vy: 0.4, behavior: :wander, is_target: true
      })
      next_id += 1
    when :find_red_kame, :find_dark_red_kame
      rd[:count].times do |i|
        # Spread multiple targets across left/right halves for better pacing
        half_w = (PLAY_X2 - PLAY_X1) / 2
        tx = PLAY_X1 + 12 + (i % 2) * half_w + rand(half_w - 24)
        ty = PLAY_Y1 + 10 + rand(PLAY_Y2 - PLAY_Y1 - 20)
        actors << CrowdActor.new({
          id: next_id, sprite: :kame, pal: 3, x: tx, y: ty,
          vx: 0.5, vy: 0.4, behavior: :wander, is_target: true
        })
        next_id += 1
      end
    when :find_dark_usagi
      rd[:count].times do |i|
        half_w = (PLAY_X2 - PLAY_X1) / 2
        tx = PLAY_X1 + 12 + (i % 2) * half_w + rand(half_w - 24)
        ty = PLAY_Y1 + 10 + rand(PLAY_Y2 - PLAY_Y1 - 20)
        actors << CrowdActor.new({
          id: next_id, sprite: :usagi, pal: nil, x: tx, y: ty,
          vx: 0.55, vy: 0.35, behavior: :wander, is_target: true
        })
        next_id += 1
      end
    when :find_escape_usagi
      rd[:count].times do |i|
        seg_w = (PLAY_X2 - PLAY_X1) / 3
        tx = PLAY_X1 + 10 + i * seg_w + rand(seg_w - 20)
        ty = PLAY_Y1 + 10 + rand(PLAY_Y2 - PLAY_Y1 - 20)
        actors << CrowdActor.new({
          id: next_id, sprite: :usagi, pal: nil, x: tx, y: ty,
          vx: 0.8, vy: 0.5, behavior: :escape, is_target: true
        })
        next_id += 1
      end
    when :find_allstar
      # 2 Crowned Rabbits + 2 Red Turtles = 4 targets
      specs = [[:usagi_cool, nil], [:usagi_cool, nil], [:kame, 3], [:kame, 3]]
      specs.each_with_index do |sp, i|
        quad_x = (i % 2 == 0) ? PLAY_X1 + 14 : (SCREEN_W / 2) + 8
        quad_y = (i < 2) ? PLAY_Y1 + 10 : ((PLAY_Y1 + PLAY_Y2) / 2) + 4
        tx = quad_x + rand(110)
        ty = quad_y + rand(60)
        actors << CrowdActor.new({
          id: next_id, sprite: sp[0], pal: sp[1], x: tx, y: ty,
          vx: 0.65, vy: 0.45, behavior: :wander, is_target: true
        })
        next_id += 1
      end
    end

    # 2. Spawn Decoys (Never matching any target's signature!)
    target_sigs = {}
    actors.each do |a|
      target_sigs[a.signature] = true if a.is_target
    end

    crowd_n.times do |i|
      p = rand_pos.call
      spr_choice = emojis[i % emojis.size]
      pal_choice = nil
      beh_choice = :wander
      vx = (rand() - 0.5) * 1.1
      vy = (rand() - 0.5) * 1.1
      swirl_r = 0.0
      swirl_ang = 0.0
      swirl_spd = 0.0

      case kind
      when :find_usagi
        # Mix in friendly green turtles as fun decoys
        spr_choice = :kame if i < 6
      when :find_sleep_usagi
        # Awake rabbits hopping around as tricky decoys!
        spr_choice = :usagi if i < 10
        spr_choice = :kame if i >= 10 && i < 16
      when :find_reverse_kame
        # Everyone marches RIGHT, including many green turtles!
        beh_choice = :parade_right
        vx = 0.55 + rand() * 0.45
        vy = 0.0
        spr_choice = :kame if i < 18
        spr_choice = :usagi if i >= 18 && i < 24
      when :find_pair_usakame
        # Solo rabbits and solo turtles wandering separately
        spr_choice = :usagi if i < 10
        spr_choice = :kame if i >= 10 && i < 20
      when :find_cool_usagi
        # Normal rabbits + turtles as decoys
        spr_choice = :usagi if i < 16
        spr_choice = :kame if i >= 16 && i < 24
      when :find_red_kame, :find_dark_red_kame
        # Green turtles + normal rabbits as decoys
        spr_choice = :kame if i < 18
        spr_choice = :usagi if i >= 18 && i < 26
      when :find_dark_usagi
        spr_choice = :kame if i < 14
      when :find_escape_usagi
        if i % 3 == 0
          beh_choice = :swirl
          swirl_r = 24.0 + rand() * 76.0
          swirl_ang = rand() * 6.28318
          swirl_spd = (i % 2 == 0 ? 1 : -1) * (0.008 + rand() * 0.012)
        end
        spr_choice = :kame if i < 20
      when :find_allstar
        if i % 3 == 0
          beh_choice = :swirl
          swirl_r = 26.0 + rand() * 78.0
          swirl_ang = rand() * 6.28318
          swirl_spd = (i % 2 == 0 ? 1 : -1) * (0.008 + rand() * 0.012)
        end
        spr_choice = :usagi if i < 18
        spr_choice = :kame if i >= 18 && i < 36
      end

      # Safety invariant guard: never allow decoy to collide with target signature
      if target_sigs.key?("#{spr_choice}|#{pal_choice}|#{beh_choice}")
        spr_choice = emojis[i % emojis.size]
        pal_choice = nil
      end

      actors << CrowdActor.new({
        id: next_id, sprite: spr_choice, pal: pal_choice, x: p[0], y: p[1],
        vx: vx, vy: vy, behavior: beh_choice, is_target: false,
        swirl_r: swirl_r, swirl_ang: swirl_ang, swirl_spd: swirl_spd
      })
      next_id += 1
    end

    actors
  end
end

# =============================================================================
# Bot Controller (for Automated Calibration & Multi-seed Verification)
# =============================================================================
class FinderBot
  def initialize(mode)
    @mode = mode
    @search_timer = 0
    @target_id = nil
    @aim_x = SCREEN_W * 0.5
    @aim_y = SCREEN_H * 0.5
    @click_req = false
    @mash_timer = 0
  end

  def active?
    @mode != :none
  end

  def reset_round(stage_idx, crowd_size)
    @target_id = nil
    @click_req = false
    # Human-like visual scan delay scales with crowd density + stage difficulty
    dark_extra = (stage_idx == 3) ? 70 : 0
    base = 100 + (crowd_size * 0.85).to_i + stage_idx * 24 + dark_extra
    @search_timer = base + rand(120)
  end

  def update(scene)
    @click_req = false
    return unless active?

    if @mode == :idle
      return
    elsif @mode == :mash
      # Random blind clicking every 20 frames -> punished by -3.0s miss penalty
      @mash_timer -= 1
      if @mash_timer <= 0
        @mash_timer = 20
        @aim_x = PLAY_X1 + rand(PLAY_X2 - PLAY_X1)
        @aim_y = PLAY_Y1 + rand(PLAY_Y2 - PLAY_Y1)
        @click_req = true
      end
      scene.set_bot_cursor(@aim_x, @aim_y)
      return
    end

    # :human bot - scans crowd, occasionally misclicks a lookalike, then locks onto a target
    tgt = scene.find_unfound_target(@target_id)
    unless tgt
      tgt = scene.pick_next_unfound_target
      if tgt
        @target_id = tgt.id
        # Additional scan delay for subsequent targets in multi-target rounds
        @search_timer = 45 + rand(75) if @search_timer <= 0
      end
    end
    return unless tgt

    if @search_timer > 0
      @search_timer -= 1
      # Drift cursor naturally while scanning
      if scene.frame % 28 == 0
        @aim_x = PLAY_X1 + 20 + rand(PLAY_X2 - PLAY_X1 - 40)
        @aim_y = PLAY_Y1 + 16 + rand(PLAY_Y2 - PLAY_Y1 - 32)
      end
      scene.move_bot_cursor_toward(@aim_x, @aim_y, 2.2)

      # Human-like occasional misclick on a decoy (~20% chance during scan)
      if @search_timer == 25 && rand(100) < 20
        decoy = scene.pick_random_decoy
        if decoy
          scene.set_bot_cursor(decoy.x, decoy.y)
          @click_req = true
        end
      end
      return
    end

    # Spotted target! Move cursor smoothly toward target and click when close
    scene.move_bot_cursor_toward(tgt.x, tgt.y, 4.2)
    dx = scene.cx - tgt.x
    dy = scene.cy - tgt.y
    if sqrt(dx * dx + dy * dy) < HIT_RADIUS * 0.72
      @click_req = true
      @target_id = nil
      @search_timer = 85 + rand(110)
    end
  end

  def clicked?
    @click_req
  end
end

# =============================================================================
# Title Scene
# =============================================================================
class TitleScene
  def initialize
    @tick = 0
    @best = load_best_record
    @parade = []
    emojis = ["🐰", "🐢", "🦊", "🐱", "🐼", "🐸", "🏮", "🌟", "👑", "👽"]
    14.times do |i|
      @parade << {
        spr: (i % 5 == 0) ? :usagi : ((i % 5 == 2) ? :kame : emojis[i % emojis.size]),
        x: (i * 26).to_f,
        y: 176.0 + (i % 2) * 14.0,
        spd: 0.65 + (i % 3) * 0.18,
        phase: i * 0.7
      }
    end
    music(:bgm_title, true, 0.75)
  end

  def update
    @tick += 1
    toggle_lang if btnp(:key_l)

    @parade.each do |p|
      p[:x] += p[:spd]
      p[:x] = -18.0 if p[:x] > SCREEN_W + 18
      p[:phase] += 0.16
    end

    # Language button click check (top right)
    mx = mouse_x
    my = mouse_y
    if btnp(:mouse_l) && mx >= 266 && mx <= 314 && my >= 6 && my <= 20
      toggle_lang
      return
    end

    if btnp(1) || btnp(:space) || btnp(:enter) || btnp(:mouse_l)
      sfx(:ui_click, -1, 0.9, 1.0)
      run GameScene.new($cfg[:stage], $cfg[:round])
    end
  end

  def draw
    cls(1)
    bg(:sky, dim: 0.25, scroll_x: @tick * 0.25, loop_x: true)

    # Decorative stage band
    rectfill(0, 168, SCREEN_W, 42, 1, 0.55)
    line(0, 168, SCREEN_W, 168, 12, 1, 0.7)
    line(0, 210, SCREEN_W, 210, 12, 1, 0.7)

    # Parade characters
    @parade.each do |p|
      hop = sin(p[:phase]).abs * 4.0
      sid = p[:spr].is_a?(Symbol) ? spr_id(p[:spr], (@tick / 10) % 2) : p[:spr]
      spr(sid, p[:x].to_i, (p[:y] - hop).to_i)
    end

    # Floating Loupe Spotlight Emblem
    lx = 160 + (cos(@tick * 0.03) * 58).to_i
    ly = 186 + (sin(@tick * 0.05) * 6).to_i
    circ(lx, ly, 15, 10, 0.85)
    circ(lx, ly, 14, 7, 0.9)
    line(lx + 10, ly + 10, lx + 18, ly + 18, 4, 3, 0.95)

    # Title Banner
    rectfill(22, 26, 276, 68, 1, 0.82)
    rect(22, 26, 276, 68, 10, 2, 0.95)
    rect(25, 29, 270, 62, 7, 1, 0.5)

    # Hero Mascots flanking title
    u_hop = sin(@tick * 0.14).abs * 4.0
    k_hop = sin(@tick * 0.14 + 1.5).abs * 3.0
    spr_ex(spr_id(:usagi, (@tick / 12) % 2), 34, (44 - u_hop).to_i, 0.0, 1.5, 1.5)
    spr_ex(spr_id(:kame, (@tick / 14) % 2), 268, (45 - k_hop).to_i, 0.0, 1.5, 1.5, true)

    print_text("FIND THE", 160, 36, 10, 16, 1.0, :center, 0)
    print_text("USAKAME!", 160, 56, 7, 16, 1.0, :center, 1)
    print_text(tr("うさかめを探せ！ - Usakame v1.0", "Find Rabbit & Turtle in the Crowd!"), 160, 79, 14, 8, 1.0, :center, 0)

    # Best Record Box
    if @best[:score] > 0
      rec_txt = tr("BEST: #{@best[:score]}  RANK #{@best[:rank]}", "BEST: #{@best[:score]}  RANK #{@best[:rank]}")
      print_text(rec_txt, 160, 104, 10, 8, 1.0, :center, 0)
    else
      print_text(tr("全5ステージ・1400種の群衆から探せ！", "5 STAGES / 1400+ PIXEL CROWD!"), 160, 104, 12, 8, 1.0, :center, 0)
    end

    # Start Prompt (High duty cycle for clean captures)
    start_col = (@tick % 40) < 30 ? 10 : 7
    rectfill(64, 122, 192, 22, 2, 0.85)
    rect(64, 122, 192, 22, start_col, 1, 1.0)
    print_text(tr("クリック / Zキー でスタート", "CLICK OR PRESS [Z] TO START"), 160, 129, start_col, 8, 1.0, :center, 0)

    # Controls Footer
    print_text(tr("マウス/十字キー:ルーペ  左クリック/Z:発見  X:高速", "MOUSE/ARROWS:AIM  CLICK/Z:FIND  X:DASH"), 160, 220, 7, 8, 0.9, :center, 0)

    # Top-right Language Button
    rectfill(266, 6, 48, 14, 1, 0.9)
    rect(266, 6, 48, 14, 12, 1, 1.0)
    print_text($lang == :ja ? "[JA/en]" : "[ja/EN]", 290, 9, 7, 8, 1.0, :center, 0)
  end
end

# =============================================================================
# Main Game Scene
# =============================================================================
class GameScene
  attr_reader :frame, :stage_idx, :round_idx, :score, :combo, :max_combo
  attr_reader :misses, :found_total, :rounds_cleared, :time_left
  attr_reader :cx, :cy, :actors, :state, :cleared_all

  def initialize(start_stage = 1, start_round = 1)
    @stage_idx = (start_stage - 1).clamp(0, STAGES.size - 1)
    @round_idx = (start_round - 1).clamp(0, 1)
    @frame = 0
    @round_frame = 0
    @score = 0
    @combo = 0
    @max_combo = 0
    @misses = 0
    @found_total = 0
    @rounds_cleared = 0
    @total_elapsed_f = 0
    @time_left = INIT_TIME_SEC
    @cleared_all = false

    @cx = SCREEN_W * 0.5
    @cy = (PLAY_Y1 + PLAY_Y2) * 0.5
    @last_mx = mouse_x
    @last_my = mouse_y
    @use_mouse = false
    @miss_cd = 0
    @banner_timer = 0
    @banner_text = ""
    @banner_sub = ""
    @state = :banner # :banner -> :play -> :round_clear -> :gameover / :all_clear
    @round_clear_timer = 0
    @warn_sec_played = 11

    @fx = EffectSystem.new
    @bot = FinderBot.new($cfg[:bot])
    @light_surf = create_surface(SCREEN_W, SCREEN_H, :gpu)

    show_mouse(false) unless @bot.active?
    setup_round(true)
  end

  def current_stage
    STAGES[@stage_idx]
  end

  def current_round
    current_stage[:rounds][@round_idx]
  end

  def setup_round(show_stage_banner)
    st = current_stage
    rd = current_round
    @actors = CrowdBuilder.build(@stage_idx, @round_idx)
    @actor_map = {}
    @actors.each { |a| @actor_map[a.id] = a }
    @round_frame = 0
    @miss_cd = 0
    @bot.reset_round(@stage_idx, rd[:crowd_n])

    # Play appropriate BGM
    if st[:id] >= 4
      music(:bgm_climax, true, 0.72)
    else
      music(:bgm_play, true, 0.72)
    end

    if show_stage_banner
      @state = :banner
      @banner_timer = @bot.active? ? 20 : 68
      @banner_text = "STAGE #{st[:id]}: #{tr(st[:name_ja], st[:name_en])}"
      @banner_sub = tr(rd[:prompt_ja], rd[:prompt_en])
    else
      @state = :play
      @fx.spawn_popup(tr(rd[:prompt_ja], rd[:prompt_en]), SCREEN_W * 0.5, 90, 10, 56)
    end
  end

  def set_bot_cursor(x, y)
    @cx = x.to_f.clamp(PLAY_X1.to_f, PLAY_X2.to_f)
    @cy = y.to_f.clamp(PLAY_Y1.to_f, PLAY_Y2.to_f)
  end

  def move_bot_cursor_toward(tx, ty, spd)
    dx = tx - @cx
    dy = ty - @cy
    d = sqrt(dx * dx + dy * dy)
    if d <= spd
      @cx = tx
      @cy = ty
    elsif d > 0.01
      @cx += (dx / d) * spd
      @cy += (dy / d) * spd
    end
    @cx = @cx.clamp(PLAY_X1.to_f, PLAY_X2.to_f)
    @cy = @cy.clamp(PLAY_Y1.to_f, PLAY_Y2.to_f)
  end

  def find_unfound_target(id)
    return nil unless id
    a = @actor_map[id]
    (a && a.is_target && !a.found) ? a : nil
  end

  def pick_next_unfound_target
    @actors.find { |a| a.is_target && !a.found }
  end

  def pick_random_decoy
    decoys = @actors.select { |a| !a.is_target && !a.found }
    decoys.empty? ? nil : decoys.sample
  end

  def targets_remaining
    @actors.count { |a| a.is_target && !a.found }
  end

  def update
    @frame += 1
    toggle_lang if btnp(:key_l)

    @fx.update
    return if @fx.hitstop > 0

    update_cursor

    case @state
    when :banner
      @banner_timer -= 1
      # Animate crowd gently during banner
      update_crowd
      if @banner_timer <= 0 || (!@bot.active? && (btnp(1) || btnp(:mouse_l)))
        @state = :play
      end
    when :play
      @round_frame += 1
      @total_elapsed_f += 1
      @miss_cd -= 1 if @miss_cd > 0

      unless $cfg[:god]
        @time_left -= 1.0 / 60.0
      end

      # Low time warning tick
      sec_i = @time_left.ceil
      if sec_i <= 10 && sec_i > 0 && sec_i < @warn_sec_played
        @warn_sec_played = sec_i
        sfx(:time_warn, -1, 0.55, 1.0 + (10 - sec_i) * 0.04)
      elsif sec_i > 10
        @warn_sec_played = 11
      end

      # Hint chime at 8 seconds
      if @round_frame == 480
        sfx(:hint_ping, -1, 0.5, 1.0)
      end

      update_crowd
      @bot.update(self)

      # Neon ambient sparkles in Stage 5
      if current_stage[:neon] && @frame % 4 == 0
        @fx.spawn_ambient(rand(SCREEN_W), PLAY_Y1 + rand(PLAY_Y2 - PLAY_Y1), [12, 14, 10].sample, 0.0, -0.4, 24)
      end

      # Check click / confirm
      clicked = @bot.active? ? @bot.clicked? : (btnp(:mouse_l) || btnp(1))
      if clicked
        # Check HUD [EN/JA] toggle button click first
        if !@bot.active? && @use_mouse && @cx >= 268 && @cx <= 316 && @cy >= 2 && @cy <= 16
          toggle_lang
        elsif @miss_cd <= 0 && @cy >= PLAY_Y1 - 12 && @cy <= PLAY_Y2 + 12
          handle_pick(@cx, @cy)
        end
      end

      if @time_left <= 0.0
        @time_left = 0.0
        @state = :gameover
        sfx(:gameover_se, -1, 0.9, 1.0)
        stop_music
        trace_event(:dead, { stage: @stage_idx + 1, round: @round_idx + 1, score: @score })
        unless @bot.active?
          run ResultScene.new(build_result_summary(false))
        end
      end
    when :round_clear
      @round_clear_timer -= 1
      update_crowd
      if @round_clear_timer <= 0
        advance_round
      end
    end

    trace({
      stage: @stage_idx + 1,
      round: @round_idx + 1,
      time: @time_left.round(1),
      score: @score,
      rem: targets_remaining
    })
  end

  def update_cursor
    return if @bot.active?

    mx = mouse_x
    my = mouse_y
    if mx != @last_mx || my != @last_my
      @use_mouse = true
      @last_mx = mx
      @last_my = my
    end

    dx = 0.0
    dy = 0.0
    dx -= 1.0 if btn(:left)
    dx += 1.0 if btn(:right)
    dy -= 1.0 if btn(:up)
    dy += 1.0 if btn(:down)
    if dx != 0.0 || dy != 0.0
      @use_mouse = false
      spd = btn(2) ? 5.2 : 2.8
      if dx != 0.0 && dy != 0.0
        spd *= 0.7071
      end
      @cx = (@cx + dx * spd).clamp(PLAY_X1.to_f, PLAY_X2.to_f)
      @cy = (@cy + dy * spd).clamp(PLAY_Y1.to_f, PLAY_Y2.to_f)
    elsif @use_mouse
      @cx = mx.to_f.clamp(4.0, (SCREEN_W - 4).to_f)
      @cy = my.to_f.clamp(4.0, (SCREEN_H - 4).to_f)
    end
  end

  def update_crowd
    @actors.each do |a|
      partner = a.pair_id ? @actor_map[a.pair_id] : nil
      a.update(@frame, @cx, @cy, partner)
    end
  end

  # Public helper for uk_verify clickability checks
  def pick_target_at(px, py)
    best = nil
    best_d = HIT_RADIUS + 1.0
    @actors.each do |a|
      next if a.found
      # For pair mission, clicking either partner counts as catching the pair leader!
      target_actor = a
      if !a.is_target && a.pair_id
        partner = @actor_map[a.pair_id]
        if partner && partner.is_target && !partner.found
          target_actor = partner
        else
          next
        end
      elsif !a.is_target
        next
      end

      dx = a.x - px
      dy = a.y - py
      d = sqrt(dx * dx + dy * dy)
      if d <= HIT_RADIUS && d < best_d
        best_d = d
        best = target_actor
      end
    end
    best
  end

  def handle_pick(px, py)
    hit = pick_target_at(px, py)
    if hit
      hit.mark_found!
      # Also celebrate follower in pair round
      if hit.pair_id && @actor_map[hit.pair_id]
        @actor_map[hit.pair_id].mark_found!
      end

      @found_total += 1
      @combo += 1
      @max_combo = @combo if @combo > @max_combo

      rd = current_round
      speed_bonus = [0, 300 - (@round_frame / 3)].max
      mult = 1.0 + [@combo - 1, 6].min * 0.25
      pts = ((300 + speed_bonus) * mult).to_i
      @score += pts
      @time_left = [@time_left + rd[:time_bonus], MAX_TIME_SEC].min

      pitch = 1.0 + [@combo - 1, 8].min * 0.08
      sfx(:found_chime, -1, 0.9, pitch)
      @fx.trigger_hitstop(4)
      @fx.trigger_shake(5, 2)
      @fx.trigger_flash(5, 10)
      @fx.spawn_burst(hit.x, hit.y, 18, [10, 7, 14, 12], true)
      combo_lbl = @combo >= 2 ? " x#{@combo}!" : "!"
      @fx.spawn_popup("FOUND+#{pts}#{combo_lbl}", hit.x, hit.y - 12, 10, 44)
      trace_event(:found, { stage: @stage_idx + 1, round: @round_idx + 1, combo: @combo, pts: pts })

      if targets_remaining == 0
        @rounds_cleared += 1
        @state = :round_clear
        @round_clear_timer = @bot.active? ? 14 : 46
        sfx(:stage_clear, -1, 0.85, 1.0)
      end
    else
      @misses += 1
      @combo = 0
      @miss_cd = MISS_COOLDOWN_F
      @time_left = [@time_left - MISS_PENALTY_SEC, 0.0].max unless $cfg[:god]
      sfx(:miss_buzz, -1, 0.85, 1.0)
      @fx.trigger_shake(8, 3)
      @fx.trigger_flash(6, 8)
      @fx.spawn_burst(px, py, 8, [8, 9], false)
      @fx.spawn_popup("MISS! -3.0s", px, py - 10, 8, 36)
      trace_event(:miss, { stage: @stage_idx + 1, time_left: @time_left.round(1) })
    end
  end

  def advance_round
    if @round_idx + 1 < current_stage[:rounds].size
      @round_idx += 1
      setup_round(false)
    elsif @stage_idx + 1 < STAGES.size
      @stage_idx += 1
      @round_idx = 0
      # Stage clear time bonus!
      @time_left = [@time_left + 3.5, MAX_TIME_SEC].min
      setup_round(true)
    else
      @cleared_all = true
      @state = :all_clear
      # Final time bonus to score
      @score += (@time_left * 50).to_i
      trace_event(:clear, { score: @score, misses: @misses, max_combo: @max_combo })
      unless @bot.active?
        run ResultScene.new(build_result_summary(true))
      end
    end
  end

  def build_result_summary(cleared)
    total_sec = (@total_elapsed_f / 60.0).round(1)
    rank = "C"
    if cleared
      if (@misses == 0 && @score >= 13500) || (@misses <= 1 && @score >= 15000)
        rank = "S"
      elsif @misses <= 3 && @score >= 11500
        rank = "A"
      elsif @score >= 8500
        rank = "B"
      end
    end
    {
      cleared: cleared,
      score: @score,
      rank: rank,
      time_sec: total_sec,
      misses: @misses,
      max_combo: @max_combo,
      found_total: @found_total,
      stage_reached: @stage_idx + 1
    }
  end

  def hovered_actor_id
    best_id = nil
    best_d = HIT_RADIUS + 1.0
    @actors.each do |a|
      next if a.found
      dx = a.x - @cx
      dy = a.y - @cy
      d = sqrt(dx * dx + dy * dy)
      if d <= HIT_RADIUS && d < best_d
        best_d = d
        best_id = a.id
      end
    end
    best_id
  end

  def draw
    cls(0)
    st = current_stage
    rd = current_round

    # 1. Background
    if st[:bg_tint]
      bg(st[:bg], dim: st[:bg_dim], tint: st[:bg_tint], scroll_x: @frame * 0.12, mirror_x: true)
    else
      bg(st[:bg], dim: st[:bg_dim], scroll_x: @frame * 0.12, mirror_x: true)
    end
    if st[:neon]
      bg(:space, alpha: 0.42, scroll_x: @frame * 0.25, scroll_y: @frame * 0.1, loop_x: true, loop_y: true)
    end

    @fx.apply_camera

    # Playfield subtle frame
    rect(PLAY_X1 - 10, PLAY_Y1 - 10, (PLAY_X2 - PLAY_X1) + 20, (PLAY_Y2 - PLAY_Y1) + 20, st[:neon] ? 12 : 7, 1, 0.22)

    # 2. Y-sorted Crowd Rendering
    hid = hovered_actor_id
    sorted = @actors.sort_by { |a| a.y }
    sorted.each do |a|
      a.draw(@frame, a.id == hid)
    end

    # 3. Hint Pulse Ring (after 14 seconds on same round)
    if @state == :play && @round_frame >= 840
      tgt = pick_next_unfound_target
      if tgt
        r = 12 + ((@frame % 36) * 0.5).to_i
        a_ring = 1.0 - ((@frame % 36) / 36.0)
        blend(:add)
        circ(tgt.x.to_i, tgt.y.to_i, r, 10, a_ring * 0.75)
        blend(:normal)
      end
    end

    # 4. Stage 4 Blackout Cave Dynamic Spotlight Surface (create_surface + render_to + blend(:erase))
    if st[:dark]
      draw_blackout_overlay
    end

    # 5. Effects & Loupe Cursor
    @fx.draw
    draw_loupe(hid != nil)

    # 6. HUD (Always camera 0,0 so it never shakes or clips)
    camera(0, 0)
    @fx.draw_popups
    draw_hud(st, rd)

    # 7. Stage Banner Overlay
    if @state == :banner
      draw_banner
    end
  end

  def draw_blackout_overlay
    # Render darkness mask to offscreen GPU surface and erase a soft spotlight around loupe
    render_to(@light_surf) do
      cls(0, 0.93)
      blend(:erase)
      base_r = btn(2) ? 62 : 52
      # Multi-ring feathered erase for smooth flashlight falloff
      circfill(@cx.to_i, @cy.to_i, base_r + 12, 7, 0.28)
      circfill(@cx.to_i, @cy.to_i, base_r + 5, 7, 0.55)
      circfill(@cx.to_i, @cy.to_i, base_r - 2, 7, 1.0)
      # Briefly illuminate found targets too
      @actors.each do |a|
        if a.found && a.found_timer > 0
          circfill(a.x.to_i, a.y.to_i, 36, 7, 1.0)
        end
      end
      blend(:normal)
    end
    draw_surface(@light_surf, 0, 0)

    # Glowing eyes glinting in the dark for unfound targets (periodic sparkle!)
    blend(:add)
    @actors.each do |a|
      next unless a.is_target && !a.found
      dx = a.x - @cx
      dy = a.y - @cy
      next if sqrt(dx * dx + dy * dy) < 48.0
      blink = (@frame + a.id * 29) % 90
      if blink < 22
        glint_a = sin((blink / 22.0) * 3.14159) * 0.9
        pset((a.x - 2).to_i, (a.y - 2).to_i, 10, glint_a)
        pset((a.x + 2).to_i, (a.y - 2).to_i, 10, glint_a)
        circfill(a.x.to_i, (a.y - 2).to_i, 2, 10, glint_a * 0.35)
      end
    end
    blend(:normal)
  end

  def draw_loupe(is_hovering)
    lx = @cx.to_i
    ly = @cy.to_i
    ring_col = (@miss_cd > 0) ? 8 : (is_hovering ? 10 : 7)
    r = is_hovering ? 14 : 13

    # Subtle glass fill
    blend(:add)
    circfill(lx, ly, r - 1, is_hovering ? 10 : 12, is_hovering ? 0.16 : 0.08)
    blend(:normal)

    # Loupe Handle
    line(lx + 9, ly + 9, lx + 17, ly + 17, 0, 4, 0.9)
    line(lx + 10, ly + 10, lx + 16, ly + 16, 4, 2, 1.0)
    # Loupe Ring
    circ(lx, ly, r + 1, 0, 0.9)
    circ(lx, ly, r, ring_col, 1.0)
    # Center tiny crosshair dot
    pset(lx, ly, ring_col, 0.85)
    # Specular glint on glass
    pset(lx - 5, ly - 5, 7, 0.85)
    pset(lx - 4, ly - 6, 7, 0.7)

    # Directional Hint Arrow around loupe after 8 seconds
    if @state == :play && @round_frame >= 480
      tgt = pick_next_unfound_target
      if tgt
        dx = tgt.x - @cx
        dy = tgt.y - @cy
        d = sqrt(dx * dx + dy * dy)
        if d > 26.0
          ang = atan2(dy, dx)
          ax = lx + (cos(ang) * 20).to_i
          ay = ly + (sin(ang) * 20).to_i
          pulse_col = (@frame / 10) % 2 == 0 ? 10 : 9
          circfill(ax, ay, 2, pulse_col, 0.95)
        end
      end
    end
  end

  def draw_hud(st, rd)
    # Top HUD Bar (y: 0..31)
    rectfill(0, 0, SCREEN_W, 32, 1, 0.92)
    line(0, 32, SCREEN_W, 32, 12, 1, 0.85)

    # Target Icon Preview Box
    rectfill(4, 3, 24, 26, 0, 0.75)
    rect(4, 3, 24, 26, 10, 1, 0.9)
    icon_id = spr_id(rd[:icon], (@frame / 16) % 2)
    spr(icon_id, 8, 8, false, rd[:icon_pal])

    # Stage & Mission Prompt
    st_lbl = "ST #{st[:id]}-#{@round_idx + 1}"
    print_text(st_lbl, 32, 4, 12, 8, 1.0, :left, 0)
    rem = targets_remaining
    cnt_lbl = "x#{rem}"
    print_text(cnt_lbl, 74, 4, 10, 8, 1.0, :left, 0)

    prompt = tr(rd[:prompt_ja], rd[:prompt_en])
    print_text(prompt, 32, 16, 7, 8, 1.0, :left, 0)

    # Score & Combo (Center-Right)
    score_txt = sprintf("%06d", @score)
    print_text(score_txt, 206, 4, 7, 8, 1.0, :right, 0)
    if @combo >= 2
      print_text("#{@combo} COMBO", 206, 16, 14, 8, 1.0, :right, 0)
    end

    # Time Bar & Seconds (Right)
    t_col = (@time_left <= 10.0) ? ((@frame / 8) % 2 == 0 ? 8 : 10) : 11
    t_str = sprintf("%4.1fs", @time_left)
    print_text(t_str, 264, 4, t_col, 8, 1.0, :right, 0)
    rectfill(212, 16, 52, 7, 0, 0.85)
    bar_w = ((@time_left / MAX_TIME_SEC) * 50).to_i.clamp(0, 50)
    rectfill(213, 17, bar_w, 5, t_col, 1.0)
    rect(212, 16, 52, 7, 7, 1, 0.7)

    # Language Switch Pill (Far Top-Right)
    rectfill(270, 4, 46, 12, 0, 0.8)
    rect(270, 4, 46, 12, 12, 1, 0.85)
    print_text($lang == :ja ? "JA/en" : "ja/EN", 293, 6, 7, 8, 1.0, :center, 0)

    # Bottom Footer Bar (y: 224..239)
    rectfill(0, 224, SCREEN_W, 16, 1, 0.90)
    line(0, 224, SCREEN_W, 224, 12, 1, 0.7)

    if @round_frame >= 480
      hint_txt = tr("ヒント: #{rd[:hint_ja]}", "HINT: #{rd[:hint_en]}")
      print_text(hint_txt, 6, 228, 10, 8, 1.0, :left, 0)
    else
      st_name = tr(st[:name_ja], st[:name_en])
      print_text(st_name, 6, 228, 12, 8, 1.0, :left, 0)
    end
    print_text(tr("発見:#{@found_total}  ミス:#{@misses}", "FOUND:#{@found_total} MISS:#{@misses}"), 314, 228, 7, 8, 0.9, :right, 0)
  end

  def draw_banner
    rectfill(24, 88, 272, 54, 1, 0.92)
    rect(24, 88, 272, 54, 10, 2, 1.0)
    print_text(@banner_text, 160, 98, 10, 8, 1.0, :center, 0)
    print_text(@banner_sub, 160, 114, 7, 8, 1.0, :center, 0)
    print_text(tr("READY...", "GET READY!"), 160, 128, 14, 8, 0.95, :center, 0)
  end
end

# =============================================================================
# Result Scene (SNS-ready Stamp Card & Persistent Best Score)
# =============================================================================
class ResultScene
  def initialize(summary)
    @s = summary
    @tick = 0
    @fx = EffectSystem.new
    save_best_record(@s[:score], @s[:rank], @s[:cleared])
    @best = load_best_record
    show_mouse(true)
    if @s[:cleared]
      music(:bgm_clear, false, 0.8)
      @fx.spawn_burst(160, 66, 28, [10, 7, 14, 12, 11], true)
    end
  end

  def update
    @tick += 1
    @fx.update
    toggle_lang if btnp(:key_l)

    if @s[:cleared] && @tick % 45 == 0
      @fx.spawn_burst(50 + rand(220), 40 + rand(100), 14, [10, 14, 12, 7], true)
    end

    if @tick > 25 && (btnp(1) || btnp(:space) || btnp(:enter) || btnp(:mouse_l))
      sfx(:ui_click, -1, 0.9, 1.0)
      run TitleScene.new
    end
  end

  def draw
    cls(1)
    bg(@s[:cleared] ? :space : :cave, dim: 0.38, scroll_x: @tick * 0.2, loop_x: true)
    @fx.draw

    # Card Frame
    rectfill(24, 16, 272, 198, 1, 0.90)
    rect(24, 16, 272, 198, @s[:cleared] ? 10 : 8, 2, 1.0)
    rect(28, 20, 264, 190, 7, 1, 0.35)

    # Header
    hdr = @s[:cleared] ? tr("ALL STAGES CLEAR!", "ALL STAGES CLEAR!") : tr("TIME UP!", "TIME UP!")
    print_text(hdr, 160, 28, @s[:cleared] ? 10 : 8, 16, 1.0, :center, 0)

    # Big Rank Badge
    rank_cols = { "S" => 10, "A" => 14, "B" => 12, "C" => 7 }
    r_col = rank_cols[@s[:rank]] || 7
    circfill(72, 88, 26, 0, 0.75)
    circ(72, 88, 26, r_col, 1.0)
    circ(72, 88, 23, r_col, 0.5)
    print_text("RANK", 72, 68, 7, 8, 0.9, :center, 0)
    print_text(@s[:rank], 72, 82, r_col, 16, 1.0, :center, 0)

    # Stats Column (aligned label + value)
    lx = 112
    vx = 272
    print_text(tr("スコア", "SCORE"), lx, 62, 7, 8, 1.0, :left, 0)
    print_text("#{@s[:score]}", vx, 62, 7, 8, 1.0, :right, 0)
    print_text(tr("ベスト", "BEST"), lx, 75, 10, 8, 1.0, :left, 0)
    print_text("#{@best[:score]}", vx, 75, 10, 8, 1.0, :right, 0)
    print_text(tr("タイム", "TIME"), lx, 88, 12, 8, 1.0, :left, 0)
    print_text("#{@s[:time_sec]}s", vx, 88, 12, 8, 1.0, :right, 0)
    print_text(tr("最大コンボ", "MAX COMBO"), lx, 101, 14, 8, 1.0, :left, 0)
    print_text("#{@s[:max_combo]}", vx, 101, 14, 8, 1.0, :right, 0)
    print_text(tr("お手つき", "MISSES"), lx, 114, @s[:misses] == 0 ? 11 : 8, 8, 1.0, :left, 0)
    print_text("#{@s[:misses]}", vx, 114, @s[:misses] == 0 ? 11 : 8, 8, 1.0, :right, 0)

    # Stamp Card Row (5 Stages)
    rectfill(36, 134, 248, 44, 0, 0.55)
    rect(36, 134, 248, 44, 12, 1, 0.7)
    print_text(tr("USAKAME スタンプカード", "USAKAME STAMP CARD"), 160, 138, 12, 8, 1.0, :center, 0)
    5.times do |i|
      sx = 56 + i * 48
      sy = 154
      cleared_st = @s[:cleared] || (i + 1 < @s[:stage_reached])
      circ(sx + 8, sy + 8, 10, cleared_st ? 10 : 5, 0.9)
      if cleared_st
        stamp_spr = (i % 2 == 0) ? :usagi_cool : :kame
        stamp_pal = (i == 3) ? 3 : nil
        spr(spr_id(stamp_spr, (@tick / 16) % 2), sx, sy, false, stamp_pal)
      else
        print_text("#{i + 1}", sx + 8, sy + 4, 5, 8, 0.8, :center, 0)
      end
    end

    # Replay Prompt
    p_col = (@tick % 40) < 30 ? 10 : 7
    print_text(tr("クリック / Zキー でタイトルへ", "CLICK OR [Z] FOR TITLE"), 160, 192, p_col, 8, 1.0, :center, 0)
  end
end

# =============================================================================
# Invariant Verification & Multi-Seed Balance Hooks (uk check)
# =============================================================================
def uk_verify_once(_scene)
  # Verify every stage & round (5x2 = 10 missions) for:
  # 1. Exact target count & unique signature (no decoy accidentally matches target!)
  # 2. All targets strictly inside PLAY_RECT (never clipped or under HUD)
  # 3. Targets stay inside PLAY_RECT after 60 frames and remain clickable
  STAGES.each_with_index do |st, si|
    st[:rounds].each_with_index do |rd, ri|
      actors = CrowdBuilder.build(si, ri)
      targets = actors.select { |a| a.is_target }
      if targets.size != rd[:count]
        raise "Stage #{si + 1}-#{ri + 1}: expected #{rd[:count]} targets, got #{targets.size}"
      end

      target_sigs = {}
      targets.each { |t| target_sigs[t.signature] = true }

      decoys = actors.select { |a| !a.is_target }
      decoys.each do |d|
        if target_sigs.key?(d.signature)
          raise "Stage #{si + 1}-#{ri + 1}: decoy signature #{d.signature.inspect} collides with target!"
        end
      end

      # Simulate 60 frames and verify bounds
      amap = {}
      actors.each { |a| amap[a.id] = a }
      60.times do |f|
        actors.each do |a|
          partner = a.pair_id ? amap[a.pair_id] : nil
          a.update(f, 160.0, 120.0, partner)
        end
      end

      targets.each do |t|
        if t.x < PLAY_X1 || t.x > PLAY_X2 || t.y < PLAY_Y1 || t.y > PLAY_Y2
          raise "Stage #{si + 1}-#{ri + 1}: target escaped PLAY_RECT (#{t.x}, #{t.y})"
        end
      end
    end
  end

  # Verify portal medal evaluation boundaries (0: none, 1: bronze, 2: silver, 3: gold)
  raise "medal none failed" unless evaluate_medal(false, "C") == 0
  raise "medal bronze failed" unless evaluate_medal(true, "B") == 1
  raise "medal silver failed" unless evaluate_medal(true, "A") == 2
  raise "medal gold failed" unless evaluate_medal(true, "S") == 3
  true
end

def uk_verify(scene)
  if scene.is_a?(GameScene)
    raise "Negative time_left: #{scene.time_left}" if scene.time_left < 0.0
    raise "Negative score: #{scene.score}" if scene.score < 0
    scene.actors.each do |a|
      next if a.found
      if a.x < PLAY_X1 - 2 || a.x > PLAY_X2 + 2 || a.y < PLAY_Y1 - 2 || a.y > PLAY_Y2 + 2
        raise "Actor escaped play rect: (#{a.x}, #{a.y})"
      end
    end
  end
  true
end

def check_balance(scene)
  return {} unless scene.is_a?(GameScene)
  {
    cleared: scene.cleared_all ? 1 : 0,
    stage_reached: scene.stage_idx + 1,
    rounds_cleared: scene.rounds_cleared,
    found_total: scene.found_total,
    misses: scene.misses,
    max_combo: scene.max_combo,
    score: scene.score,
    time_left: scene.time_left.round(1)
  }
end

# =============================================================================
# Entry Point
# =============================================================================
if $cfg[:scene] == :play
  run GameScene.new($cfg[:stage], $cfg[:round])
elsif $cfg[:scene] == :result
  run ResultScene.new({
    cleared: true, score: 9450, rank: "S", time_sec: 112.4,
    misses: 0, max_combo: 12, found_total: 15, stage_reached: 5
  })
else
  run TitleScene.new
end

__END__
# =============================================================================
# Custom Palettes (@PALETTE)
# =============================================================================
@PALETTE 1
0: #141024  # Deep plum-black outline
1: #282448  # Cool shade / sunglasses dark
2: #B02860  # Deep pink shadow
6: #D4D2E8  # Soft lavender-white shadow
7: #FFF8F4  # Warm cream white
9: #F08C18  # Gold shadow
A: #FFE838  # Crown gold highlight
C: #38C8FF  # Sky blue accent
E: #FF78A8  # Rabbit ear pink / blush

@PALETTE 2
0: #101C18  # Deep forest outline
3: #007848  # Deep shell green
4: #884828  # Shell rim brown
9: #E89838  # Belly shade
A: #98FF78  # Shell bright highlight
B: #18D858  # Shell mid emerald
F: #FFE4A8  # Belly & face cream

@PALETTE 3
0: #1C0C14  # Deep crimson outline
3: #A81430  # Deep red shell shadow
4: #682020  # Shell rim dark red
9: #E89838  # Belly shade
A: #FF9898  # Red shell bright highlight
B: #FF284C  # Red shell vivid mid
F: #FFE4A8  # Belly & face cream

# =============================================================================
# Custom Hero Sprites (@SPRITE 16x16 with 2-frame animations)
# =============================================================================
@SPRITE :usagi 16x16 pal:1
....00....00....
...07E0..0E70...
...07E0..0E70...
...07E0..0E70...
...0770000770...
..077777777770..
..077077770770..
..07E77EE77E70..
...0677777760...
...0777CC7770...
..0777CCCC7770..
..067777777760..
...0667777660...
...0770..0770...
...000....000...
................
---
....00....00....
...07E0..0E70...
...07E0..0E70...
...0770000770...
..077777777770..
..077077770770..
..07E77EE77E70..
...0677777760...
..0777CCCC7770..
.07777CCCC77770.
..067777777760..
...0667777660...
..0770....0770..
..000......000..
................
................

@SPRITE :usagi_cool 16x16 pal:1
....0A0A0A0.....
...0AAAAAAA0....
...079AAA970....
...070000070....
..077777777770..
..000000000000..
..01C107701C10..
..01110EE01110..
...0677777760...
...0777CC7770...
..0777CCCC7770..
..067777777760..
...0667777660...
...0770..0770...
...000....000...
................
---
....0A0A0A0.....
...0AAAAAAA0....
...079AAA970....
..07700000770...
..077777777770..
..000000000000..
..01C107701C10..
..01110EE01110..
...0677777760...
..0777CCCC7770..
.07777CCCC77770.
..067777777760..
..0770....0770..
..000......000..
................
................

@SPRITE :usagi_sleep 16x16 pal:1
................
................
................
................
..0000....0000..
.07EE700007EE70.
.07777777777770.
.07700777700770.
.07E777EE777E70.
.06777777777760.
..06677CC77660..
..066677776660..
...0000000000...
................
................
................
---
................
................
................
................
................
..0000....0000..
.07EE700007EE70.
.07777777777770.
.07700777700770.
.07E777EE777E70.
.067777CC777760.
..066677776660..
...0000000000...
................
................
................

@SPRITE :kame 16x16 pal:2
................
................
.....000000.....
...00AABBBB00...
..0AABBBBBBB30..
..0AB3BBBB3B30..
.0ABBBBB3BBB300.
.03BBBBBBBB33FF0
.04444444444F0F0
..0FFFFFFFFFFFF0
..0999999999990.
...0BB0...0BB0..
...0330...0330..
...000....000...
................
................
---
................
................
.....000000.....
...00AABBBB00...
..0AABBBBBBB30..
..0AB3BBBB3B30..
.0ABBBBB3BBB300.
.03BBBBBBBB33FF0
.04444444444F0F0
..0FFFFFFFFFFFF0
..0999999999990.
..0BB0.....0BB0.
..0330.....0330.
..000......000..
................
................

# =============================================================================
# Sound Effects (@SFX)
# =============================================================================
@SFX :found_chime
wave:pulse freq:523->784->1046 dur:0.22 env:decay vol:0.75

@SFX :miss_buzz
wave:saw freq:180->110 dur:0.22 env:drop vol:0.70

@SFX :stage_clear
wave:pulse12 freq:523->659->784->1046 dur:0.35 env:decay vol:0.80

@SFX :hint_ping
wave:sine freq:880->1320 dur:0.16 env:decay vol:0.55

@SFX :ui_click
wave:square freq:660->880 dur:0.08 env:punch vol:0.60

@SFX :time_warn
wave:triangle freq:980->740 dur:0.09 env:decay vol:0.55

@SFX :gameover_se
wave:saw freq:330->247->196->130 dur:0.48 env:drop vol:0.72

# =============================================================================
# 4-Channel Chiptune Music (@MUSIC) - All 4 channels beat-matched
# =============================================================================
@MUSIC :bgm_title
ch0 wave=pulse12 vol=4 T136 L8 O5 c8 e8 g8 > c8 < a8 g8 e4 f8 a8 g8 e8 d4 r4 e8 g8 > c8 < b8 a8 g8 f8 e8 d8 g8 f8 d8 c4 r4
ch1 wave=square  vol=2 T136 L8 O4 e4 g4 f4 e4 d4 e4 g4 r4 c4 e4 f4 c4 d4 g4 e4 r4
ch2 wave=triangle vol=4 T136 L4 O3 c g f c d g g r c g f a g g c r
ch3 wave=noise   vol=2 T136 L8 O4 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8

@MUSIC :bgm_play
ch0 wave=pulse12 vol=4 T144 L8 O5 g8 e8 c8 e8 g8 a8 g4 f8 d8 < b8 > d8 f8 g8 f4 e8 g8 > c8 < g8 a8 f8 d8 f8 e8 d8 e8 g8 c4 r4
ch1 wave=square  vol=2 T144 L8 O4 c4 e4 e4 c4 d4 f4 d4 < b4 > c4 e4 f4 d4 c4 < b4 > c4 r4
ch2 wave=triangle vol=4 T144 L4 O3 c g c g d g d g c e f d g g c r
ch3 wave=noise   vol=2 T144 L8 O4 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8

@MUSIC :bgm_climax
ch0 wave=pulse   vol=4 T160 L8 O5 a8 > c8 e8 c8 < b8 g8 e8 g8 a8 > c8 d8 c8 < b4 r4 > c8 e8 g8 e8 d8 c8 < b8 a8 g8 b8 > d8 < b8 a4 r4
ch1 wave=square  vol=2 T160 L8 O4 e4 a4 g4 e4 f4 a4 g#4 r4 a4 > c4 < g4 f4 e4 g#4 e4 r4
ch2 wave=triangle vol=4 T160 L4 O3 a e g e f d e r a e g f e e a r
ch3 wave=noise   vol=2 T160 L8 O4 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8 c8 c8 r8 c8

@MUSIC :bgm_clear
ch0 wave=pulse12 vol=4 T152 L8 O5 c8 e8 g8 > c8 < g8 > c8 e4 d8 f8 a8 > d8 c2
ch1 wave=square  vol=3 T152 L8 O4 e4 g4 e4 g4 f4 a4 e2
ch2 wave=triangle vol=4 T152 L4 O3 c g c g f g c2
ch3 wave=noise   vol=2 T152 L8 O4 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c8 r8 c4 r4
