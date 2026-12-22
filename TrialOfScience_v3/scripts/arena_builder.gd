class_name ArenaBuilder
extends Node3D
## Builds the 18x-area Dark Cosmic Observatory Diamond Map (anti-slop value hierarchy).
## Uses procedural slate & soft blob-shadow textures, MultiMesh props, and matte walls.

const GC := preload("res://scripts/game_constants.gd")

var _tex_slate: ImageTexture
var _tex_shadow: ImageTexture

var _mat_ground: StandardMaterial3D
var _mat_lane: StandardMaterial3D
var _mat_curb: StandardMaterial3D
var _mat_wall_base: StandardMaterial3D
var _mat_wall_cap: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_armor: StandardMaterial3D
var _mat_armor_dark: StandardMaterial3D
var _mat_shadow: StandardMaterial3D
var _mat_baffle: StandardMaterial3D

var _mat_alpha_core: StandardMaterial3D
var _mat_omega_core: StandardMaterial3D
var _mat_gold_core: StandardMaterial3D
var _mat_prism_core: StandardMaterial3D
var _mat_myth_core: StandardMaterial3D
var _mat_singularity: StandardMaterial3D
var _mat_cycle_core: StandardMaterial3D
var _mat_star: StandardMaterial3D

var _bond_pivot: Node3D
var _bond_rings: Array[Node3D] = []
var _reactor_rings: Array[Node3D] = []
var _tower_halos: Array[Node3D] = []
var _prism_pivots: Array[Node3D] = []
var _prism_orbits: Array[Node3D] = []
var _singularity_rings: Array[Node3D] = []
var _electron_entries: Array[Dictionary] = []

var wall_colliders: Array[Dictionary] = []
var tower_map_points: Array[Dictionary] = []
var electron_map_points: Array[Dictionary] = []
var _tower_count: int = 0
var _electron_count: int = 0


func build_arena() -> void:
	_generate_procedural_textures()
	_init_materials()
	_build_starfield()
	_build_outer_asteroids()
	_build_platform_and_terraces()
	_build_three_lanes()
	_build_jungle_walls()
	_build_sensor_baffles()
	_build_myth_camps()
	_build_team_base(1.0, GC.TEAM_ALPHA, _mat_alpha_core)
	_build_team_base(-1.0, GC.TEAM_OMEGA, _mat_omega_core)
	_build_team_towers(1.0, _mat_alpha_core)
	_build_team_towers(-1.0, _mat_omega_core)
	_build_covalent_center()
	_build_catalytic_prisms()
	_build_singularity_horizon()
	_build_electrons(1.0, _mat_alpha_core)
	_build_electrons(-1.0, _mat_omega_core)


func update_arena(delta: float, cycle_col: Color, speed: float, elapsed: float) -> void:
	_mat_cycle_core.emission = cycle_col
	_mat_cycle_core.albedo_color = cycle_col.lerp(Color.WHITE, 0.14)
	_mat_cycle_core.emission_energy_multiplier = 2.25 + 0.28 * sin(elapsed * 2.1)

	if _bond_pivot != null:
		_bond_pivot.rotation.y += delta * 0.42 * speed
		_bond_pivot.position.y = 8.4 + 0.55 * sin(elapsed * 1.4)

	for i: int in range(_bond_rings.size()):
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		_bond_rings[i].rotation.y += delta * (0.35 + 0.14 * float(i)) * dir * speed
		_bond_rings[i].rotation.z += delta * 0.12 * dir

	for i: int in range(_reactor_rings.size()):
		var rdir: float = 1.0 if (i % 2 == 0) else -1.0
		_reactor_rings[i].rotation.y += delta * 0.50 * rdir

	for i: int in range(_tower_halos.size()):
		_tower_halos[i].rotation.y += delta * 0.65 * (1.0 if (i % 2 == 0) else -1.0)

	for i: int in range(_prism_pivots.size()):
		_prism_pivots[i].rotation.y += delta * 0.68 * (1.0 if (i % 2 == 0) else -1.0)
		_prism_pivots[i].position.y = 4.6 + 0.45 * sin(elapsed * 1.8 + float(i))

	for i: int in range(_prism_orbits.size()):
		_prism_orbits[i].rotation.y -= delta * 0.85

	for i: int in range(_singularity_rings.size()):
		_singularity_rings[i].rotation.z += delta * (0.24 + 0.10 * float(i)) * (1.0 if i == 0 else -1.0)

	for i: int in range(_electron_entries.size()):
		var e: Dictionary = _electron_entries[i]
		var node: Node3D = e["node"] as Node3D
		var t: float = fposmod(elapsed * float(e["speed"]) + float(e["offset"]), 1.0)
		var pp: float = 1.0 - absf(t * 2.0 - 1.0)
		var s_p: Vector3 = e["start"]
		var e_p: Vector3 = e["end"]
		var sv: Vector3 = e["side"]
		var pos: Vector3 = s_p.lerp(e_p, pp) + sv * (sin(elapsed * 1.4 + float(e["phase"])) * 1.2)
		node.position = Vector3(pos.x, 0.0, pos.z)
		electron_map_points[i]["pos"] = node.position


func get_shadow_material() -> StandardMaterial3D:
	return _mat_shadow


func get_summary_counts() -> Dictionary:
	return {
		"towers": _tower_count,
		"electrons": _electron_count,
		"walls": wall_colliders.size(),
		"mid_span_m": GC.BASE_Z * 2.0
	}


func _generate_procedural_textures() -> void:
	# Subtle matte laboratory stone-tile texture (eliminates plastic flat AI-slop ground)
	var img: Image = Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 202612
	for y: int in range(128):
		for x: int in range(128):
			var grain: float = rng.randf_range(-0.025, 0.025)
			var seam: bool = (x % 32 == 0) or (y % 32 == 0) or (x % 64 == 1)
			var bevel: bool = (x % 32 == 1) or (y % 32 == 1)
			var v: float = 0.88 + grain
			if seam:
				v = 0.72
			elif bevel:
				v = 0.96
			img.set_pixel(x, y, Color(v * 0.95, v * 0.98, v * 1.03, 1.0))
	img.generate_mipmaps()
	_tex_slate = ImageTexture.create_from_image(img)

	# Soft radial fake blob shadow (0 shadow-map cost on Intel UHD!)
	var sh: Image = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var dx: float = (float(x) - 31.5) / 31.5
			var dy: float = (float(y) - 31.5) / 31.5
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf((1.0 - d) * 1.25, 0.0, 1.0)
			sh.set_pixel(x, y, Color(0.01, 0.02, 0.04, a * a * 0.56))
	sh.generate_mipmaps()
	_tex_shadow = ImageTexture.create_from_image(sh)


func _init_materials() -> void:
	_mat_ground = GC.make_matte_material(GC.GROUND_SLATE, 0.90, 0.12, _tex_slate, Vector3(48.0, 48.0, 1.0))
	_mat_lane = GC.make_matte_material(GC.LANE_STONE, 0.82, 0.16, _tex_slate, Vector3(4.0, 36.0, 1.0))
	_mat_curb = GC.make_matte_material(GC.LANE_CURB, 0.70, 0.28)
	_mat_wall_base = GC.make_matte_material(GC.WALL_BASE, 0.84, 0.22, _tex_slate, Vector3(2.0, 2.0, 1.0))
	_mat_wall_cap = GC.make_matte_material(GC.WALL_CAP, 0.72, 0.30)
	_mat_brass = GC.make_matte_material(GC.BRASS_MUTED, 0.42, 0.68)
	_mat_armor = GC.make_matte_material(GC.ARMOR_CHASSIS, 0.55, 0.42)
	_mat_armor_dark = GC.make_matte_material(GC.ARMOR_DARK, 0.78, 0.28)
	_mat_shadow = GC.make_alpha_flat(Color(0.0, 0.0, 0.0), 0.92, _tex_shadow)
	_mat_baffle = GC.make_alpha_flat(GC.BAFFLE_TEAL, 0.34)

	_mat_alpha_core = GC.make_focal_glow(GC.TEAM_ALPHA, 2.38)
	_mat_omega_core = GC.make_focal_glow(GC.TEAM_OMEGA, 2.38)
	_mat_gold_core = GC.make_focal_glow(GC.GOLD_ACCENT, 2.25)
	_mat_prism_core = GC.make_focal_glow(GC.PRISM_EMERALD, 2.45)
	_mat_myth_core = GC.make_focal_glow(GC.MYTH_TEAL, 2.22)
	_mat_singularity = GC.make_focal_glow(GC.SINGULARITY_VIOLET, 2.52)
	_mat_cycle_core = GC.make_focal_glow(GC.TEAM_ALPHA, 2.35)
	_mat_star = GC.make_focal_glow(GC.STAR_MUTED, 2.18)


func _build_starfield() -> void:
	var count: int = 120
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 6
	sm.rings = 4
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = count
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 48001
	for i: int in range(count):
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(380.0, 640.0)
		var y: float = rng.randf_range(-55.0, 85.0)
		var s: float = rng.randf_range(0.45, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(cos(a) * r, y, sin(a) * r)))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat_star
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_outer_asteroids() -> void:
	# Distant dark matte basalt chunks grounding the floating observatory in space
	var count: int = 38
	var rock: CylinderMesh = CylinderMesh.new()
	rock.top_radius = 6.5
	rock.bottom_radius = 9.5
	rock.height = 14.0
	rock.radial_segments = 6
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rock
	mm.instance_count = count
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 91823
	for i: int in range(count):
		var a: float = (TAU * float(i) / float(count)) + rng.randf_range(-0.08, 0.08)
		var r: float = rng.randf_range(316.0, 424.0)
		var y: float = rng.randf_range(-24.0, -4.0)
		var b: Basis = Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
			Vector3(rng.randf_range(0.65, 1.65), rng.randf_range(0.45, 1.8), rng.randf_range(0.65, 1.65))
		)
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r, y, sin(a) * r)))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat_armor_dark
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_platform_and_terraces() -> void:
	var root: Node3D = Node3D.new()
	root.name = "ObservatoryPlatform"
	add_child(root)

	var slab: CylinderMesh = CylinderMesh.new()
	slab.top_radius = GC.SLAB_TOP_RADIUS
	slab.bottom_radius = GC.SLAB_BOTTOM_RADIUS
	slab.height = 5.5
	slab.radial_segments = 4
	root.add_child(_make_mesh(slab, _mat_ground, Vector3(0.0, -2.76, 0.0)))

	# Matte structural parapet border around the 18x diamond (brass + slate, NO blinding neon!)
	var r: float = GC.DIAMOND_FRAME_RADIUS
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.9, r), Vector3(r, 0.9, 0.0), Vector3(0.0, 0.9, -r), Vector3(-r, 0.9, 0.0)
	]
	for i: int in range(4):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 4]
		_add_beam(root, a, b, 3.6, 2.2, _mat_wall_base)
		_add_beam(root, a + Vector3(0.0, 1.2, 0.0), b + Vector3(0.0, 1.2, 0.0), 1.4, 0.4, _mat_brass)

	# Outer East/West observatory turn-pads (matte bronze arcs)
	for sx: float in [-1.0, 1.0]:
		var ring: TorusMesh = TorusMesh.new()
		ring.inner_radius = 8.4
		ring.outer_radius = 9.4
		ring.rings = 24
		ring.ring_segments = 6
		root.add_child(_make_mesh(ring, _mat_brass, Vector3(GC.SIDE_CORNER_X * sx, 0.22, 0.0)))


func _build_three_lanes() -> void:
	var root: Node3D = Node3D.new()
	root.name = "DiamondLanes"
	add_child(root)

	var bz: float = GC.BASE_Z
	var pr: float = GC.COVALENT_PLAZA_RADIUS + 0.5
	var w: float = GC.LANE_WIDTH

	_add_lane(root, Vector3(0.0, 0.06, bz - 28.0), Vector3(0.0, 0.06, pr), w, _mat_alpha_core)
	_add_lane(root, Vector3(0.0, 0.06, -bz + 28.0), Vector3(0.0, 0.06, -pr), w, _mat_omega_core)
	_add_lane(root, Vector3(-11.0, 0.06, bz - 11.0), Vector3(-GC.SIDE_CORNER_X + 6.0, 0.06, 6.0), w, _mat_alpha_core)
	_add_lane(root, Vector3(-11.0, 0.06, -bz + 11.0), Vector3(-GC.SIDE_CORNER_X + 6.0, 0.06, -6.0), w, _mat_omega_core)
	_add_lane(root, Vector3(11.0, 0.06, bz - 11.0), Vector3(GC.SIDE_CORNER_X - 6.0, 0.06, 6.0), w, _mat_alpha_core)
	_add_lane(root, Vector3(11.0, 0.06, -bz + 11.0), Vector3(GC.SIDE_CORNER_X - 6.0, 0.06, -6.0), w, _mat_omega_core)


func _add_lane(parent: Node3D, a: Vector3, b: Vector3, width: float, accent_mat: StandardMaterial3D) -> void:
	var dir: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	# Matte stone walkway + chamfer curbs (rested low-contrast value for clear unit silhouettes)
	_add_beam(parent, a, b, width, 0.14, _mat_lane)
	_add_beam(parent, a + side * (width * 0.52), b + side * (width * 0.52), 0.72, 0.30, _mat_curb)
	_add_beam(parent, a - side * (width * 0.52), b - side * (width * 0.52), 0.72, 0.30, _mat_curb)
	# Thin restrained center team indicator line (NO blasting stripes)
	_add_beam(parent, a + Vector3(0.0, 0.08, 0.0), b + Vector3(0.0, 0.08, 0.0), 0.36, 0.08, accent_mat)


func _build_jungle_walls() -> void:
	var root: Node3D = Node3D.new()
	root.name = "JungleMonoliths"
	add_child(root)
	for w: Dictionary in GC.get_jungle_wall_specs():
		var cx: float = float(w["cx"])
		var cz: float = float(w["cz"])
		var sx: float = float(w["sx"])
		var sz: float = float(w["sz"])
		var h: float = float(w["h"])
		var body: BoxMesh = BoxMesh.new()
		body.size = Vector3(sx, h, sz)
		root.add_child(_make_mesh(body, _mat_wall_base, Vector3(cx, h * 0.5, cz)))

		var cap: BoxMesh = BoxMesh.new()
		cap.size = Vector3(sx + 0.85, 0.45, sz + 0.85)
		root.add_child(_make_mesh(cap, _mat_wall_cap, Vector3(cx, h + 0.22, cz)))

		var band: BoxMesh = BoxMesh.new()
		band.size = Vector3(sx + 0.35, 0.18, sz + 0.35)
		root.add_child(_make_mesh(band, _mat_brass, Vector3(cx, 1.35, cz)))

		wall_colliders.append({"cx": cx, "cz": cz, "hx": sx * 0.5 + 0.5, "hz": sz * 0.5 + 0.5})


func _build_sensor_baffles() -> void:
	# Subtle stylized holographic privacy reeds (sci-fi equivalent of MOBA jungle brush)
	var root: Node3D = Node3D.new()
	root.name = "SensorBaffles"
	add_child(root)
	var blade: BoxMesh = BoxMesh.new()
	blade.size = Vector3(0.45, 2.35, 2.6)
	for pos: Vector3 in GC.get_sensor_baffle_positions():
		for k: int in range(3):
			var off: Vector3 = Vector3((float(k) - 1.0) * 1.4, 1.15, float(k % 2) * 0.8 - 0.4)
			var node: MeshInstance3D = _make_mesh(blade, _mat_baffle, pos + off)
			node.rotation.y = deg_to_rad(28.0 * float(k - 1))
			root.add_child(node)


func _build_myth_camps() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MythJungleCamps"
	add_child(root)
	for pos: Vector3 in GC.get_myth_camp_positions():
		var alcove: CylinderMesh = CylinderMesh.new()
		alcove.top_radius = 6.2
		alcove.bottom_radius = 6.8
		alcove.height = 0.26
		alcove.radial_segments = 8
		root.add_child(_make_mesh(alcove, _mat_armor_dark, pos + Vector3(0.0, 0.10, 0.0)))

		var rim: TorusMesh = TorusMesh.new()
		rim.inner_radius = 5.9
		rim.outer_radius = 6.3
		rim.rings = 24
		rim.ring_segments = 6
		root.add_child(_make_mesh(rim, _mat_brass, pos + Vector3(0.0, 0.24, 0.0)))

		var crystal: CylinderMesh = CylinderMesh.new()
		crystal.top_radius = 0.15
		crystal.bottom_radius = 0.95
		crystal.height = 2.6
		crystal.radial_segments = 4
		root.add_child(_make_mesh(crystal, _mat_myth_core, pos + Vector3(0.0, 1.45, 0.0)))
		_add_blob_shadow(root, pos, 2.8)


func _build_team_base(team_sign: float, team_color: Color, core_mat: StandardMaterial3D) -> void:
	var base: Node3D = Node3D.new()
	base.name = "AlphaBase" if team_sign > 0.0 else "OmegaBase"
	base.position = Vector3(0.0, 0.0, GC.BASE_Z * team_sign)
	add_child(base)

	# Elevated High-Ground Base Terrace
	var terrace: CylinderMesh = CylinderMesh.new()
	terrace.top_radius = GC.BASE_TERRACE_RADIUS
	terrace.bottom_radius = GC.BASE_TERRACE_RADIUS + 2.5
	terrace.height = GC.BASE_TERRACE_HEIGHT
	terrace.radial_segments = 8
	base.add_child(_make_mesh(terrace, _mat_armor_dark, Vector3(0.0, GC.BASE_TERRACE_HEIGHT * 0.5, 0.0)))

	var trim: TorusMesh = TorusMesh.new()
	trim.inner_radius = GC.BASE_TERRACE_RADIUS - 0.5
	trim.outer_radius = GC.BASE_TERRACE_RADIUS + 0.25
	trim.rings = 28
	trim.ring_segments = 6
	base.add_child(_make_mesh(trim, _mat_brass, Vector3(0.0, GC.BASE_TERRACE_HEIGHT, 0.0)))

	# Reactor core (dignified brass-armored pedestal + restrained glow core, NO whiteout sphere!)
	var core: SphereMesh = SphereMesh.new()
	core.radius = 2.85
	core.height = 5.7
	core.radial_segments = 16
	core.rings = 12
	base.add_child(_make_mesh(core, core_mat, Vector3(0.0, 5.2, 0.0)))
	_add_blob_shadow(base, Vector3(0.0, GC.BASE_TERRACE_HEIGHT, 0.0), 8.5)

	for idx: int in range(2):
		var piv: Node3D = Node3D.new()
		piv.position = Vector3(0.0, 5.2, 0.0)
		piv.rotation.x = deg_to_rad(56.0 if idx == 0 else -56.0)
		var gyro: TorusMesh = TorusMesh.new()
		gyro.inner_radius = 4.6 + 1.2 * float(idx)
		gyro.outer_radius = 4.95 + 1.2 * float(idx)
		gyro.rings = 28
		gyro.ring_segments = 6
		piv.add_child(_make_mesh(gyro, _mat_brass if idx == 1 else core_mat, Vector3.ZERO))
		base.add_child(piv)
		_reactor_rings.append(piv)

	for i: int in range(4):
		var a: float = deg_to_rad(45.0 + 90.0 * float(i))
		var pylon: BoxMesh = BoxMesh.new()
		pylon.size = Vector3(1.5, 4.8, 1.5)
		base.add_child(_make_mesh(pylon, _mat_armor, Vector3(cos(a) * 6.5, 2.8, sin(a) * 6.5)))

	# Subtle team-isolated Fallout Cloud boundary ring on ground (clean, never blocks camera!)
	var cloud_ring: TorusMesh = TorusMesh.new()
	cloud_ring.inner_radius = GC.FALLOUT_CLOUD_RADIUS - 0.35
	cloud_ring.outer_radius = GC.FALLOUT_CLOUD_RADIUS + 0.35
	cloud_ring.rings = 32
	cloud_ring.ring_segments = 6
	base.add_child(_make_mesh(cloud_ring, GC.make_alpha_flat(team_color, 0.45), Vector3(0.0, GC.BASE_TERRACE_HEIGHT + 0.14, 0.0)))


func _build_team_towers(team_sign: float, core_mat: StandardMaterial3D) -> void:
	var root: Node3D = Node3D.new()
	root.name = "AlphaTowers" if team_sign > 0.0 else "OmegaTowers"
	add_child(root)
	for spec: Dictionary in GC.get_team_tower_specs():
		var p: Vector3 = spec["pos"]
		var pos: Vector3 = Vector3(p.x, 0.0, p.z * team_sign)
		var tier: String = str(spec["tier"])
		var t: Node3D = Node3D.new()
		t.position = pos

		var plinth: CylinderMesh = CylinderMesh.new()
		plinth.top_radius = 2.4
		plinth.bottom_radius = 3.1
		plinth.height = 1.0
		plinth.radial_segments = 6
		t.add_child(_make_mesh(plinth, _mat_armor_dark, Vector3(0.0, 0.5, 0.0)))
		_add_blob_shadow(t, Vector3.ZERO, 6.8)

		var body_h: float = 5.4 if tier == "capacitor" else (4.9 if tier == "accelerator" else 4.5)
		var col: CylinderMesh = CylinderMesh.new()
		col.top_radius = 0.85 if tier == "containment" else 1.25
		col.bottom_radius = 1.75
		col.height = body_h
		col.radial_segments = 6
		t.add_child(_make_mesh(col, _mat_armor, Vector3(0.0, body_h * 0.5 + 0.8, 0.0)))

		var cap_orb: SphereMesh = SphereMesh.new()
		cap_orb.radius = 0.92
		cap_orb.height = 1.84
		cap_orb.radial_segments = 12
		cap_orb.rings = 8
		t.add_child(_make_mesh(cap_orb, core_mat, Vector3(0.0, body_h + 1.45, 0.0)))

		var halo: TorusMesh = TorusMesh.new()
		halo.inner_radius = 1.85
		halo.outer_radius = 2.15
		halo.rings = 18
		halo.ring_segments = 6
		var hp: Node3D = Node3D.new()
		hp.position = Vector3(0.0, body_h + 1.45, 0.0)
		hp.add_child(_make_mesh(halo, _mat_brass, Vector3.ZERO))
		t.add_child(hp)
		_tower_halos.append(hp)

		root.add_child(t)
		tower_map_points.append({"pos": pos, "team": 1 if team_sign > 0.0 else -1})
		_tower_count += 1


func _build_covalent_center() -> void:
	var center: Node3D = Node3D.new()
	center.name = "LivingCovalentBond"
	add_child(center)

	var plaza: CylinderMesh = CylinderMesh.new()
	plaza.top_radius = GC.COVALENT_PLAZA_RADIUS
	plaza.bottom_radius = GC.COVALENT_PLAZA_RADIUS + 1.5
	plaza.height = 0.35
	plaza.radial_segments = 16
	center.add_child(_make_mesh(plaza, _mat_armor_dark, Vector3(0.0, 0.14, 0.0)))

	var brass_arc: TorusMesh = TorusMesh.new()
	brass_arc.inner_radius = GC.COVALENT_PLAZA_RADIUS - 0.65
	brass_arc.outer_radius = GC.COVALENT_PLAZA_RADIUS + 0.15
	brass_arc.rings = 36
	brass_arc.ring_segments = 6
	center.add_child(_make_mesh(brass_arc, _mat_brass, Vector3(0.0, 0.36, 0.0)))

	var inner_arc: TorusMesh = TorusMesh.new()
	inner_arc.inner_radius = 9.5
	inner_arc.outer_radius = 10.1
	inner_arc.rings = 28
	inner_arc.ring_segments = 6
	center.add_child(_make_mesh(inner_arc, _mat_cycle_core, Vector3(0.0, 0.38, 0.0)))

	_bond_pivot = Node3D.new()
	_bond_pivot.position = Vector3(0.0, 8.4, 0.0)
	center.add_child(_bond_pivot)
	_add_blob_shadow(center, Vector3(0.0, 0.32, 0.0), 12.0)

	var nuc: SphereMesh = SphereMesh.new()
	nuc.radius = 2.05
	nuc.height = 4.1
	nuc.radial_segments = 16
	nuc.rings = 10
	_bond_pivot.add_child(_make_mesh(nuc, _mat_alpha_core, Vector3(-3.8, 0.0, 0.0)))
	_bond_pivot.add_child(_make_mesh(nuc, _mat_omega_core, Vector3(3.8, 0.0, 0.0)))

	var bridge: BoxMesh = BoxMesh.new()
	bridge.size = Vector3(7.6, 0.42, 0.42)
	_bond_pivot.add_child(_make_mesh(bridge, _mat_brass, Vector3(0.0, 0.62, 0.0)))
	_bond_pivot.add_child(_make_mesh(bridge, _mat_brass, Vector3(0.0, -0.62, 0.0)))

	for i: int in range(3):
		var rp: Node3D = Node3D.new()
		rp.position = Vector3(0.0, 8.4, 0.0)
		rp.rotation.x = deg_to_rad(32.0 + 34.0 * float(i))
		rp.rotation.z = deg_to_rad(-24.0 + 38.0 * float(i))
		var orb: TorusMesh = TorusMesh.new()
		orb.inner_radius = 6.2 + 1.55 * float(i)
		orb.outer_radius = 6.45 + 1.55 * float(i)
		orb.rings = 32
		orb.ring_segments = 6
		rp.add_child(_make_mesh(orb, _mat_cycle_core if i == 1 else _mat_brass, Vector3.ZERO))
		center.add_child(rp)
		_bond_rings.append(rp)


func _build_catalytic_prisms() -> void:
	var root: Node3D = Node3D.new()
	root.name = "CatalyticPrismPits"
	add_child(root)
	for sx: float in [-1.0, 1.0]:
		var pos: Vector3 = Vector3(GC.PRISM_PIT_X * sx, 0.0, 0.0)
		var pit: CylinderMesh = CylinderMesh.new()
		pit.top_radius = 11.5
		pit.bottom_radius = 12.8
		pit.height = 0.25
		pit.radial_segments = 12
		root.add_child(_make_mesh(pit, _mat_armor_dark, pos + Vector3(0.0, 0.12, 0.0)))

		var rim: TorusMesh = TorusMesh.new()
		rim.inner_radius = 11.1
		rim.outer_radius = 11.8
		rim.rings = 28
		rim.ring_segments = 6
		root.add_child(_make_mesh(rim, _mat_brass, pos + Vector3(0.0, 0.28, 0.0)))
		_add_blob_shadow(root, pos + Vector3(0.0, 0.26, 0.0), 6.5)

		var piv: Node3D = Node3D.new()
		piv.position = pos + Vector3(0.0, 4.6, 0.0)
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.0
		cone.height = 3.2
		cone.radial_segments = 4
		piv.add_child(_make_mesh(cone, _mat_prism_core, Vector3(0.0, 1.6, 0.0)))
		var low: MeshInstance3D = _make_mesh(cone, _mat_prism_core, Vector3(0.0, -1.6, 0.0))
		low.rotation.x = deg_to_rad(180.0)
		piv.add_child(low)
		root.add_child(piv)
		_prism_pivots.append(piv)

		var orb_root: Node3D = Node3D.new()
		orb_root.position = pos + Vector3(0.0, 3.2, 0.0)
		var pip: SphereMesh = SphereMesh.new()
		pip.radius = 0.48
		pip.height = 0.96
		pip.radial_segments = 8
		pip.rings = 6
		for j: int in range(GC.MID_BOSS_SPAWN_COUNT):
			var a: float = TAU * float(j) / float(GC.MID_BOSS_SPAWN_COUNT)
			orb_root.add_child(_make_mesh(pip, _mat_gold_core, Vector3(cos(a) * 5.2, 0.0, sin(a) * 5.2)))
		root.add_child(orb_root)
		_prism_orbits.append(orb_root)


func _build_singularity_horizon() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SingularityColliderHorizon"
	root.position = GC.SINGULARITY_POS
	root.rotation.x = deg_to_rad(70.0)
	add_child(root)

	var core: SphereMesh = SphereMesh.new()
	core.radius = 12.0
	core.height = 24.0
	core.radial_segments = 16
	core.rings = 10
	root.add_child(_make_mesh(core, _mat_ground, Vector3.ZERO))

	var d1: TorusMesh = TorusMesh.new()
	d1.inner_radius = 16.5
	d1.outer_radius = 18.8
	d1.rings = 32
	d1.ring_segments = 8
	var r1: MeshInstance3D = _make_mesh(d1, _mat_singularity, Vector3.ZERO)
	root.add_child(r1)
	_singularity_rings.append(r1)

	var d2: TorusMesh = TorusMesh.new()
	d2.inner_radius = 23.0
	d2.outer_radius = 24.1
	d2.rings = 32
	d2.ring_segments = 6
	var r2: MeshInstance3D = _make_mesh(d2, _mat_brass, Vector3.ZERO)
	root.add_child(r2)
	_singularity_rings.append(r2)


func _build_electrons(team_sign: float, core_mat: StandardMaterial3D) -> void:
	var root: Node3D = Node3D.new()
	root.name = "AlphaElectrons" if team_sign > 0.0 else "OmegaElectrons"
	add_child(root)
	var lane_idx: int = 0
	for lane: Dictionary in GC.get_electron_lane_paths(team_sign):
		for tier_i: int in range(GC.ELECTRONS_PER_LANE_PER_TEAM):
			var unit: Node3D = Node3D.new()
			var r: float = 0.62 + 0.12 * float(tier_i)
			var orb: SphereMesh = SphereMesh.new()
			orb.radius = r
			orb.height = r * 2.0
			orb.radial_segments = 10
			orb.rings = 8
			unit.add_child(_make_mesh(orb, core_mat, Vector3(0.0, 1.05, 0.0)))
			_add_blob_shadow(unit, Vector3.ZERO, r * 3.4)
			unit.position = lane["start"]
			root.add_child(unit)
			_electron_entries.append({
				"node": unit, "start": lane["start"], "end": lane["end"], "side": lane["side"],
				"offset": 0.15 + 0.30 * float(tier_i) + 0.08 * float(lane_idx),
				"speed": 0.021 + 0.003 * float(tier_i),
				"phase": float(lane_idx) * 2.0 + float(tier_i) * 1.4
			})
			electron_map_points.append({"pos": lane["start"], "team": 1 if team_sign > 0.0 else -1})
			_electron_count += 1
		lane_idx += 1


func _add_blob_shadow(parent: Node3D, pos: Vector3, diameter: float) -> void:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(diameter, diameter)
	var sh: MeshInstance3D = _make_mesh(pm, _mat_shadow, pos + Vector3(0.0, 0.09, 0.0))
	parent.add_child(sh)


func _make_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _add_beam(parent: Node3D, a: Vector3, b: Vector3, w: float, h: float, mat: Material) -> void:
	var d: Vector3 = b - a
	var len: float = d.length()
	if len < 0.05:
		return
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(w, h, len)
	var node: MeshInstance3D = _make_mesh(box, mat, (a + b) * 0.5)
	var dir: Vector3 = d / len
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	node.basis = Basis.looking_at(dir, up_ref)
	parent.add_child(node)
