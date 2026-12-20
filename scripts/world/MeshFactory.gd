class_name MeshFactory
extends RefCounted
## Builds all 3D geometry + materials from primitives: no model files, no textures,
## fully offline and cheap (a whole kart is ~20 primitives).
##
## Materials are cached per (colour, emission, metallic, roughness, alpha) and meshes
## are cached per shape + size + material, so repeated boxes / coins / road pieces
## share one Mesh resource and one material (fewer state changes, low draw-call cost
## on mid-range Android).

static var _m_mat_cache: Dictionary = {}
static var _m_mesh_cache: Dictionary = {}
static var _m_prism_cache: Dictionary = {}


static func mat(color: Color, emission: float = 0.0, metallic: float = 0.1,
		roughness: float = 0.6, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%.2f" % [color.to_html(), emission, metallic, roughness, alpha]
	if _m_mat_cache.has(key):
		return _m_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.metallic = metallic
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_mat_cache[key] = m
	return m


static func _mat_key(color: Color, emission: float, metallic: float, roughness: float, alpha: float = 1.0) -> String:
	return "%s|%.2f|%.2f|%.2f|%.2f" % [color.to_html(), emission, metallic, roughness, alpha]


static func box(size: Vector3, color: Color, emission: float = 0.0,
		metallic: float = 0.1, roughness: float = 0.6, alpha: float = 1.0) -> MeshInstance3D:
	var key := "box|%.3f|%.3f|%.3f|%s" % [size.x, size.y, size.z, _mat_key(color, emission, metallic, roughness, alpha)]
	var mesh: BoxMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		mesh.material = mat(color, emission, metallic, roughness, alpha)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, true)


static func cyl(radius: float, height: float, color: Color, emission: float = 0.0,
		metallic: float = 0.1, roughness: float = 0.6, sides: int = 10) -> MeshInstance3D:
	var key := "cyl|%.3f|%.3f|%d|%s" % [radius, height, sides, _mat_key(color, emission, metallic, roughness)]
	var mesh: CylinderMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = sides
		mesh.material = mat(color, emission, metallic, roughness)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, true)


static func sphere(radius: float, color: Color, emission: float = 0.0,
		metallic: float = 0.1, roughness: float = 0.55) -> MeshInstance3D:
	var key := "sphere|%.3f|%s" % [radius, _mat_key(color, emission, metallic, roughness)]
	var mesh: SphereMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 14
		mesh.rings = 8
		mesh.material = mat(color, emission, metallic, roughness)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, true)


static func capsule(radius: float, height: float, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var key := "capsule|%.3f|%.3f|%s" % [radius, height, _mat_key(color, emission, 0.1, 0.6)]
	var mesh: CapsuleMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = height
		mesh.radial_segments = 10
		mesh.rings = 6
		mesh.material = mat(color, emission)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, true)


static func torus(inner: float, outer: float, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var key := "torus|%.3f|%.3f|%s" % [inner, outer, _mat_key(color, emission, 0.1, 0.6)]
	var mesh: TorusMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = outer
		mesh.rings = 16
		mesh.ring_segments = 8
		mesh.material = mat(color, emission)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, false)


static func prism(w: float, h: float, d: float, color: Color, emission: float = 0.0) -> MeshInstance3D:
	# A slanted wedge: flat bottom, full-height back, ramp rising toward the front.
	var key := "prism|%.3f|%.3f|%.3f|%s" % [w, h, d, _mat_key(color, emission, 0.2, 0.55)]
	var mesh: ArrayMesh = _m_prism_cache.get(key)
	if mesh == null:
		mesh = _build_prism_mesh(w, h, d, color, emission)
		_m_prism_cache[key] = mesh
	return _instance(mesh, true)


static func _build_prism_mesh(w: float, h: float, d: float, color: Color, emission: float) -> ArrayMesh:
	# Vertices: bottom quad (0..3) then top edge (4..5) at back-top.
	var hw := w * 0.5
	var hd := d * 0.5
	var v := [
		Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd),
		Vector3(-hw, h, -hd), Vector3(hw, h, -hd),
	]
	# triangles with explicit outward normals
	var tris := [
		[[0, 2, 1], [0, 3, 2]],                                          # bottom
		[[0, 1, 5], [0, 5, 4]],                                          # back
		[[2, 3, 4], [2, 4, 5]],                                          # front slope
		[[0, 4, 3]],                                                     # left side
		[[1, 2, 5]],                                                     # right side
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for group in tris:
		for tri in group:
			var a: Vector3 = v[tri[0]]
			var b: Vector3 = v[tri[1]]
			var c: Vector3 = v[tri[2]]
			var n := (b - a).cross(c - a).normalized()
			for idx in tri:
				st.set_normal(n)
				st.add_vertex(v[idx])
	var arrays := st.commit()
	arrays.surface_set_material(0, mat(color, emission, 0.2, 0.55))
	return arrays


static func quad(w: float, h: float, color: Color, emission: float = 0.0,
		alpha: float = 1.0) -> MeshInstance3D:
	var key := "quad|%.3f|%.3f|%s" % [w, h, _mat_key(color, emission, 0.0, 1.0, alpha)]
	var mesh: QuadMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = QuadMesh.new()
		mesh.size = Vector2(w, h)
		mesh.material = mat(color, emission, 0.0, 1.0, alpha)
		_m_mesh_cache[key] = mesh
	return _instance(mesh, false)


static func rounded_box(size: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	return box(size, color, emission, 0.25, 0.45)


## Unshaded, cached material for flat decals (ground shadows). Ignores scene lighting
## so a shadow stays dark and readable even in bright fog or under a boost flash.
static func flat_mat(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "flat|%s|%.2f" % [color.to_html(), alpha]
	if _m_mat_cache.has(key):
		return _m_mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	_m_mat_cache[key] = m
	return m


## Flat soft blob shadow lying on the road (rotation -90 on X faces up).
static func ground_shadow(w: float, d: float, alpha: float = 0.5) -> MeshInstance3D:
	var key := "gshadow|%.2f|%.2f|%.2f" % [w, d, alpha]
	var mesh: QuadMesh = _m_mesh_cache.get(key)
	if mesh == null:
		mesh = QuadMesh.new()
		mesh.size = Vector2(w, d)
		mesh.material = flat_mat(Color(0, 0, 0), alpha)
		_m_mesh_cache[key] = mesh
	var mi := _instance(mesh, false)
	mi.rotation_degrees.x = -90.0
	return mi


## Flat emissive ring lying on the road (torus in the XZ plane, no shadow cast).
static func ground_ring(inner: float, outer: float, color: Color, emission: float = 2.2) -> MeshInstance3D:
	var mi := torus(inner, outer, color, emission)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _instance(mesh: Mesh, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Number of distinct cached meshes / materials (used by the headless test).
static func cache_size() -> Dictionary:
	return {"meshes": _m_mesh_cache.size() + _m_prism_cache.size(), "materials": _m_mat_cache.size()}


static func clear_caches() -> void:
	_m_mat_cache.clear()
	_m_mesh_cache.clear()
	_m_prism_cache.clear()
