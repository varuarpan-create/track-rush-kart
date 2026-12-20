class_name Appearance
extends RefCounted
## appearance = Catalog.build_appearance(equipped)
## Appearance.build(appearance) -> Node3D
##
## One builder used by: the player kart, the 3 rival karts, the locker turntable
## preview and the chaser drone. Edit the colours/styles here; the wardrobe picker
## picks them up automatically.

# ---------------------------------------------------------------------- kart
static func build_kart(app: Dictionary, with_rider: bool = true, with_trail: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "KartModel"

	var kart: Dictionary = app.get("kart", {})
	var outfit: Dictionary = app.get("outfit", {})
	var character: Dictionary = app.get("character", {})
	var trail: Dictionary = app.get("trail", {})

	var kp: Dictionary = kart.get("palette", {})
	var main: Color = kp.get("main", Color("#1b2233"))
	var accent: Color = kp.get("accent", Tuning.COL_CYAN)
	var kart_style: String = kart.get("style", "sleek")

	# ---- chassis
	var body := MeshFactory.box(Vector3(1.6, 0.28, 3.0), main, 0.12, 0.7, 0.35)
	body.position = Vector3(0, 0.42, 0)
	root.add_child(body)

	var nose := MeshFactory.prism(1.4, 0.34, 0.8, main, 0.12)
	nose.position = Vector3(0, 0.30, -1.75)
	nose.rotation_degrees.y = 180.0
	root.add_child(nose)

	var cockpit := MeshFactory.box(Vector3(1.1, 0.3, 1.2), main.darkened(0.25), 0.1, 0.6, 0.3)
	cockpit.position = Vector3(0, 0.62, 0.3)
	root.add_child(cockpit)

	# ---- side rails (vary by chassis style)
	var rail_y := 0.55
	var rail_h := 0.14
	var rail_len := 2.9
	match kart_style:
		"heavy":
			rail_h = 0.26
			rail_len = 2.6
		"hover":
			rail_h = 0.08
		"phoenix":
			rail_h = 0.2
	for side in [-1.0, 1.0]:
		var rail := MeshFactory.box(Vector3(0.14, rail_h, rail_len), accent, 1.6, 0.3, 0.3)
		rail.position = Vector3(side * 0.82, rail_y, 0.05)
		root.add_child(rail)

	# ---- hover pads instead of wheels
	for sx in [-1.0, 1.0]:
		for sz in [-1.15, 1.15]:
			var pad := MeshFactory.cyl(0.30, 0.12, accent, 1.2, 0.2, 0.4)
			pad.position = Vector3(sx * 0.78, 0.12, sz)
			root.add_child(pad)

	# ---- thrusters
	for sx in [-1.0, 1.0]:
		var thr := MeshFactory.cyl(0.16, 0.5, accent, 2.2, 0.4, 0.3)
		thr.rotation_degrees.x = 90.0
		thr.position = Vector3(sx * 0.58, 0.48, 1.62)
		root.add_child(thr)
		var ring := MeshFactory.torus(0.14, 0.22, accent, 2.6)
		ring.position = Vector3(sx * 0.58, 0.48, 1.86)
		root.add_child(ring)

	# ---- underglow strip (the neon identity of the kart)
	var glow := MeshFactory.box(Vector3(1.5, 0.05, 2.9), accent, 2.4)
	glow.position = Vector3(0, 0.08, 0)
	root.add_child(glow)

	# ---- rider
	if with_rider:
		_build_rider(root, outfit, character)

	# ---- trail
	if with_trail:
		_build_trail(root, trail)

	return root


# ------------------------------------------------------------- ground marker
## Grounded shadow + accent ring. Built as a separate node so PlayerKart and Rival can
## keep it on the road while the kart bobs or jumps:
##     fx.position.y = -kart_y   (children sit at Tuning.GROUND_MARKER_Y)
static func build_ground_marker(accent: Color, radius: float = 1.15, ring_width: float = 0.1) -> Node3D:
	var fx := Node3D.new()
	fx.name = "GroundFx"
	var blob := MeshFactory.ground_shadow(radius * 2.1, radius * 3.3, 0.5)
	blob.name = "Shadow"
	blob.position = Vector3(0, Tuning.GROUND_MARKER_Y, 0.15)
	fx.add_child(blob)
	var ring := MeshFactory.ground_ring(radius, radius + ring_width, accent, 2.2)
	ring.name = "Ring"
	ring.position = Vector3(0, Tuning.GROUND_MARKER_Y + 0.005, 0)
	fx.add_child(ring)
	return fx


# -------------------------------------------------------------------- rider
static func _build_rider(root: Node3D, outfit: Dictionary, character: Dictionary) -> void:
	var rider := Node3D.new()
	rider.name = "Rider"
	rider.position = Vector3(0, 0.78, 0.55)
	root.add_child(rider)

	var op: Dictionary = outfit.get("palette", {})
	var suit: Color = op.get("main", Color("#1d2433"))
	var suit2: Color = op.get("second", Color("#ff7a1a"))
	var ostyle: String = outfit.get("style", "hoodie")

	# torso (colour + bulk vary by outfit style)
	var bulk := 0.34
	match ostyle:
		"armor", "heavy":
			bulk = 0.42
		"holo", "apex":
			bulk = 0.30
	var torso := MeshFactory.capsule(bulk, 0.62, suit)
	torso.position = Vector3(0, 0.42, 0)
	rider.add_child(torso)

	# stripe / chest light
	var stripe := MeshFactory.box(Vector3(bulk * 1.05, 0.08, bulk * 1.05), suit2, 1.4)
	stripe.position = Vector3(0, 0.46, 0)
	rider.add_child(stripe)

	# arms
	for side in [-1.0, 1.0]:
		var arm := MeshFactory.capsule(bulk * 0.32, 0.48, suit2)
		arm.position = Vector3(side * (bulk + 0.1), 0.42, -0.14)
		arm.rotation_degrees.x = -38.0
		rider.add_child(arm)

	# helmet / head
	var cp: Dictionary = character.get("palette", {})
	var skin: Color = cp.get("main", Color("#e8b48c"))
	var hair: Color = cp.get("second", Color("#1a1a22"))
	var visor: Color = cp.get("accent", Tuning.COL_CYAN)
	var cstyle: String = character.get("style", "visor")

	var head := MeshFactory.sphere(0.22, skin, 0.05)
	head.position = Vector3(0, 0.92, 0)
	rider.add_child(head)

	match cstyle:
		"visor":
			var v := MeshFactory.box(Vector3(0.34, 0.1, 0.16), visor, 2.0)
			v.position = Vector3(0, 0.95, -0.15)
			rider.add_child(v)
			var cap := MeshFactory.sphere(0.24, hair, 0.1)
			cap.scale = Vector3(1.05, 0.6, 1.05)
			cap.position = Vector3(0, 1.02, 0.03)
			rider.add_child(cap)
		"hair", "mohawk":
			var f := MeshFactory.sphere(0.24, hair, 0.1)
			f.scale = Vector3(1.05, 0.75, 1.05)
			f.position = Vector3(0, 1.0, 0.02)
			rider.add_child(f)
			if cstyle == "mohawk":
				var m1 := MeshFactory.box(Vector3(0.07, 0.3, 0.3), visor, 1.2)
				m1.position = Vector3(0, 1.18, 0)
				rider.add_child(m1)
		"mask":
			var v2 := MeshFactory.box(Vector3(0.36, 0.16, 0.14), hair, 0.6)
			v2.position = Vector3(0, 0.96, -0.14)
			rider.add_child(v2)
		"helmet", "android":
			var helm := MeshFactory.sphere(0.27, skin, 0.4, 0.8, 0.25)
			helm.position = Vector3(0, 0.94, 0)
			rider.add_child(helm)
			var face := MeshFactory.box(Vector3(0.3, 0.12, 0.08), visor, 2.4)
			face.position = Vector3(0, 0.94, -0.22)
			rider.add_child(face)
		"ghost", "legend":
			var a := MeshFactory.sphere(0.26, skin, 1.0, 0.2, 0.4)
			a.position = Vector3(0, 0.94, 0)
			rider.add_child(a)
			var eye := MeshFactory.box(Vector3(0.26, 0.06, 0.08), visor, 3.0)
			eye.position = Vector3(0, 0.96, -0.2)
			rider.add_child(eye)
		_:
			var v3 := MeshFactory.box(Vector3(0.34, 0.1, 0.16), visor, 2.0)
			v3.position = Vector3(0, 0.95, -0.15)
			rider.add_child(v3)


# -------------------------------------------------------------------- trail
static func _build_trail(root: Node3D, trail: Dictionary) -> void:
	var tp: Dictionary = trail.get("palette", {})
	var c: Color = tp.get("main", Color("#ffb703"))
	var b: Color = tp.get("second", Color("#ff5400"))
	var fx: String = trail.get("style", "sparks")
	var t := Node3D.new()
	t.name = "Trail"
	root.add_child(t)

	match fx:
		"ribbon", "plasma", "void", "rainbow":
			# long glowing ribbons behind the thrusters
			for side in [-1.0, 1.0]:
				var rib := MeshFactory.box(Vector3(0.07, 0.03, 2.4), c if side > 0 else b, 2.6)
				rib.position = Vector3(side * 0.58, 0.42, 2.9)
				t.add_child(rib)
		"dust":
			for side in [-1.0, 1.0]:
				var d := MeshFactory.sphere(0.24, b, 0.15)
				d.scale = Vector3(1.0, 0.6, 2.2)
				d.position = Vector3(side * 0.58, 0.25, 2.8)
				t.add_child(d)
		_:
			# sparks: small stacked quads
			for i in 3:
				var s := MeshFactory.box(Vector3(0.08, 0.08, 0.5), c if i % 2 == 0 else b, 3.0)
				s.position = Vector3(0, 0.45, 2.0 + i * 0.55)
				t.add_child(s)


# -------------------------------------------------------------------- chaser
static func build_chaser() -> Node3D:
	var root := Node3D.new()
	root.name = "ChaserModel"
	var body := MeshFactory.box(Vector3(1.3, 0.3, 1.1), Color("#2b1114"), 0.3, 0.6, 0.35)
	body.position = Vector3(0, 0, 0)
	root.add_child(body)
	var eye := MeshFactory.box(Vector3(0.8, 0.14, 0.1), Tuning.COL_DANGER, 3.0)
	eye.name = "Eye"
	eye.position = Vector3(0, -0.05, -0.5)
	root.add_child(eye)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var arm := MeshFactory.box(Vector3(0.4, 0.06, 0.06), Color("#666c78"), 0.1, 0.7, 0.3)
			arm.position = Vector3(sx * 0.72, 0.15, sz * 0.4)
			root.add_child(arm)
			var rotor := MeshFactory.cyl(0.16, 0.04, Color("#9aa0ab"), 1.4, 0.5, 0.3, 4)
			rotor.position = Vector3(sx * 0.9, 0.2, sz * 0.4)
			root.add_child(rotor)
	return root


## Rival preset appearances (AI racers ride fixed loadouts).
static func rival_appearance(index: int) -> Dictionary:
	var palettes := [
		{"outfit": "outfit_varsity", "character": "char_punk", "kart": "kart_neon", "trail": "trail_ribbon"},
		{"outfit": "outfit_tracksuit", "character": "char_mohawk", "kart": "kart_heavy", "trail": "trail_dust"},
		{"outfit": "outfit_cyberarmor", "character": "char_oni", "kart": "kart_hover", "trail": "trail_plasma"},
	]
	var pick: Dictionary = palettes[clampi(index, 0, palettes.size() - 1)]
	return Catalog.build_appearance(pick)
