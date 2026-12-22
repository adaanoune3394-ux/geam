class_name ArenaBuilder
extends Node3D
## Stylized 3D Dark Cosmic Neon Diamond 3-Lane MOBA Arena generator.
## Optimized for OpenGL 3.3 Compatibility on Intel UHD Graphics / 8 GB RAM.

const GC := preload("res://scripts/game_constants.gd")

var _mat_slab: StandardMaterial3D
var _mat_deck: StandardMaterial3D
var _mat_sub_ring: StandardMaterial3D
var _mat_armor: StandardMaterial3D
var _mat_armor_dark: StandardMaterial3D
var _mat_grid_rib: StandardMaterial3D

var _mat_alpha_neon: StandardMaterial3D
var _mat_omega_neon: StandardMaterial3D
var _mat_alpha_lane: StandardMaterial3D
var _mat_omega_lane: StandardMaterial3D
var _mat_gold_neon: StandardMaterial3D
var _mat_prism_neon: StandardMaterial3D
var _mat_myth_neon: StandardMaterial3D
var _mat_frame_neon: StandardMaterial3D
var _mat_singularity_neon: StandardMaterial3D
var _mat_cycle_core: StandardMaterial3D
var _mat_cycle_ring: StandardMaterial3D
var _mat_star: StandardMaterial3D

var _bond_pivot: Node3D
var _bond_rings: Array[Node3D] = []
var _reactor_rings: Array[Node3D] = []
var _tower_halos: Array[Node3D] = []
var _prism_pivots: Array[Node3D] = []
var _prism_charge_orbits: Array[Node3D] = []
var _singularity_rings: Array[Node3D] = []
var _electron_entries: Array[Dictionary] = []

var _tower_count: int = 0
var _electron_count: int = 0
var _myth_camp_count: int = 0
var _prism_shrine_count: int = 0


func build_arena() -> void:
    _init_shared_materials()
    _build_starfield()
    _build_cosmic_platform()
    _build_three_lanes()
    _build_myth_camp_pads()
    _build_team_base(1.0, GC.TEAM_ALPHA, _mat_alpha_neon)
    _build_team_base(-1.0, GC.TEAM_OMEGA, _mat_omega_neon)
    _build_team_towers(1.0, _mat_alpha_neon)
    _build_team_towers(-1.0, _mat_omega_neon)
    _build_covalent_center()
    _build_catalytic_prisms()
    _build_singularity_horizon()
    _build_electrons(1.0, _mat_alpha_neon)
    _build_electrons(-1.0, _mat_omega_neon)


func update_arena(delta: float, cycle_color: Color, speed_mult: float, elapsed: float) -> void:
    var pulse_fast: float = 2.95 + 0.72 * sin(elapsed * 2.8)
    var pulse_soft: float = 2.75 + 0.45 * sin(elapsed * 1.65)
    var pulse_slow: float = 2.55 + 0.35 * sin(elapsed * 1.1)

    _mat_cycle_core.emission = cycle_color
    _mat_cycle_core.albedo_color = cycle_color.lerp(Color.WHITE, 0.36)
    _mat_cycle_core.emission_energy_multiplier = clampf(pulse_fast + 0.15, 2.5, 3.8)

    _mat_cycle_ring.emission = cycle_color.lerp(GC.FRAME_INDIGO, 0.32)
    _mat_cycle_ring.albedo_color = _mat_cycle_ring.emission.lerp(Color.WHITE, 0.25)
    _mat_cycle_ring.emission_energy_multiplier = clampf(pulse_soft, 2.4, 3.5)

    _mat_prism_neon.emission_energy_multiplier = clampf(2.9 + 0.65 * sin(elapsed * 2.3), 2.4, 3.7)
    _mat_frame_neon.emission_energy_multiplier = clampf(pulse_slow, 2.3, 3.1)

    if _bond_pivot != null:
        _bond_pivot.rotation.y += delta * 0.58 * speed_mult
        _bond_pivot.position.y = 2.35 + 0.26 * sin(elapsed * 1.9)

    for i: int in range(_bond_rings.size()):
        var ring: Node3D = _bond_rings[i]
        var dir: float = 1.0 if (i % 2 == 0) else -1.0
        ring.rotation.y += delta * (0.48 + 0.22 * float(i)) * dir * speed_mult
        ring.rotation.z += delta * 0.19 * dir

    for i: int in range(_reactor_rings.size()):
        var rr: Node3D = _reactor_rings[i]
        var rdir: float = 1.0 if (i % 2 == 0) else -1.0
        rr.rotation.y += delta * 0.65 * rdir
        rr.rotation.x += delta * 0.24 * rdir

    for i: int in range(_tower_halos.size()):
        var halo: Node3D = _tower_halos[i]
        halo.rotation.y += delta * 0.9 * (1.0 if (i % 2 == 0) else -1.0)
        var base_y: float = float(halo.get_meta("base_y", 2.0))
        halo.position.y = base_y + 0.12 * sin(elapsed * 2.2 + float(i) * 0.7)

    for i: int in range(_prism_pivots.size()):
        var pivot: Node3D = _prism_pivots[i]
        pivot.rotation.y += delta * 0.85 * (1.0 if (i % 2 == 0) else -1.0)
        pivot.position.y = 2.15 + 0.30 * sin(elapsed * 2.1 + float(i) * 1.4)

    for i: int in range(_prism_charge_orbits.size()):
        var orbit: Node3D = _prism_charge_orbits[i]
        orbit.rotation.y -= delta * 1.15

    for i: int in range(_singularity_rings.size()):
        var sr: Node3D = _singularity_rings[i]
        sr.rotation.z += delta * (0.34 + 0.18 * float(i)) * (1.0 if (i == 0) else -1.0)

    # Patrol all 18 electrons smoothly along their own team lane segments
    for entry: Dictionary in _electron_entries:
        var node: MeshInstance3D = entry["node"] as MeshInstance3D
        var start_p: Vector3 = entry["start"]
        var end_p: Vector3 = entry["end"]
        var side_vec: Vector3 = entry["side"]
        var offset: float = float(entry["offset"])
        var speed: float = float(entry["speed"])
        var phase: float = float(entry["phase"])
        var t: float = fposmod(elapsed * speed + offset, 1.0)
        var ping_pong: float = 1.0 - absf(t * 2.0 - 1.0)
        var lateral: float = sin(elapsed * 1.7 + phase) * 0.42
        var pos: Vector3 = start_p.lerp(end_p, ping_pong) + side_vec * lateral
        pos.y = 0.70 + 0.14 * sin(elapsed * 3.4 + phase)
        node.position = pos


func get_summary_counts() -> Dictionary:
    return {
        "towers": _tower_count,
        "electrons": _electron_count,
        "myth_camps": _myth_camp_count,
        "prism_shrines": _prism_shrine_count,
        "reactors": 2
    }


func _init_shared_materials() -> void:
    _mat_slab = GC.make_matte_material(GC.SLAB_OBSIDIAN, 0.72, 0.34)
    _mat_deck = GC.make_matte_material(GC.SLAB_INNER_DECK, 0.60, 0.42)
    _mat_sub_ring = GC.make_matte_material(GC.SLAB_SUB_RING, 0.56, 0.52)
    _mat_armor = GC.make_matte_material(GC.ARMOR_CHASSIS, 0.46, 0.56)
    _mat_armor_dark = GC.make_matte_material(GC.ARMOR_DARK, 0.68, 0.44)
    _mat_grid_rib = GC.make_matte_material(GC.GRID_RIB, 0.52, 0.48)

    _mat_alpha_neon = GC.make_neon_material(GC.TEAM_ALPHA, 3.35)
    _mat_omega_neon = GC.make_neon_material(GC.TEAM_OMEGA, 3.35)
    _mat_alpha_lane = GC.make_neon_material(GC.TEAM_ALPHA, 2.75, 0.28)
    _mat_omega_lane = GC.make_neon_material(GC.TEAM_OMEGA, 2.75, 0.28)
    _mat_gold_neon = GC.make_neon_material(GC.NEUTRAL_GOLD, 3.0)
    _mat_prism_neon = GC.make_neon_material(GC.PRISM_EMERALD, 3.25)
    _mat_myth_neon = GC.make_neon_material(GC.MYTH_TEAL, 2.65)
    _mat_frame_neon = GC.make_neon_material(GC.FRAME_INDIGO, 2.75)
    _mat_singularity_neon = GC.make_neon_material(GC.SINGULARITY_VIOLET, 3.55)
    _mat_cycle_core = GC.make_neon_material(GC.TEAM_ALPHA, 3.45, 0.16)
    _mat_cycle_ring = GC.make_neon_material(GC.FRAME_INDIGO, 2.85, 0.24)
    _mat_star = GC.make_neon_material(GC.STAR_COLOR, 2.90, 0.18)


func _build_starfield() -> void:
    var count: int = 96
    var star_mesh: SphereMesh = SphereMesh.new()
    star_mesh.radius = 0.22
    star_mesh.height = 0.44
    star_mesh.radial_segments = 6
    star_mesh.rings = 4

    var multi: MultiMesh = MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = star_mesh
    multi.instance_count = count

    var rng: RandomNumberGenerator = RandomNumberGenerator.new()
    rng.seed = 4082026
    for i: int in range(count):
        var angle: float = rng.randf_range(0.0, TAU)
        var radius: float = rng.randf_range(44.0, 96.0)
        var y_pos: float = rng.randf_range(-24.0, 26.0)
        var scale_v: float = rng.randf_range(0.45, 1.45)
        var basis_v: Basis = Basis.IDENTITY.scaled(Vector3(scale_v, scale_v, scale_v))
        var pos: Vector3 = Vector3(cos(angle) * radius, y_pos, sin(angle) * radius)
        multi.set_instance_transform(i, Transform3D(basis_v, pos))

    var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
    mmi.name = "CosmicStarfield"
    mmi.multimesh = multi
    mmi.material_override = _mat_star
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mmi)


func _build_cosmic_platform() -> void:
    var slab_group: Node3D = Node3D.new()
    slab_group.name = "DiamondPlatform"
    add_child(slab_group)

    # Outer stepped obsidian diamond (4-segment cylinder naturally aligns on X/Z corners)
    var outer_mesh: CylinderMesh = CylinderMesh.new()
    outer_mesh.top_radius = GC.SLAB_TOP_RADIUS
    outer_mesh.bottom_radius = GC.SLAB_BOTTOM_RADIUS
    outer_mesh.height = 1.25
    outer_mesh.radial_segments = 4
    var outer_slab: MeshInstance3D = _make_mesh_node(outer_mesh, _mat_slab, Vector3(0.0, -0.66, 0.0))
    outer_slab.receive_shadow = true if false else false
    slab_group.add_child(outer_slab)

    # Subtle inner recessed deck slightly raised
    var inner_mesh: CylinderMesh = CylinderMesh.new()
    inner_mesh.top_radius = 29.8
    inner_mesh.bottom_radius = 30.6
    inner_mesh.height = 0.14
    inner_mesh.radial_segments = 4
    slab_group.add_child(_make_mesh_node(inner_mesh, _mat_deck, Vector3(0.0, -0.05, 0.0)))

    # Floating under-arena cosmic ring framing the diamond
    var sub_torus: TorusMesh = TorusMesh.new()
    sub_torus.inner_radius = 31.4
    sub_torus.outer_radius = 32.15
    sub_torus.rings = 32
    sub_torus.ring_segments = 8
    slab_group.add_child(_make_mesh_node(sub_torus, _mat_sub_ring, Vector3(0.0, -3.4, 0.0)))

    # Subtle structural cosmic ribs across the floor (matte metallic, zero glow washout)
    for k: int in range(-3, 4):
        var offset: float = float(k) * 6.0
        var span: float = maxf(29.0 - absf(offset), 1.0)
        _add_beam(slab_group, Vector3(offset, 0.012, -span), Vector3(offset, 0.012, span), 0.10, 0.02, _mat_grid_rib)
        _add_beam(slab_group, Vector3(-span, 0.012, offset), Vector3(span, 0.012, offset), 0.10, 0.02, _mat_grid_rib)

    # Crisp glowing neon outer diamond frame border
    var r: float = GC.DIAMOND_FRAME_RADIUS
    var p_south: Vector3 = Vector3(0.0, 0.14, r)
    var p_east: Vector3 = Vector3(r, 0.14, 0.0)
    var p_north: Vector3 = Vector3(0.0, 0.14, -r)
    var p_west: Vector3 = Vector3(-r, 0.14, 0.0)
    _add_beam(slab_group, p_south, p_east, 0.34, 0.14, _mat_frame_neon)
    _add_beam(slab_group, p_east, p_north, 0.34, 0.14, _mat_frame_neon)
    _add_beam(slab_group, p_north, p_west, 0.34, 0.14, _mat_frame_neon)
    _add_beam(slab_group, p_west, p_south, 0.34, 0.14, _mat_frame_neon)

    # Small corner accent beacons at outer east/west elbows
    for sx: float in [-1.0, 1.0]:
        var elbow: Vector3 = Vector3(GC.SIDE_CORNER_X * sx, 0.09, 0.0)
        var pad_ring: TorusMesh = TorusMesh.new()
        pad_ring.inner_radius = 1.65
        pad_ring.outer_radius = 2.02
        pad_ring.rings = 16
        pad_ring.ring_segments = 6
        slab_group.add_child(_make_mesh_node(pad_ring, _mat_gold_neon, elbow))


func _build_three_lanes() -> void:
    var lanes: Node3D = Node3D.new()
    lanes.name = "DiamondLanes"
    add_child(lanes)

    # 1. Mid Lane (split around central Living Covalent Bond plaza)
    var bz: float = GC.BASE_Z
    var pr: float = GC.COVALENT_PLAZA_RADIUS + 0.35
    _add_lane_strip(lanes, Vector3(0.0, 0.06, bz - 2.5), Vector3(0.0, 0.06, pr), _mat_alpha_lane, 1.9)
    _add_lane_strip(lanes, Vector3(0.0, 0.06, -bz + 2.5), Vector3(0.0, 0.06, -pr), _mat_omega_lane, 1.9)

    # 2. West / Left Lane
    _add_lane_strip(lanes, Vector3(-2.0, 0.06, bz - 1.8), Vector3(-GC.SIDE_CORNER_X + 1.4, 0.06, 1.4), _mat_alpha_lane, 1.8)
    _add_lane_strip(lanes, Vector3(-2.0, 0.06, -bz + 1.8), Vector3(-GC.SIDE_CORNER_X + 1.4, 0.06, -1.4), _mat_omega_lane, 1.8)

    # 3. East / Right Lane
    _add_lane_strip(lanes, Vector3(2.0, 0.06, bz - 1.8), Vector3(GC.SIDE_CORNER_X - 1.4, 0.06, 1.4), _mat_alpha_lane, 1.8)
    _add_lane_strip(lanes, Vector3(2.0, 0.06, -bz + 1.8), Vector3(GC.SIDE_CORNER_X - 1.4, 0.06, -1.4), _mat_omega_lane, 1.8)


func _add_lane_strip(
    parent: Node3D,
    start_p: Vector3,
    end_p: Vector3,
    neon_mat: StandardMaterial3D,
    half_width: float
) -> void:
    var dir: Vector3 = (end_p - start_p).normalized()
    var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
    # Recessed dark deck bed
    _add_beam(parent, start_p - Vector3(0.0, 0.03, 0.0), end_p - Vector3(0.0, 0.03, 0.0), half_width * 2.1, 0.05, _mat_armor_dark)
    # Center glowing conduit line
    _add_beam(parent, start_p + Vector3(0.0, 0.03, 0.0), end_p + Vector3(0.0, 0.03, 0.0), 0.16, 0.06, neon_mat)
    # Twin neon curb rails
    _add_beam(parent, start_p + side * half_width, end_p + side * half_width, 0.14, 0.08, neon_mat)
    _add_beam(parent, start_p - side * half_width, end_p - side * half_width, 0.14, 0.08, neon_mat)


func _build_myth_camp_pads() -> void:
    var camps: Node3D = Node3D.new()
    camps.name = "MythJungleCamps"
    add_child(camps)

    var positions: Array[Vector3] = GC.get_myth_camp_positions()
    for pos: Vector3 in positions:
        var disk: CylinderMesh = CylinderMesh.new()
        disk.top_radius = 1.95
        disk.bottom_radius = 2.15
        disk.height = 0.12
        disk.radial_segments = 8
        camps.add_child(_make_mesh_node(disk, _mat_armor_dark, pos))

        var ring: TorusMesh = TorusMesh.new()
        ring.inner_radius = 1.72
        ring.outer_radius = 1.98
        ring.rings = 16
        ring.ring_segments = 6
        camps.add_child(_make_mesh_node(ring, _mat_myth_neon, pos + Vector3(0.0, 0.08, 0.0)))

        # Tiny glowing rune pillar hint representing future Proof Card camp
        var pin: CylinderMesh = CylinderMesh.new()
        pin.top_radius = 0.08
        pin.bottom_radius = 0.28
        pin.height = 0.85
        pin.radial_segments = 4
        camps.add_child(_make_mesh_node(pin, _mat_myth_neon, pos + Vector3(0.0, 0.48, 0.0)))
        _myth_camp_count += 1


func _build_team_base(team_sign: float, team_color: Color, neon_mat: StandardMaterial3D) -> void:
    var base_root: Node3D = Node3D.new()
    base_root.name = "TeamAlphaBase" if team_sign > 0.0 else "TeamOmegaBase"
    base_root.position = Vector3(0.0, 0.0, GC.BASE_Z * team_sign)
    add_child(base_root)

    # Stepped Reactor platform
    var pad: CylinderMesh = CylinderMesh.new()
    pad.top_radius = 3.55
    pad.bottom_radius = 4.15
    pad.height = 0.36
    pad.radial_segments = 8
    base_root.add_child(_make_mesh_node(pad, _mat_armor, Vector3(0.0, 0.18, 0.0)))

    # Reactor glowing core sphere
    var core_mesh: SphereMesh = SphereMesh.new()
    core_mesh.radius = 1.25
    core_mesh.height = 2.50
    core_mesh.radial_segments = 16
    core_mesh.rings = 12
    base_root.add_child(_make_mesh_node(core_mesh, neon_mat, Vector3(0.0, 2.35, 0.0)))

    # Counter-rotating tilted gyroscope rings around Reactor
    for idx: int in range(2):
        var pivot: Node3D = Node3D.new()
        pivot.position = Vector3(0.0, 2.35, 0.0)
        pivot.rotation.x = deg_to_rad(52.0 if idx == 0 else -52.0)
        pivot.rotation.z = deg_to_rad(28.0 if idx == 0 else -28.0)
        var gyro: TorusMesh = TorusMesh.new()
        gyro.inner_radius = 1.85 + 0.48 * float(idx)
        gyro.outer_radius = 2.04 + 0.48 * float(idx)
        gyro.rings = 24
        gyro.ring_segments = 6
        pivot.add_child(_make_mesh_node(gyro, neon_mat, Vector3.ZERO))
        base_root.add_child(pivot)
        _reactor_rings.append(pivot)

    # 4 corner armor pylons anchoring the Reactor
    for i: int in range(4):
        var ang: float = deg_to_rad(45.0 + 90.0 * float(i))
        var px: float = cos(ang) * 2.55
        var pz: float = sin(ang) * 2.55
        var pylon: BoxMesh = BoxMesh.new()
        pylon.size = Vector3(0.45, 2.0, 0.45)
        base_root.add_child(_make_mesh_node(pylon, _mat_armor, Vector3(px, 1.0, pz)))

    # Team-isolated Fallout Cloud preview dome (low-opacity shell + crisp neon boundary ring)
    var cloud_ring: TorusMesh = TorusMesh.new()
    cloud_ring.inner_radius = GC.FALLOUT_CLOUD_RADIUS - 0.14
    cloud_ring.outer_radius = GC.FALLOUT_CLOUD_RADIUS + 0.14
    cloud_ring.rings = 28
    cloud_ring.ring_segments = 6
    base_root.add_child(_make_mesh_node(cloud_ring, neon_mat, Vector3(0.0, 0.11, 0.0)))

    var dome_mesh: SphereMesh = SphereMesh.new()
    dome_mesh.radius = GC.FALLOUT_CLOUD_RADIUS
    dome_mesh.height = GC.FALLOUT_CLOUD_RADIUS * 1.45
    dome_mesh.radial_segments = 20
    dome_mesh.rings = 10
    dome_mesh.is_hemisphere = true
    var dome_mat: StandardMaterial3D = GC.make_cloud_dome_material(team_color, 0.09, 2.3)
    var dome: MeshInstance3D = _make_mesh_node(dome_mesh, dome_mat, Vector3(0.0, 0.05, 0.0))
    base_root.add_child(dome)


func _build_team_towers(team_sign: float, neon_mat: StandardMaterial3D) -> void:
    var root: Node3D = Node3D.new()
    root.name = "TeamAlphaTowers" if team_sign > 0.0 else "TeamOmegaTowers"
    add_child(root)

    var specs: Array[Dictionary] = GC.get_team_tower_specs()
    for spec: Dictionary in specs:
        var p: Vector3 = spec["pos"]
        var mirrored: Vector3 = Vector3(p.x, p.y, p.z * team_sign)
        var tier: String = str(spec["tier"])
        var tower: Node3D = _create_tower_silhouette(tier, neon_mat)
        tower.position = mirrored
        root.add_child(tower)
        _tower_count += 1


func _create_tower_silhouette(tier: String, neon_mat: StandardMaterial3D) -> Node3D:
    var t: Node3D = Node3D.new()
    var base_mesh: CylinderMesh = CylinderMesh.new()
    base_mesh.top_radius = 0.92
    base_mesh.bottom_radius = 1.18
    base_mesh.height = 0.34
    base_mesh.radial_segments = 6
    t.add_child(_make_mesh_node(base_mesh, _mat_armor, Vector3(0.0, 0.17, 0.0)))

    var halo_pivot: Node3D = Node3D.new()
    var halo_y: float = 2.05

    if tier == "capacitor":
        # Twin vertical battery pillars + crown ring
        var pillar: CylinderMesh = CylinderMesh.new()
        pillar.top_radius = 0.26
        pillar.bottom_radius = 0.32
        pillar.height = 2.05
        pillar.radial_segments = 8
        t.add_child(_make_mesh_node(pillar, _mat_armor, Vector3(-0.38, 1.18, 0.0)))
        t.add_child(_make_mesh_node(pillar, _mat_armor, Vector3(0.38, 1.18, 0.0)))
        var cell: SphereMesh = SphereMesh.new()
        cell.radius = 0.34
        cell.height = 0.68
        cell.radial_segments = 10
        cell.rings = 8
        t.add_child(_make_mesh_node(cell, neon_mat, Vector3(0.0, 2.38, 0.0)))
        halo_y = 2.38
    elif tier == "accelerator":
        # Angled coil chassis + floating mid core
        var body: CylinderMesh = CylinderMesh.new()
        body.top_radius = 0.36
        body.bottom_radius = 0.64
        body.height = 1.95
        body.radial_segments = 6
        t.add_child(_make_mesh_node(body, _mat_armor, Vector3(0.0, 1.12, 0.0)))
        var ring_mid: TorusMesh = TorusMesh.new()
        ring_mid.inner_radius = 0.56
        ring_mid.outer_radius = 0.72
        ring_mid.rings = 14
        ring_mid.ring_segments = 6
        t.add_child(_make_mesh_node(ring_mid, neon_mat, Vector3(0.0, 1.55, 0.0)))
        halo_y = 2.25
    else:
        # Containment: sleek spire prism + outer guard ring
        var spire: CylinderMesh = CylinderMesh.new()
        spire.top_radius = 0.14
        spire.bottom_radius = 0.54
        spire.height = 1.90
        spire.radial_segments = 4
        t.add_child(_make_mesh_node(spire, _mat_armor, Vector3(0.0, 1.12, 0.0)))
        var cap: SphereMesh = SphereMesh.new()
        cap.radius = 0.28
        cap.height = 0.56
        cap.radial_segments = 10
        cap.rings = 6
        t.add_child(_make_mesh_node(cap, neon_mat, Vector3(0.0, 2.25, 0.0)))
        halo_y = 1.85

    var halo_mesh: TorusMesh = TorusMesh.new()
    halo_mesh.inner_radius = 0.66
    halo_mesh.outer_radius = 0.80
    halo_mesh.rings = 16
    halo_mesh.ring_segments = 6
    halo_pivot.position = Vector3(0.0, halo_y, 0.0)
    halo_pivot.set_meta("base_y", halo_y)
    halo_pivot.add_child(_make_mesh_node(halo_mesh, neon_mat, Vector3.ZERO))
    t.add_child(halo_pivot)
    _tower_halos.append(halo_pivot)
    return t


func _build_covalent_center() -> void:
    var center: Node3D = Node3D.new()
    center.name = "LivingCovalentBond"
    add_child(center)

    # Concentric plaza deck
    var base_disk: CylinderMesh = CylinderMesh.new()
    base_disk.top_radius = GC.COVALENT_PLAZA_RADIUS
    base_disk.bottom_radius = GC.COVALENT_PLAZA_RADIUS + 0.5
    base_disk.height = 0.20
    base_disk.radial_segments = 16
    center.add_child(_make_mesh_node(base_disk, _mat_armor_dark, Vector3(0.0, 0.06, 0.0)))

    var rim_outer: TorusMesh = TorusMesh.new()
    rim_outer.inner_radius = GC.COVALENT_PLAZA_RADIUS - 0.18
    rim_outer.outer_radius = GC.COVALENT_PLAZA_RADIUS + 0.12
    rim_outer.rings = 32
    rim_outer.ring_segments = 6
    center.add_child(_make_mesh_node(rim_outer, _mat_cycle_ring, Vector3(0.0, 0.17, 0.0)))

    var rim_inner: TorusMesh = TorusMesh.new()
    rim_inner.inner_radius = 3.15
    rim_inner.outer_radius = 3.40
    rim_inner.rings = 24
    rim_inner.ring_segments = 6
    center.add_child(_make_mesh_node(rim_inner, _mat_cycle_core, Vector3(0.0, 0.19, 0.0)))

    # Double bonded atomic nuclei + twin glowing covalent beams
    _bond_pivot = Node3D.new()
    _bond_pivot.position = Vector3(0.0, 2.35, 0.0)
    center.add_child(_bond_pivot)

    var nuc_mesh: SphereMesh = SphereMesh.new()
    nuc_mesh.radius = 0.88
    nuc_mesh.height = 1.76
    nuc_mesh.radial_segments = 16
    nuc_mesh.rings = 12
    _bond_pivot.add_child(_make_mesh_node(nuc_mesh, _mat_alpha_neon, Vector3(-1.45, 0.0, 0.0)))
    _bond_pivot.add_child(_make_mesh_node(nuc_mesh, _mat_omega_neon, Vector3(1.45, 0.0, 0.0)))

    var bridge_mesh: BoxMesh = BoxMesh.new()
    bridge_mesh.size = Vector3(2.90, 0.18, 0.18)
    _bond_pivot.add_child(_make_mesh_node(bridge_mesh, _mat_cycle_core, Vector3(0.0, 0.24, 0.0)))
    _bond_pivot.add_child(_make_mesh_node(bridge_mesh, _mat_cycle_core, Vector3(0.0, -0.24, 0.0)))

    # 3 tilted orbital electron rings showcasing 3-phase Stellar Cycle
    for i: int in range(3):
        var r_pivot: Node3D = Node3D.new()
        r_pivot.position = Vector3(0.0, 2.35, 0.0)
        r_pivot.rotation.x = deg_to_rad(30.0 + 36.0 * float(i))
        r_pivot.rotation.z = deg_to_rad(-28.0 + 42.0 * float(i))
        var orbit: TorusMesh = TorusMesh.new()
        orbit.inner_radius = 2.65 + 0.62 * float(i)
        orbit.outer_radius = 2.79 + 0.62 * float(i)
        orbit.rings = 28
        orbit.ring_segments = 6
        var mat_pick: StandardMaterial3D = _mat_cycle_core if i == 1 else _mat_cycle_ring
        r_pivot.add_child(_make_mesh_node(orbit, mat_pick, Vector3.ZERO))
        center.add_child(r_pivot)
        _bond_rings.append(r_pivot)


func _build_catalytic_prisms() -> void:
    var boss_root: Node3D = Node3D.new()
    boss_root.name = "CatalyticPrismShrines"
    add_child(boss_root)

    # West & East symmetric boss alcoves, each displaying 3 orbiting spawn-charge pips (3x Catalytic Prism rule)
    for sx: float in [-1.0, 1.0]:
        var pos: Vector3 = Vector3(GC.PRISM_PIT_X * sx, 0.0, 0.0)
        var pit: CylinderMesh = CylinderMesh.new()
        pit.top_radius = 2.8
        pit.bottom_radius = 3.2
        pit.height = 0.16
        pit.radial_segments = 6
        boss_root.add_child(_make_mesh_node(pit, _mat_armor_dark, pos + Vector3(0.0, 0.04, 0.0)))

        var pit_ring: TorusMesh = TorusMesh.new()
        pit_ring.inner_radius = 2.55
        pit_ring.outer_radius = 2.85
        pit_ring.rings = 18
        pit_ring.ring_segments = 6
        boss_root.add_child(_make_mesh_node(pit_ring, _mat_prism_neon, pos + Vector3(0.0, 0.12, 0.0)))

        # Stylized octahedron crystal built from mirrored 4-sided cones
        var pivot: Node3D = Node3D.new()
        pivot.position = pos + Vector3(0.0, 2.15, 0.0)
        var cone: CylinderMesh = CylinderMesh.new()
        cone.top_radius = 0.0
        cone.bottom_radius = 0.85
        cone.height = 1.40
        cone.radial_segments = 4
        pivot.add_child(_make_mesh_node(cone, _mat_prism_neon, Vector3(0.0, 0.70, 0.0)))
        var lower: MeshInstance3D = _make_mesh_node(cone, _mat_prism_neon, Vector3(0.0, -0.70, 0.0))
        lower.rotation.x = deg_to_rad(180.0)
        pivot.add_child(lower)
        boss_root.add_child(pivot)
        _prism_pivots.append(pivot)

        # 3 small orbiting gold-emerald charge crystals representing 3x match spawns
        var orb_root: Node3D = Node3D.new()
        orb_root.position = pos + Vector3(0.0, 1.55, 0.0)
        var pip_mesh: SphereMesh = SphereMesh.new()
        pip_mesh.radius = 0.19
        pip_mesh.height = 0.38
        pip_mesh.radial_segments = 8
        pip_mesh.rings = 6
        for j: int in range(GC.MID_BOSS_SPAWN_COUNT):
            var a: float = TAU * float(j) / float(GC.MID_BOSS_SPAWN_COUNT)
            orb_root.add_child(_make_mesh_node(pip_mesh, _mat_gold_neon, Vector3(cos(a) * 1.95, 0.0, sin(a) * 1.95)))
        boss_root.add_child(orb_root)
        _prism_charge_orbits.append(orb_root)
        _prism_shrine_count += 1


func _build_singularity_horizon() -> void:
    # End Boss dramatic cosmic backdrop floating far north behind Omega base
    var root: Node3D = Node3D.new()
    root.name = "SingularityColliderHorizon"
    root.position = GC.SINGULARITY_POS
    root.rotation.x = deg_to_rad(72.0)
    add_child(root)

    var core: SphereMesh = SphereMesh.new()
    core.radius = 3.1
    core.height = 6.2
    core.radial_segments = 16
    core.rings = 12
    root.add_child(_make_mesh_node(core, _mat_slab, Vector3.ZERO))

    var disk_a: TorusMesh = TorusMesh.new()
    disk_a.inner_radius = 4.35
    disk_a.outer_radius = 5.15
    disk_a.rings = 28
    disk_a.ring_segments = 8
    var ring_a: MeshInstance3D = _make_mesh_node(disk_a, _mat_singularity_neon, Vector3.ZERO)
    root.add_child(ring_a)
    _singularity_rings.append(ring_a)

    var disk_b: TorusMesh = TorusMesh.new()
    disk_b.inner_radius = 6.10
    disk_b.outer_radius = 6.45
    disk_b.rings = 28
    disk_b.ring_segments = 6
    var ring_b: MeshInstance3D = _make_mesh_node(disk_b, _mat_alpha_lane, Vector3.ZERO)
    ring_b.rotation.y = deg_to_rad(25.0)
    root.add_child(ring_b)
    _singularity_rings.append(ring_b)


func _build_electrons(team_sign: float, neon_mat: StandardMaterial3D) -> void:
    var root: Node3D = Node3D.new()
    root.name = "AlphaElectrons" if team_sign > 0.0 else "OmegaElectrons"
    add_child(root)

    var lane_defs: Array[Dictionary] = GC.get_electron_lane_paths(team_sign)
    var lane_idx: int = 0
    for lane: Dictionary in lane_defs:
        if str(lane["name"]) == "_anchor":
            continue
        var start_p: Vector3 = lane["start"]
        var end_p: Vector3 = lane["end"]
        var side_v: Vector3 = lane["side"]
        for tier_i: int in range(GC.ELECTRONS_PER_LANE_PER_TEAM):
            # Subtle size progression previewing T1 -> T10 every 1:30 evolution
            var radius: float = 0.31 + 0.06 * float(tier_i)
            var orb_mesh: SphereMesh = SphereMesh.new()
            orb_mesh.radius = radius
            orb_mesh.height = radius * 2.0
            orb_mesh.radial_segments = 10
            orb_mesh.rings = 8
            var orb: MeshInstance3D = _make_mesh_node(orb_mesh, neon_mat, start_p)
            root.add_child(orb)
            _electron_entries.append({
                "node": orb,
                "start": start_p,
                "end": end_p,
                "side": side_v,
                "offset": 0.16 + 0.31 * float(tier_i) + 0.07 * float(lane_idx),
                "speed": 0.085 + 0.012 * float(tier_i),
                "phase": float(lane_idx) * 2.1 + float(tier_i) * 1.3 + (0.0 if team_sign > 0.0 else 3.14)
            })
            _electron_count += 1
        lane_idx += 1


func _make_mesh_node(
    mesh: Mesh,
    mat: Material,
    pos: Vector3
) -> MeshInstance3D:
    var node: MeshInstance3D = MeshInstance3D.new()
    node.mesh = mesh
    node.material_override = mat
    node.position = pos
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func _add_beam(
    parent: Node3D,
    start_p: Vector3,
    end_p: Vector3,
    width: float,
    height: float,
    mat: Material
) -> MeshInstance3D:
    var delta: Vector3 = end_p - start_p
    var length: float = delta.length()
    if length < 0.01:
        return null
    var box: BoxMesh = BoxMesh.new()
    box.size = Vector3(width, height, length)
    var node: MeshInstance3D = _make_mesh_node(box, mat, (start_p + end_p) * 0.5)
    var dir: Vector3 = delta / length
    var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
    node.basis = Basis.looking_at(dir, up_ref)
    parent.add_child(node)
    return node
