class_name HeroController
extends Node3D
## Playable Alpha Scientist Vanguard with HP, Energy, EXP, Gold, active element
## visor tint, radioactive aura ring, RMB move, and always-on WASD sliding.

const GC := preload("res://scripts/game_constants.gd")

var max_hp: float = 1000.0
var hp: float = 1000.0
var max_energy: float = 100.0
var energy: float = 100.0
var energy_regen: float = 8.0
var exp_pts: int = 0
var gold: int = 0
var alive: bool = true
var respawn_timer: float = 0.0
var spawn_pos: Vector3 = Vector3(0.0, 0.0, 38.0)

var _target_pos: Vector3 = Vector3(0.0, 0.0, 38.0)
var _has_click_target: bool = false
var _walls: Array[Dictionary] = []
var _ping_ring: MeshInstance3D
var _ping_timer: float = 0.0
var _visor_mat: StandardMaterial3D
var _aura_ring: MeshInstance3D
var _hp_fill: MeshInstance3D
var _aura_phase: float = 0.0


func setup(wall_colliders: Array[Dictionary], shadow_mat: StandardMaterial3D, energy_cap: float, regen: float) -> void:
    _walls = wall_colliders
    max_energy = energy_cap
    energy = energy_cap
    energy_regen = regen
    position = spawn_pos

    var coat_mat: StandardMaterial3D = GC.make_matte_material(Color(0.22, 0.29, 0.42), 0.55, 0.25)
    var trim_mat: StandardMaterial3D = GC.make_matte_material(GC.BRASS_MUTED, 0.38, 0.65)
    _visor_mat = GC.make_focal_glow(GC.TEAM_ALPHA, 2.35)

    var pm: PlaneMesh = PlaneMesh.new()
    pm.size = Vector2(3.3, 3.3)
    add_child(_part(pm, shadow_mat, Vector3(0.0, 0.14, 0.0)))

    var ring: TorusMesh = TorusMesh.new()
    ring.inner_radius = 1.12
    ring.outer_radius = 1.28
    ring.rings = 24
    ring.ring_segments = 6
    add_child(_part(ring, _visor_mat, Vector3(0.0, 0.17, 0.0)))

    # Radioactive Legend aura ring (shown when Tc/U equipped)
    var rad_t: TorusMesh = TorusMesh.new()
    rad_t.inner_radius = 1.75
    rad_t.outer_radius = 1.98
    rad_t.rings = 28
    rad_t.ring_segments = 6
    var rad_mat: StandardMaterial3D = GC.make_focal_glow(Color(0.72, 0.96, 0.24), 2.45)
    _aura_ring = _part(rad_t, rad_mat, Vector3(0.0, 0.26, 0.0))
    _aura_ring.visible = false
    add_child(_aura_ring)

    var body: CapsuleMesh = CapsuleMesh.new()
    body.radius = 0.54
    body.height = 1.90
    add_child(_part(body, coat_mat, Vector3(0.0, 1.04, 0.0)))

    var shoulders: BoxMesh = BoxMesh.new()
    shoulders.size = Vector3(1.42, 0.38, 0.64)
    add_child(_part(shoulders, trim_mat, Vector3(0.0, 1.42, 0.0)))

    var visor: BoxMesh = BoxMesh.new()
    visor.size = Vector3(0.58, 0.18, 0.24)
    add_child(_part(visor, _visor_mat, Vector3(0.0, 1.74, -0.45)))

    # Spatial floating HP bar (billboard quad)
    var bg_m: QuadMesh = QuadMesh.new()
    bg_m.size = Vector2(2.6, 0.28)
    var bg_mat: StandardMaterial3D = _make_bar_mat(Color(0.08, 0.10, 0.14))
    add_child(_part(bg_m, bg_mat, Vector3(0.0, 3.05, 0.0)))

    var fg_m: QuadMesh = QuadMesh.new()
    fg_m.size = Vector2(2.48, 0.20)
    var fg_mat: StandardMaterial3D = _make_bar_mat(GC.PRISM_EMERALD)
    _hp_fill = _part(fg_m, fg_mat, Vector3(0.0, 3.05, 0.02))
    add_child(_hp_fill)

    var ping_m: TorusMesh = TorusMesh.new()
    ping_m.inner_radius = 0.9
    ping_m.outer_radius = 1.15
    ping_m.rings = 20
    ping_m.ring_segments = 6
    _ping_ring = _part(ping_m, _visor_mat, Vector3.ZERO)
    _ping_ring.visible = false
    get_parent().add_child(_ping_ring)


func apply_element_visual(col: Color, is_radioactive: bool) -> void:
    if _visor_mat != null:
        _visor_mat.emission = col
        _visor_mat.albedo_color = col.lerp(Color.WHITE, 0.14)
    if _aura_ring != null:
        _aura_ring.visible = is_radioactive


func set_move_target(world_pos: Vector3) -> void:
    if not alive:
        return
    _target_pos = _clamp_diamond(Vector3(world_pos.x, 0.0, world_pos.z))
    _has_click_target = true
    if _ping_ring != null:
        _ping_ring.position = _target_pos + Vector3(0.0, 0.22, 0.0)
        _ping_ring.scale = Vector3.ONE
        _ping_ring.visible = true
        _ping_timer = 0.50


func spend_energy(cost: float) -> bool:
    if energy < cost:
        return false
    energy -= cost
    return true


func take_damage(amount: float) -> bool:
    if not alive:
        return false
    hp = maxf(hp - amount, 0.0)
    _update_hp_bar()
    if hp <= 0.0:
        alive = false
        visible = false
        respawn_timer = 4.5
        return true
    return false


func update_hero(delta: float, wasd_dir: Vector2) -> void:
    if not alive:
        respawn_timer -= delta
        if respawn_timer <= 0.0:
            alive = true
            visible = true
            hp = max_hp
            energy = max_energy
            position = spawn_pos
            _has_click_target = false
            _update_hp_bar()
        return

    energy = minf(energy + energy_regen * delta, max_energy)
    if position.distance_to(Vector3(0.0, 0.0, GC.BASE_Z)) <= GC.FALLOUT_CLOUD_RADIUS:
        hp = minf(hp + 45.0 * delta, max_hp)
        _update_hp_bar()

    var vel: Vector3 = Vector3.ZERO
    if wasd_dir.length_squared() > 0.01:
        _has_click_target = false
        var d: Vector2 = wasd_dir.normalized()
        vel = Vector3(d.x, 0.0, d.y) * GC.HERO_MOVE_SPEED
    elif _has_click_target:
        var diff: Vector3 = _target_pos - position
        diff.y = 0.0
        var dist: float = diff.length()
        if dist < 0.4:
            _has_click_target = false
        else:
            vel = (diff / dist) * GC.HERO_MOVE_SPEED

    if vel.length_squared() > 0.01:
        position = _clamp_diamond(_resolve_obstacles(position + vel * delta))
        rotation.y = lerp_angle(rotation.y, atan2(-vel.x, -vel.z), clampf(delta * 10.0, 0.0, 1.0))

    if _aura_ring != null and _aura_ring.visible:
        _aura_phase += delta * 3.8
        _aura_ring.scale = Vector3.ONE * (0.94 + 0.14 * sin(_aura_phase))

    if _ping_timer > 0.0 and _ping_ring != null:
        _ping_timer -= delta
        var k: float = clampf(1.0 - _ping_timer / 0.50, 0.0, 1.0)
        _ping_ring.scale = Vector3.ONE * (0.65 + k * 0.85)
        if _ping_timer <= 0.0:
            _ping_ring.visible = false


func _update_hp_bar() -> void:
    if _hp_fill != null:
        _hp_fill.scale.x = clampf(hp / max_hp, 0.02, 1.0)


func _make_bar_mat(col: Color) -> StandardMaterial3D:
    var m: StandardMaterial3D = StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    m.albedo_color = col
    m.emission_enabled = true
    m.emission = col
    m.emission_energy_multiplier = 1.4
    return m


func _resolve_obstacles(p: Vector3) -> Vector3:
    var x: float = p.x
    var z: float = p.z
    var pad: float = GC.HERO_RADIUS
    for w: Dictionary in _walls:
        var cx: float = float(w["cx"])
        var cz: float = float(w["cz"])
        var hx: float = float(w["hx"]) + pad
        var hz: float = float(w["hz"]) + pad
        var dx: float = x - cx
        var dz: float = z - cz
        if absf(dx) < hx and absf(dz) < hz:
            if (hx - absf(dx)) < (hz - absf(dz)):
                x = cx + (hx if dx >= 0.0 else -hx)
            else:
                z = cz + (hz if dz >= 0.0 else -hz)
    return Vector3(x, 0.0, z)


func _clamp_diamond(p: Vector3) -> Vector3:
    var s: float = absf(p.x) + absf(p.z)
    if s > GC.PLAYABLE_SUM_BOUND:
        var f: float = GC.PLAYABLE_SUM_BOUND / s
        return Vector3(p.x * f, 0.0, p.z * f)
    return Vector3(p.x, 0.0, p.z)


func _part(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
    var n: MeshInstance3D = MeshInstance3D.new()
    n.mesh = mesh
    n.material_override = mat
    n.position = pos
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n
