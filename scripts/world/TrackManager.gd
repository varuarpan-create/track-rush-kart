class_name TrackManager
extends Node3D
## TrackManager — the endless track: recycled road chunks + pooled hazards, coins and
## item boxes. Nothing is instantiated during a run (pools only), nothing is destroyed.
##
## Endless design: there are no levels. `spawn_cursor` walks forward forever and the
## difficulty curve reads straight off GameState.run_distance. All pacing, lane spacing
## and obstacle-density curves live in Tuning.gd; this script only consumes them.

signal coin_picked
signal power_picked(power: int)
signal near_miss_passed

var obstacles: Array[Obstacle] = []
var coins: Array[Coin] = []
var boxes: Array[ItemBox] = []
var road: Array[Node3D] = []

var _pools: Dictionary = {}          # kind -> ObjectPool
var _coin_pool: ObjectPool
var _box_pool: ObjectPool
var _spawn_cursor: float = 0.0
var _next_item_z: float = 0.0
var _rng := RandomNumberGenerator.new()
var _player: PlayerKart


func setup(player: PlayerKart) -> void:
	_player = player
	_rng.randomize()
	_build_environment()
	_build_road()
	_make_pools()


# ------------------------------------------------------------------ world build
func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(0.75, 0.82, 1.0)
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.shadow_enabled = bool(SaveManager.setting("shadows", true))
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_road() -> void:
	for i in Tuning.ROAD_CHUNKS:
		var chunk := _make_road_chunk(i)
		chunk.position.z = -float(i) * Tuning.ROAD_CHUNK_LEN
		add_child(chunk)
		road.append(chunk)


func _make_road_chunk(index: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "Road_%d" % index
	var chunk_len := Tuning.ROAD_CHUNK_LEN

	# track surface (a little lighter than the fog floor so lanes read at speed)
	var floor_mesh := MeshFactory.box(Vector3(Tuning.ROAD_HALF_W * 2.0, Tuning.ROAD_FLOOR_H, chunk_len),
		Color("#141926"), 0.04, 0.2, 0.8)
	floor_mesh.position = Vector3(0, -Tuning.ROAD_FLOOR_H * 0.5, -chunk_len * 0.5)
	chunk.add_child(floor_mesh)

	# rails (glowing guide lines both sides of the runnable lanes)
	for side in [-1.0, 1.0]:
		var rail := MeshFactory.box(Vector3(0.22, 0.16, chunk_len), Tuning.COL_CYAN, 2.0)
		rail.position = Vector3(side * Tuning.RAIL_X, 0.02, -chunk_len * 0.5)
		chunk.add_child(rail)

	# lane dividers at the midpoint between lane centres
	for lx in [-Tuning.LANE_DIVIDER_X, Tuning.LANE_DIVIDER_X]:
		var div := MeshFactory.box(Vector3(0.07, 0.03, chunk_len), Color(0.58, 0.64, 0.78), 0.55)
		div.position = Vector3(lx, 0.02, -chunk_len * 0.5)
		chunk.add_child(div)

	# outer walls with neon strips
	for side in [-1.0, 1.0]:
		var wall := MeshFactory.box(Vector3(0.6, 3.0, chunk_len), Color("#1b2130"), 0.08, 0.2, 0.9)
		wall.position = Vector3(side * Tuning.WALL_X, 1.4, -chunk_len * 0.5)
		chunk.add_child(wall)
		var strip := MeshFactory.box(Vector3(0.1, 0.14, chunk_len), Tuning.COL_ORANGE, 1.6)
		strip.position = Vector3(side * Tuning.WALL_STRIP_X, 2.1, -chunk_len * 0.5)
		chunk.add_child(strip)

	# tunnel arch every ARCH_SPACING metres: reads as motion + gives the night-tunnel look
	for a in Tuning.ARCH_COUNT:
		var arch := Node3D.new()
		arch.position = Vector3(0, 0, -(Tuning.ARCH_FIRST_Z + a * Tuning.ARCH_SPACING))
		chunk.add_child(arch)
		for side in [-1.0, 1.0]:
			var post := MeshFactory.box(Vector3(0.3, 5.0, 0.3), Color("#161a26"), 0.1, 0.4, 0.5)
			post.position = Vector3(side * Tuning.ARCH_POST_X, 2.5, 0)
			arch.add_child(post)
			var lamp := MeshFactory.box(Vector3(0.34, 0.2, 0.34), Tuning.COL_CYAN, 3.0)
			lamp.position = Vector3(side * Tuning.ARCH_POST_X, 4.2, 0)
			arch.add_child(lamp)
		var beam := MeshFactory.box(Vector3(13.6, 0.32, 0.32), Color("#12161f"), 0.1, 0.4, 0.5)
		beam.position = Vector3(0, 4.95, 0)
		arch.add_child(beam)

	# side pylons for depth
	for p in Tuning.PYLON_COUNT:
		var side := 1.0 if (p % 2 == 0) else -1.0
		var py := MeshFactory.box(Vector3(0.16, 2.2, 0.16), Color("#1d2433"), 0.6)
		py.position = Vector3(side * Tuning.PYLON_X, 1.1, -(Tuning.PYLON_FIRST_Z + p * Tuning.PYLON_SPACING))
		chunk.add_child(py)
	return chunk


func _make_pools() -> void:
	for kind in [Tuning.ObKind.LOW_BARRIER, Tuning.ObKind.OVERHEAD_BAR, Tuning.ObKind.BLOCK,
			Tuning.ObKind.TRAIN, Tuning.ObKind.RAMP]:
		_pools[kind] = _pool_for(kind)
	_coin_pool = ObjectPool.new(self, _new_coin, "Coin")
	_box_pool = ObjectPool.new(self, _new_box, "Box")


func _pool_for(kind: int) -> ObjectPool:
	var factory := func() -> Node:
		var o := Obstacle.new()
		o.build(kind)
		o.visible = false
		return o
	return ObjectPool.new(self, factory, "Ob%d" % kind)


func _new_coin() -> Node:
	var c := Coin.new()
	c.build()
	c.visible = false
	return c


func _new_box() -> Node:
	var b := ItemBox.new()
	b.build()
	b.visible = false
	return b


# --------------------------------------------------------------------- lifecycle
func reset() -> void:
	for o in obstacles:
		_pools[o.kind].release(o)
	obstacles.clear()
	for c in coins:
		_coin_pool.release(c)
	coins.clear()
	for b in boxes:
		_box_pool.release(b)
	boxes.clear()

	_spawn_cursor = -Tuning.SPAWN_CURSOR_START
	_next_item_z = -Tuning.FIRST_ITEM_Z
	_rng.seed = randi()
	for i in road.size():
		road[i].position.z = -float(i) * Tuning.ROAD_CHUNK_LEN
	_spawn_until(-Tuning.SPAWN_AHEAD)


## Called every physics frame while RUNNING.
func tick(delta: float, kart: PlayerKart) -> void:
	_scroll_road(kart)
	_spawn_until(kart.position.z - Tuning.SPAWN_AHEAD)
	_update_objects(delta, kart)
	_check_collisions(kart)


func _scroll_road(kart: PlayerKart) -> void:
	var total := Tuning.ROAD_CHUNK_LEN * Tuning.ROAD_CHUNKS
	for chunk in road:
		if chunk.position.z > kart.position.z + Tuning.ROAD_CHUNK_LEN * 1.5:
			chunk.position.z -= total


func _spawn_until(target_z: float) -> void:
	while _spawn_cursor > target_z:
		_spawn_slice(_spawn_cursor)
		_spawn_cursor -= Tuning.CHUNK_LENGTH


# ---------------------------------------------------------------------- spawning
func _spawn_slice(z: float) -> void:
	var d := Tuning.difficulty(GameState.run_distance)
	var blocked_lanes: Array = [0, 1, 2]
	_shuffle(blocked_lanes)

	var count := Tuning.hazard_count(d, _rng.randf(), _rng.randf())
	var hazard_lanes: Array = []
	for i in count:
		var lane: int = blocked_lanes[i]
		hazard_lanes.append(lane)
		if _rng.randf() < Tuning.RAMP_CHANCE:
			_spawn_obstacle(Tuning.ObKind.RAMP, lane, z)
		else:
			var kind := Tuning.pick_kind(d, _rng.randf())
			_spawn_obstacle(kind, lane, z + _rng.randf_range(-Tuning.SLICE_JITTER, Tuning.SLICE_JITTER))

	# coins on a lane that is (usually) clear
	var coin_lane := 1
	for tries in 4:
		var candidate: int = _rng.randi_range(0, 2)
		if not hazard_lanes.has(candidate):
			coin_lane = candidate
			break
	_spawn_coin_line(coin_lane, z - Tuning.COIN_LINE_OFFSET)

	# item box
	if z < _next_item_z:
		var box_lane: int = _rng.randi_range(0, 2)
		var b: ItemBox = _box_pool.acquire()
		b.place(box_lane, z - Tuning.ITEM_BOX_Z_OFFSET)
		boxes.append(b)
		_next_item_z = z - Tuning.ITEM_BOX_SPACING


func _spawn_obstacle(kind: int, lane: int, z: float) -> void:
	var o: Obstacle = _pools[kind].acquire()
	o.place(lane, z)
	obstacles.append(o)


func _spawn_coin_line(lane: int, z: float) -> void:
	var n := _rng.randi_range(Tuning.COIN_LINE_MIN, Tuning.COIN_LINE_MAX)
	for i in n:
		var c: Coin = _coin_pool.acquire()
		var zz := z - float(i) * Tuning.COIN_SPACING
		c.place(lane, zz, 1.05)
		coins.append(c)


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ------------------------------------------------------------------ per frame
func _update_objects(delta: float, kart: PlayerKart) -> void:
	var kill_z := kart.position.z + Tuning.DESPAWN_BEHIND

	for i in range(obstacles.size() - 1, -1, -1):
		var o := obstacles[i]
		if not is_instance_valid(o):
			obstacles.remove_at(i)
			continue
		if o.position.z > kill_z:
			_pools[o.kind].release(o)
			obstacles.remove_at(i)
			continue
		# near miss accounting once the hazard is behind the kart
		if not o.scored and o.kind != Tuning.ObKind.RAMP and o.position.z > kart.position.z + Tuning.NEAR_MISS_PASS_Z:
			o.scored = true
			if kart.alive and o.near_miss_ok(kart.hitbox()):
				GameState.add_near_miss()
				GameState.toast_msg("NEAR MISS")
				AudioSys.play("slide", 1.5, -14.0)
				near_miss_passed.emit()

	for i in range(coins.size() - 1, -1, -1):
		var c := coins[i]
		if not is_instance_valid(c):
			coins.remove_at(i)
			continue
		if c.position.z > kill_z or c.collected:
			_coin_pool.release(c)
			coins.remove_at(i)
			continue
		c.tick(delta, kart)

	for i in range(boxes.size() - 1, -1, -1):
		var b := boxes[i]
		if not is_instance_valid(b):
			boxes.remove_at(i)
			continue
		if b.position.z > kill_z or b.taken:
			_box_pool.release(b)
			boxes.remove_at(i)
			continue
		b.tick(delta)


func _check_collisions(kart: PlayerKart) -> void:
	if not kart.alive:
		return
	var box := kart.hitbox()

	for o in obstacles:
		if not is_instance_valid(o) or not o.active:
			continue
		# ramps launch instead of blocking
		if o.kind == Tuning.ObKind.RAMP:
			if absf(o.position.z - kart.position.z) < Tuning.RAMP_TRIGGER_Z and o.lane == kart.lane \
					and kart.y < Tuning.RAMP_TRIGGER_MAX_Y:
				if not o.scored:
					o.scored = true
					kart.apply_ramp_launch()
			continue
		if o.blocks(box):
			if kart.take_hit("hazard"):
				return

	# coins
	var pickup := Tuning.COIN_PICKUP_RADIUS
	for c in coins:
		if not is_instance_valid(c) or not c.active or c.collected:
			continue
		if kart.magnet_active:
			if c.position.distance_to(kart.position + Vector3(0, 1, 0)) < Tuning.MAGNET_RADIUS:
				c.magnet_pull = true
		var dist := c.position.distance_to(kart.position + Vector3(0, 1.0, 0))
		if dist < pickup:
			c.collected = true
			GameState.add_coin()
			kart.nitro = minf(1.0, kart.nitro + Tuning.NITRO_FILL_PER_COIN)
			AudioSys.play_coin()
			coin_picked.emit()

	# item boxes
	for b in boxes:
		if not is_instance_valid(b) or not b.active or b.taken:
			continue
		if b.position.distance_to(kart.position + Vector3(0, 1.0, 0)) < Tuning.ITEM_BOX_PICKUP_RADIUS:
			b.taken = true
			var p := _rng.randi_range(0, 3)
			kart.grant_power(p)
			power_picked.emit(p)


func set_shadows(on: bool) -> void:
	var sun := get_node_or_null("Sun")
	if sun:
		sun.shadow_enabled = on


## Shift every world-space object by +Z so a multi-kilometre run never loses float
## precision. Called from the run coordinator roughly every 10 km.
func rebase(shift: float) -> void:
	_spawn_cursor += shift
	_next_item_z += shift
	for o in obstacles:
		o.position.z += shift
	for c in coins:
		c.position.z += shift
	for b in boxes:
		b.position.z += shift
	for chunk in road:
		chunk.position.z += shift


func obstacle_count() -> int:
	return obstacles.size()


func coin_count() -> int:
	return coins.size()
