class_name HeroController
extends Node3D
## Playable test vanguard standing at 2.15m tall to feel the true 18x MOBA scale.
## Supports RMB click-to-move and WASD walk with lightweight wall sliding.

const GC := preload("res://scripts/game_constants.gd")

var _target_pos: Vector3 = GC.HERO_START_POS
var _has_click_target: bool = false
var _walls: Array[Dictionary] = []
var _ping_ring: MeshInstance3D
var _ping_timer: float = 0.0


func setup(wall_colliders: Array[Dictionary], shadow_mat: StandardMaterial3D) -> void:
    _walls = wall_colliders
    position = GC.HERO_START_POS

    var coat_mat: StandardMaterial3D = GC.make_matte_material(Color(0.22, 0.29, 0.42), 0.55, 0.25)
    var trim_mat: StandardMaterial3D = GC.make_matte_material(GC.BRASS_MUTED, 0.38, 0.65)
    var visor_mat: StandardMaterial3D = GC.make_focal_glow(GC.TEAM_ALPHA, 2.35)

    # Soft blob shadow
    var pm: PlaneMesh = PlaneMesh.new()
    pm.size = Vector2(3.1, 3.1)
    var sh: MeshInstance3D = _part(pm, shadow_mat, Vector3(0.0, 0.14, 0.0))
    add_child(sh)

    # Diegetic team selection ring on ground
    var ring: TorusMesh = TorusMesh.new()
    ring.inner_radius = 1.08
    ring.outer_radius = 1.24
    ring.rings = 24
    ring.ring_segments = 6
    add_child(_part(ring, visor_mat, Vector3(0.0, 0.16, 0.0)))

    # Stylized coat silhouette + shoulders + head + glowing visor facing -Z
    var body: CapsuleMesh = CapsuleMesh.new()
    body.radius = 0.52
    body.height = 1.85
    add_child(_part(body, coat_mat, Vector3(0.0, 1.02, 0.0)))

    var shoulders: BoxMesh = BoxMesh.new()
    shoulders.size = Vector3(1.38, 0.36, 0.62)
    add_child(_part(shoulders, trim_mat, Vector3(0.0, 1.38, 0.0)))

    var visor: BoxMesh = BoxMesh.new()
    visor.size = Vector3(0.56, 0.16, 0.22)
    add_child(_part(visor, visor_mat, Vector3(0.0, 1.72, -0.44)))

    # Click waypoint ring living in parent space
    var ping_m: TorusMesh = TorusMesh.new()
    ping_m.inner_radius = 0.9
    ping_m.outer_radius = 1.15
    ping_m.rings = 20
    ping_m.ring_segments = 6
    _ping_ring = _part(ping_m, visor_mat, Vector3.ZERO)
    _ping_ring.visible = false
    get_parent().add_child(_ping_ring)


func set_move_target(world_pos: Vector3) -> void:
    _target_pos = _clamp_diamond(Vector3(world_pos.x, 0.0, world_pos.z))
    _has_click_target = true
    if _ping_ring != null:
        _ping_ring.position = _target_pos + Vector3(0.0, 0.20, 0.0)
        _ping_ring.scale = Vector3.ONE
        _ping_ring.visible = true
        _ping_timer = 0.55


func update_hero(delta: float, wasd_dir: Vector2) -> void:
    var vel: Vector3 = Vector3.ZERO
    if wasd_dir.length_squared() > 0.01:
        _has_click_target = false
        var d: Vector2 = wasd_dir.normalized()
        vel = Vector3(d.x, 0.0, d.y) * GC.HERO_MOVE_SPEED
    elif _has_click_target:
        var diff: Vector3 = _target_pos - position
        diff.y = 0.0
        var dist: float = diff.length()
        if dist < 0.35:
            _has_click_target = false
        else:
            vel = (diff / dist) * GC.HERO_MOVE_SPEED

    if vel.length_squared() > 0.01:
        var next_p: Vector3 = _resolve_obstacles(position + vel * delta)
        position = _clamp_diamond(next_p)
        var target_yaw: float = atan2(-vel.x, -vel.z)
        rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))

    if _ping_timer > 0.0 and _ping_ring != null:
        _ping_timer -= delta
        var k: float = clampf(1.0 - _ping_timer / 0.55, 0.0, 1.0)
        _ping_ring.scale = Vector3.ONE * (0.65 + k * 0.85)
        if _ping_timer <= 0.0:
            _ping_ring.visible = false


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
