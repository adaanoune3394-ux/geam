class_name MinimapHUD
extends Control
## Interactive vector Diamond Minimap showing real 18x layout, jungle walls,
## 18 towers, 2 Prisms, 18 electrons, hero marker, and camera reticle.

signal map_clicked(world_pos: Vector3)

const GC := preload("res://scripts/game_constants.gd")

var _arena_ref: Node
var _hero_pos: Vector3 = Vector3.ZERO
var _cam_pos: Vector3 = Vector3.ZERO
var _dragging: bool = false


func setup(arena_node: Node) -> void:
    _arena_ref = arena_node
    custom_minimum_size = Vector2(188.0, 188.0)
    size = Vector2(188.0, 188.0)
    mouse_filter = Control.MOUSE_FILTER_STOP


func update_state(hero_pos: Vector3, cam_pos: Vector3) -> void:
    _hero_pos = hero_pos
    _cam_pos = cam_pos
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        if mb.button_index == MOUSE_BUTTON_LEFT:
            _dragging = mb.pressed
            if mb.pressed:
                _emit_world(mb.position)
    elif event is InputEventMouseMotion and _dragging:
        _emit_world((event as InputEventMouseMotion).position)


func _emit_world(local_p: Vector2) -> void:
    var half: float = size.x * 0.5
    var scale_w: float = GC.SLAB_TOP_RADIUS / (half * 0.90)
    var wx: float = clampf((local_p.x - half) * scale_w, -GC.PLAYABLE_SUM_BOUND, GC.PLAYABLE_SUM_BOUND)
    var wz: float = clampf((local_p.y - half) * scale_w, -GC.PLAYABLE_SUM_BOUND, GC.PLAYABLE_SUM_BOUND)
    map_clicked.emit(Vector3(wx, 0.0, wz))


func _to_ui(wx: float, wz: float) -> Vector2:
    var half: float = size.x * 0.5
    var s: float = (half * 0.90) / GC.SLAB_TOP_RADIUS
    return Vector2(half + wx * s, half + wz * s)


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.11, 0.84), true)
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.52, 0.65, 0.48), false, 1.5)

    var d_pts: PackedVector2Array = PackedVector2Array([
        _to_ui(0.0, GC.DIAMOND_FRAME_RADIUS), _to_ui(GC.DIAMOND_FRAME_RADIUS, 0.0),
        _to_ui(0.0, -GC.DIAMOND_FRAME_RADIUS), _to_ui(-GC.DIAMOND_FRAME_RADIUS, 0.0)
    ])
    draw_colored_polygon(d_pts, Color(0.11, 0.145, 0.21, 1.0))

    # Lanes
    var lc: Color = Color(0.28, 0.34, 0.44, 0.95)
    draw_line(_to_ui(0.0, GC.BASE_Z), _to_ui(0.0, -GC.BASE_Z), lc, 3.0)
    draw_line(_to_ui(0.0, GC.BASE_Z), _to_ui(-GC.SIDE_CORNER_X, 0.0), lc, 2.8)
    draw_line(_to_ui(-GC.SIDE_CORNER_X, 0.0), _to_ui(0.0, -GC.BASE_Z), lc, 2.8)
    draw_line(_to_ui(0.0, GC.BASE_Z), _to_ui(GC.SIDE_CORNER_X, 0.0), lc, 2.8)
    draw_line(_to_ui(GC.SIDE_CORNER_X, 0.0), _to_ui(0.0, -GC.BASE_Z), lc, 2.8)

    # Jungle wall blocks
    for w: Dictionary in GC.get_jungle_wall_specs():
        var tl: Vector2 = _to_ui(float(w["cx"]) - float(w["sx"]) * 0.5, float(w["cz"]) - float(w["sz"]) * 0.5)
        var br: Vector2 = _to_ui(float(w["cx"]) + float(w["sx"]) * 0.5, float(w["cz"]) + float(w["sz"]) * 0.5)
        draw_rect(Rect2(tl, br - tl), Color(0.06, 0.08, 0.125, 0.95), true)

    # Prisms & Covalent Center
    draw_circle(_to_ui(0.0, 0.0), 4.5, GC.GOLD_ACCENT)
    draw_circle(_to_ui(-GC.PRISM_PIT_X, 0.0), 3.2, GC.PRISM_EMERALD)
    draw_circle(_to_ui(GC.PRISM_PIT_X, 0.0), 3.2, GC.PRISM_EMERALD)

    # Reactors
    draw_circle(_to_ui(0.0, GC.BASE_Z), 5.0, GC.TEAM_ALPHA)
    draw_circle(_to_ui(0.0, -GC.BASE_Z), 5.0, GC.TEAM_OMEGA)

    # Towers & Electrons
    if _arena_ref != null:
        for tp: Dictionary in _arena_ref.tower_map_points:
            var col: Color = GC.TEAM_ALPHA if int(tp["team"]) > 0 else GC.TEAM_OMEGA
            draw_circle(_to_ui(tp["pos"].x, tp["pos"].z), 2.5, col)
        for ep: Dictionary in _arena_ref.electron_map_points:
            var ecol: Color = GC.TEAM_ALPHA.lerp(Color.WHITE, 0.3) if int(ep["team"]) > 0 else GC.TEAM_OMEGA.lerp(Color.WHITE, 0.3)
            draw_circle(_to_ui(ep["pos"].x, ep["pos"].z), 1.5, ecol)

    # Camera reticle + Hero dot
    var cp: Vector2 = _to_ui(_cam_pos.x, _cam_pos.z)
    draw_rect(Rect2(cp - Vector2(10.0, 7.0), Vector2(20.0, 14.0)), Color(1.0, 1.0, 1.0, 0.55), false, 1.0)
    draw_circle(_to_ui(_hero_pos.x, _hero_pos.z), 3.8, Color.WHITE)
    draw_circle(_to_ui(_hero_pos.x, _hero_pos.z), 2.6, GC.TEAM_ALPHA)
