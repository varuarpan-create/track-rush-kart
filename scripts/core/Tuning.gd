class_name Tuning
extends RefCounted
## Every gameplay number lives here so the game can be balanced without touching logic.
## Track pacing, lane spacing and obstacle-density curves live here too, so
## TrackManager.gd only consumes them.

# --------------------------------------------------------------------------- world
const LANE_COUNT := 3
const LANE_X := 3.0                  # metres between lane centres
const TRACK_HALF_WIDTH := 5.2
const SPAWN_AHEAD := 210.0           # spawn content this far in front of the kart
const DESPAWN_BEHIND := 24.0         # free objects once this far behind the kart
const CHUNK_LENGTH := 22.0           # length of one content slice

# ------------------------------------------------------------ road / chunk pacing
const ROAD_CHUNKS := 8
const ROAD_CHUNK_LEN := 80.0
const ROAD_HALF_W := 7.0             # half width of the road slab
const ROAD_FLOOR_H := 0.4
const LANE_DIVIDER_X := 1.5          # lane divider offset from centre (LANE_X * 0.5)
const RAIL_X := 4.6                  # glowing guide rail offset
const WALL_X := 7.4                  # outer wall offset
const WALL_STRIP_X := 7.05           # neon strip on the outer wall
const ARCH_POST_X := 6.6             # tunnel arch post offset
const ARCH_COUNT := 4
const ARCH_FIRST_Z := 10.0
const ARCH_SPACING := 20.0
const PYLON_X := 8.4
const PYLON_COUNT := 4
const PYLON_FIRST_Z := 8.0
const PYLON_SPACING := 20.0

# ------------------------------------------------------ track content / density
const DIFFICULTY_DISTANCE := 2600.0  # distance at which difficulty reaches 1.0
const TWO_HAZARD_START := 0.25       # base chance of a two-hazard slice
const TWO_HAZARD_GROWTH := 0.55      # extra chance at full difficulty
const LATE_TWO_HAZARD_D := 0.75      # above this difficulty a second roll can add a hazard
const LATE_TWO_HAZARD_CHANCE := 0.25
const MAX_HAZARDS_PER_SLICE := 2     # never 3: one lane is always open
const RAMP_CHANCE := 0.06            # chance a spawned hazard is a ramp instead
const TRAIN_CHANCE_START := 0.06
const TRAIN_CHANCE_GROWTH := 0.14
const BLOCK_CHANCE_START := 0.16
const BLOCK_CHANCE_GROWTH := 0.16
const OVERHEAD_CHANCE := 0.24
const SLICE_JITTER := 3.0            # hazard z jitter inside a slice
const COIN_LINE_OFFSET := 4.0        # coin line starts this far behind the slice z
const COIN_SPACING := 2.6
const COIN_LINE_MIN := 4
const COIN_LINE_MAX := 7
const ITEM_BOX_SPACING := 320.0
const ITEM_BOX_Z_OFFSET := 8.0
const SPAWN_CURSOR_START := 40.0
const FIRST_ITEM_Z := 260.0

# ---------------------------------------------------------- pickups / collisions
const MAGNET_RADIUS := 15.0
const COIN_PICKUP_RADIUS := 2.1
const ITEM_BOX_PICKUP_RADIUS := 2.0
const RAMP_TRIGGER_Z := 1.6
const RAMP_TRIGGER_MAX_Y := 0.5
const NEAR_MISS_PASS_Z := 1.4
const NEAR_MISS_Z_WINDOW := 2.5
const NEAR_MISS_INNER_MARGIN := 0.2
const NEAR_MISS_OUTER_LANE := 0.8

# ------------------------------------------------------------------- speed ramp
const SPEED_START := 26.0
const SPEED_MAX := 72.0
const SPEED_RAMP_PER_M := 0.0072     # ~1 m/s gained every 139 m travelled
const SPEED_SMOOTH := 1.4            # how quickly actual speed chases target speed
const COUNTDOWN_TIME := 3.0          # 3-2-1 before every run, no level screens
const CRASH_SETTLE_TIME := 1.0       # crash tumble before the summary card

# ------------------------------------------------------------------------ player
const LANE_SWITCH_TIME := 0.12
const GRAVITY := 30.0
const JUMP_VELOCITY := 11.5
const JUMP_CUT := 0.55               # gravity multiplier while falling (snappier)
const SLIDE_TIME := 0.62
const PLAYER_HALF_W := 0.78
const PLAYER_HALF_D := 1.15
const PLAYER_HEIGHT := 1.85
const SLIDE_HEIGHT := 0.95
const PLAYER_Y := 0.0

# ---------------------------------------------- input buffer / ramp forgiveness
const INPUT_BUFFER_TIME := 0.14      # buffered lane/jump gestures survive this long
const STEER_LOCK_TIME := 0.07        # rapid double-swipes buffer behind this lock
const RAMP_LAUNCH_MULT := 1.45
const RAMP_EXIT_FORGIVE_TIME := 0.22 # forgiven hazard window after a ramp landing
const RAMP_EXIT_INVULN := 0.4        # i-frames granted when forgiveness is used

# drift (hold) and nitro (tap)
const DRIFT_HOLD_TIME := 0.32
const DRIFT_BOOST_TIME := 1.8
const DRIFT_BOOST_SPEED := 12.0
const DRIFT_MULT := 1.5
const NITRO_TIME := 3.0
const NITRO_SPEED := 20.0
const NITRO_MULT := 2.0
const NITRO_FILL_PER_COIN := 0.035
const NITRO_FILL_PER_NEAR_MISS := 0.06

# ----------------------------------------------------------------------- scoring
const SCORE_PER_METRE := 1.0
const COIN_SCORE := 10
const NEAR_MISS_SCORE := 25
const OVERTAKE_SCORE := 30
const RAMP_SCORE := 40
const MULT_DECAY_TIME := 9.0         # clean air time before multiplier drifts back to 1x
const MULT_MAX := 5.0

# ---------------------------------------------------------------- power-up timing
const MAGNET_TIME := 7.0
const SHIELD_TIME := 10.0
const EMP_TIME := 5.0
const TURBO_TIME := 4.0
const EMP_RIVAL_SLOW := 0.55         # rival speed multiplier while EMP is live

# -------------------------------------------------------------------- chaser drone
const CHASER_START_GAP := 22.0
const CHASER_MAX_GAP := 45.0
const CHASER_DRIFT := 0.35           # metres/s the drone closes by default
const CHASER_NEAR_MISS_PUSH := 1.4
const CHASER_COIN_PUSH := 0.12
const CHASER_EMP_PUSH := 9.0
const CHASER_CAUGHT_GAP := 2.6
const CHASER_TURBO_PUSH := 4.0
const CHASER_CLOSE_LOW_SPEED := 1.35   # close-rate multiplier at low speed
const CHASER_CLOSE_HIGH_SPEED := 0.75  # close-rate multiplier at top speed
const CHASER_CLOSE_MIN := 0.18
const CHASER_CLOSE_MAX := 0.60
const CHASER_WARN_GAP := 14.0          # telegraphs start below this gap
const CHASER_TELEGRAPH_MIN_DANGER := 0.25
const CHASER_BEEP_SLOW := 0.75
const CHASER_BEEP_FAST := 0.18

# ------------------------------------------------------------------------ rivals
const RIVAL_COUNT := 3
const RIVAL_SPAWN_AHEAD_MIN := 90.0
const RIVAL_SPAWN_AHEAD_MAX := 130.0
const RIVAL_RECYCLE_BEHIND := 80.0
const RIVAL_RECYCLE_AHEAD := 260.0
const RIVAL_BASE_SPEED_MIN := 0.94
const RIVAL_BASE_SPEED_MAX := 1.08
const RIVAL_RUBBER_RANGE := 60.0       # gap (m) at which rubber-banding saturates
const RIVAL_RUBBER_STRENGTH := 0.10    # speed-multiplier shift at saturation
const RIVAL_RUBBER_MIN := 0.88
const RIVAL_RUBBER_MAX := 1.14
const RIVAL_WEAVE_MIN := 2.2
const RIVAL_WEAVE_MAX := 5.0
const RIVAL_LANE_EASE := 0.18
const RIVAL_TELEGRAPH_TIME := 0.32
const RIVAL_TELEGRAPH_BLINK := 9.0
const RIVAL_TELEGRAPH_AUDIO_RANGE := 55.0
const RIVAL_TELEGRAPH_BEEP_COOLDOWN := 0.45

# ------------------------------------------------------------------------ camera
const CAM_FOV_BASE := 62.0
const CAM_FOV_SPEED := 80.0
const CAM_FOV_SHOWCASE := 50.0
const CAM_BOOST_FOV_KICK := 7.0
const CAM_BANK_PER_MPS := 0.008        # radians of bank per m/s lateral speed
const CAM_BANK_MAX := 0.13
const CAM_NEAR_MISS_SHAKE := 0.18
const CAM_LANDING_SHAKE := 0.10
const CAM_OFFSET_Y := 4.3
const CAM_OFFSET_Z := 8.2

# ------------------------------------------------------------------ object kinds
enum ObKind { LOW_BARRIER = 0, OVERHEAD_BAR = 1, BLOCK = 2, TRAIN = 3, RAMP = 4 }

# ---------------------------------------------------------------- power-up kinds
enum Power { NONE = -1, MAGNET = 0, SHIELD = 1, EMP = 2, TURBO = 3 }

const POWER_NAMES := ["MAGNET SHELL", "SHIELD BUBBLE", "EMP SHOCKWAVE", "HOVER TURBO"]
const POWER_COLORS := [
	Color(0.25, 0.85, 1.0),
	Color(0.45, 1.0, 0.6),
	Color(0.8, 0.45, 1.0),
	Color(1.0, 0.55, 0.15),
]

# ------------------------------------------------------------------------ palette
const COL_BG := Color(0.035, 0.04, 0.065)
const COL_PANEL := Color(0.07, 0.08, 0.12, 0.82)
const COL_CYAN := Color(0.2, 0.88, 1.0)
const COL_ORANGE := Color(1.0, 0.48, 0.1)
const COL_GOLD := Color(1.0, 0.82, 0.25)
const COL_DANGER := Color(1.0, 0.26, 0.32)
const COL_TEXT := Color(0.93, 0.95, 1.0)
const COL_TEXT_DIM := Color(0.62, 0.66, 0.76)

static func lane_pos(lane: int) -> float:
	return float(lane - 1) * LANE_X

static func clamp_lane(lane: int) -> int:
	return clampi(lane, 0, LANE_COUNT - 1)


# ------------------------------------------------------------- pacing / curves
## 0 at the start, 1 after DIFFICULTY_DISTANCE. Every density curve scales off this.
static func difficulty(distance: float) -> float:
	return clampf(distance / DIFFICULTY_DISTANCE, 0.0, 1.0)


## How many hazards a slice carries (1 or 2; never 3 so one lane stays open).
## roll_a feeds the late-difficulty extra roll, roll_b the base two-hazard roll.
static func hazard_count(d: float, roll_a: float, roll_b: float) -> int:
	var count := 1
	if roll_b < TWO_HAZARD_START + d * TWO_HAZARD_GROWTH:
		count = 2
	if d > LATE_TWO_HAZARD_D and roll_a < LATE_TWO_HAZARD_CHANCE:
		count = 2
	return mini(count, MAX_HAZARDS_PER_SLICE)


## Hazard kind roll for a difficulty value. Ramps are rolled separately.
static func pick_kind(d: float, roll: float) -> int:
	var r := roll
	var train_chance := TRAIN_CHANCE_START + d * TRAIN_CHANCE_GROWTH
	var block_chance := BLOCK_CHANCE_START + d * BLOCK_CHANCE_GROWTH
	if r < train_chance:
		return ObKind.TRAIN
	r -= train_chance
	if r < block_chance:
		return ObKind.BLOCK
	r -= block_chance
	if r < OVERHEAD_CHANCE:
		return ObKind.OVERHEAD_BAR
	return ObKind.LOW_BARRIER


## Clamped rubber-band speed multiplier for a rival.
## gap = rival.z - player.z: negative means the rival is ahead of the player.
static func rival_speed_mult(gap: float, base: float) -> float:
	var t := clampf(gap / RIVAL_RUBBER_RANGE, -1.0, 1.0)
	# rival ahead -> slow down, rival behind -> speed up, both clamped
	var offset := t * RIVAL_RUBBER_STRENGTH
	return clampf(base + offset, RIVAL_RUBBER_MIN, RIVAL_RUBBER_MAX)
