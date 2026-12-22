extends Node3D
## Trial of Science - Main Controller (M1.5 Locked 18x Anti-Slop Map)

const GC := preload("res://scripts/game_constants.gd")
const ArenaBuilderScript := preload("res://scripts/arena_builder.gd")
const HeroControllerScript := preload("res://scripts/hero_controller.gd")
const MinimapHUDScript := preload("res://scripts/minimap_hud.gd")

var _strings: Dictionary = {}
var _phases_meta: Array[Dictionary] = []
var _phases_visual: Array[Dictionary] = []

var _arena: ArenaBuilderScript
var _hero: HeroControllerScript
var _minimap: MinimapHUDScript
var _camera: Camera3D
var _rim_light: DirectionalLight3D
var _hud_layer: CanvasLayer

var _cam_target: Vector3 = GC.HERO_START_POS
var _cam_goal_target: Vector3 = GC.HERO_START_POS
var _cam_dist: float = GC.CAM_PLAY_DIST
var _cam_goal_dist: float = GC.CAM_PLAY_DIST
var _cam_pitch: float = deg_to_rad(GC.CAM_PLAY_PITCH_DEG)
var _cam_goal_pitch: float = deg_to_rad(GC.CAM_PLAY_PITCH_DEG)
var _follow_hero: bool = true
var _overview_mode: bool = false

var _paused: bool = false
var _elapsed: float = 0.0
var _phase_idx: int = 0
var _phase_timer: float = 0.0
var _cycle_col: Color = GC.TEAM_ALPHA
var _fps_accum: float = 0.0

var _lbl_top: Label
var _lbl_fps: Label


func _ready() -> void:
    _load_i18n("res://data/en.json")
    _phases_visual = GC.get_stellar_phases()
    _cycle_col = _phases_visual[0]["color"]

    _setup_environment()
    _setup_lights()
    _setup_world()
    _setup_camera()
    _setup_hud()
    _apply_camera_now()
    _print_report()


func _process(delta: float) -> void:
    var wasd: Vector2 = Vector2.ZERO
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): wasd.x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): wasd.x += 1.0
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): wasd.y -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): wasd.y += 1.0

    if not _paused:
        _elapsed += delta
        _phase_timer += delta
        if _phase_timer >= GC.STELLAR_PHASE_SECONDS:
            _phase_timer = fposmod(_phase_timer, GC.STELLAR_PHASE_SECONDS)
            _phase_idx = (_phase_idx + 1) % _phases_visual.size()

        if _hero != null:
            if _follow_hero or _overview_mode:
                _hero.update_hero(delta, wasd)
            else:
                _hero.update_hero(delta, Vector2.ZERO)

        var p_col: Color = _phases_visual[_phase_idx]["color"]
        var p_rim: Color = _phases_visual[_phase_idx]["rim"]
        var spd: float = float(_phases_visual[_phase_idx]["speed"])
        _cycle_col = _cycle_col.lerp(p_col, clampf(delta * 1.8, 0.0, 1.0))
        _rim_light.light_color = _rim_light.light_color.lerp(p_rim, clampf(delta * 1.6, 0.0, 1.0))
        _arena.update_arena(delta, _cycle_col, spd, _elapsed)

    if _overview_mode:
        _cam_goal_target = Vector3(0.0, 0.0, -8.0)
    elif _follow_hero and _hero != null:
        _cam_goal_target = _hero.position
    elif wasd.length_squared() > 0.01:
        var pan: Vector3 = Vector3(wasd.x, 0.0, wasd.y).normalized() * 130.0 * delta
        _cam_goal_target = (_cam_goal_target + pan).clamp(Vector3(-250.0, 0.0, -250.0), Vector3(250.0, 0.0, 250.0))

    var damp: float = clampf(delta * 7.5, 0.0, 1.0)
    _cam_target = _cam_target.lerp(_cam_goal_target, damp)
    _cam_dist = lerpf(_cam_dist, _cam_goal_dist, damp)
    _cam_pitch = lerpf(_cam_pitch, _cam_goal_pitch, damp)
    _apply_camera_now()

    if _minimap != null and _hero != null:
        _minimap.update_state(_hero.position, _cam_target)

    _fps_accum += delta
    if _fps_accum >= 0.35:
        _fps_accum = 0.0
        _refresh_top_labels()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
            _issue_click_move(mb.position)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
            _overview_mode = false
            _cam_goal_pitch = deg_to_rad(GC.CAM_PLAY_PITCH_DEG)
            _cam_goal_dist = clampf(_cam_goal_dist - 8.0, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _cam_goal_dist = clampf(_cam_goal_dist + 10.0, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
    elif event is InputEventKey:
        var ke: InputEventKey = event as InputEventKey
        if ke.pressed and not ke.echo:
            match ke.keycode:
                KEY_Y:
                    _overview_mode = false
                    _follow_hero = not _follow_hero
                    _cam_goal_dist = GC.CAM_PLAY_DIST
                    _cam_goal_pitch = deg_to_rad(GC.CAM_PLAY_PITCH_DEG)
                KEY_V:
                    _overview_mode = not _overview_mode
                    _cam_goal_dist = GC.CAM_OVERVIEW_DIST if _overview_mode else GC.CAM_PLAY_DIST
                    _cam_goal_pitch = deg_to_rad(GC.CAM_OVERVIEW_PITCH_DEG if _overview_mode else GC.CAM_PLAY_PITCH_DEG)
                KEY_SPACE:
                    _paused = not _paused
                KEY_1: _jump_phase(0)
                KEY_2: _jump_phase(1)
                KEY_3: _jump_phase(2)
                KEY_H:
                    if _hud_layer != null: _hud_layer.visible = not _hud_layer.visible


func _issue_click_move(screen_pos: Vector2) -> void:
    var ray_org: Vector3 = _camera.project_ray_origin(screen_pos)
    var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
    var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_org, ray_dir)
    if hit != null and _hero != null:
        _hero.set_move_target(hit as Vector3)


func _on_minimap_clicked(world_pos: Vector3) -> void:
    _overview_mode = false
    _follow_hero = false
    _cam_goal_target = world_pos


func _jump_phase(idx: int) -> void:
    _phase_idx = idx
    _phase_timer = 0.0
    _refresh_top_labels()


func _apply_camera_now() -> void:
    var h: float = cos(_cam_pitch) * _cam_dist
    var v: float = sin(_cam_pitch) * _cam_dist
    _camera.position = _cam_target + Vector3(0.0, v, h)
    _camera.look_at(_cam_target, Vector3.UP)


func _setup_environment() -> void:
    var env: Environment = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = GC.BG_COSMIC
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = GC.AMBIENT_COOL
    env.ambient_light_energy = 0.85
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    # Restrained Compatibility Glow (zero white washout)
    env.glow_enabled = true
    env.glow_intensity = GC.GLOW_INTENSITY
    env.glow_hdr_threshold = GC.GLOW_HDR_THRESHOLD
    env.glow_bloom = GC.GLOW_BLOOM
    var we: WorldEnvironment = WorldEnvironment.new()
    we.environment = env
    add_child(we)


func _setup_lights() -> void:
    var key: DirectionalLight3D = DirectionalLight3D.new()
    key.light_color = Color(0.95, 0.94, 0.92)
    key.light_energy = 1.05
    key.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
    key.shadow_enabled = false
    add_child(key)

    _rim_light = DirectionalLight3D.new()
    _rim_light.light_color = Color(0.28, 0.44, 0.72)
    _rim_light.light_energy = 0.45
    _rim_light.rotation_degrees = Vector3(-26.0, -145.0, 0.0)
    _rim_light.shadow_enabled = false
    add_child(_rim_light)


func _setup_world() -> void:
    _arena = ArenaBuilderScript.new()
    add_child(_arena)
    _arena.build_arena()

    _hero = HeroControllerScript.new()
    add_child(_hero)
    _hero.setup(_arena.wall_colliders, _arena.get_shadow_material())


func _setup_camera() -> void:
    _camera = Camera3D.new()
    _camera.fov = 38.0
    _camera.near = 0.5
    _camera.far = 1200.0
    _camera.current = true
    add_child(_camera)


func _setup_hud() -> void:
    _hud_layer = CanvasLayer.new()
    add_child(_hud_layer)
    var root: Control = Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.layout_direction = Control.LAYOUT_DIRECTION_RTL if str(_strings.get("meta", {}).get("dir", "ltr")) == "rtl" else Control.LAYOUT_DIRECTION_LTR
    _hud_layer.add_child(root)

    # Top-center compact cycle + timer pill (clean non-slop HUD)
    var top_bar: PanelContainer = PanelContainer.new()
    top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
    top_bar.offset_top = 12
    top_bar.offset_left = -95
    top_bar.offset_right = 95
    top_bar.add_theme_stylebox_override("panel", _pill_style())
    _lbl_top = _hud_lbl("00:00  |  Nebula", 13, Color(0.90, 0.94, 0.98))
    _lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top_bar.add_child(_lbl_top)
    root.add_child(top_bar)

    # Top-right micro FPS chip
    var fps_bar: PanelContainer = PanelContainer.new()
    fps_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    fps_bar.offset_top = 12
    fps_bar.offset_right = -14
    fps_bar.offset_left = -88
    fps_bar.add_theme_stylebox_override("panel", _pill_style())
    _lbl_fps = _hud_lbl("60 FPS", 12, GC.PRISM_EMERALD)
    _lbl_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    fps_bar.add_child(_lbl_fps)
    root.add_child(fps_bar)

    # Bottom-right interactive Diamond Minimap
    _minimap = MinimapHUDScript.new()
    _minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    _minimap.offset_left = -202
    _minimap.offset_top = -202
    _minimap.offset_right = -14
    _minimap.offset_bottom = -14
    _minimap.setup(_arena)
    _minimap.map_clicked.connect(_on_minimap_clicked)
    root.add_child(_minimap)

    # Subtle bottom-left single-line hint
    var hint: Label = _hud_lbl(
        str(_strings.get("hud", {}).get("hint", "RMB Move | WASD Walk | Y Lock | V Map | Wheel Zoom")),
        11, Color(0.75, 0.80, 0.88, 0.72)
    )
    hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    hint.offset_left = 14
    hint.offset_top = -26
    hint.offset_right = 620
    hint.offset_bottom = -10
    root.add_child(hint)


func _pill_style() -> StyleBoxFlat:
    var s: StyleBoxFlat = StyleBoxFlat.new()
    s.bg_color = Color(0.055, 0.075, 0.125, 0.84)
    s.border_color = Color(0.42, 0.50, 0.64, 0.42)
    s.set_border_width_all(1)
    s.set_corner_radius_all(6)
    s.content_margin_left = 10
    s.content_margin_right = 10
    s.content_margin_top = 5
    s.content_margin_bottom = 5
    return s


func _hud_lbl(txt: String, sz: int, col: Color) -> Label:
    var l: Label = Label.new()
    l.text = txt
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", col)
    return l


func _refresh_top_labels() -> void:
    var mins: int = int(_elapsed) / 60
    var secs: int = int(_elapsed) % 60
    var p_name: String = str(_phases_meta[_phase_idx].get("name", "Nebula")) if _phase_idx < _phases_meta.size() else "Nebula"
    var mode_tag: String = "MAP" if _overview_mode else ("LOCK" if _follow_hero else "FREE")
    _lbl_top.text = "%02d:%02d  |  %s  |  %s" % [mins, secs, p_name, mode_tag]
    _lbl_fps.text = "%d FPS" % int(Engine.get_frames_per_second())


func _load_i18n(path: String) -> void:
    if not FileAccess.file_exists(path): return
    var parsed: Variant = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
    if typeof(parsed) == TYPE_DICTIONARY:
        _strings = parsed as Dictionary
        for item: Variant in (_strings.get("phases", []) as Array):
            if typeof(item) == TYPE_DICTIONARY: _phases_meta.append(item as Dictionary)


func _print_report() -> void:
    var c: Dictionary = _arena.get_summary_counts()
    print("=== Trial of Science M1.5 (18x Anti-Slop Map) READY ===")
    print("Renderer: %s | Mid Span: %.0fm | Walls: %d | Towers: %d | Electrons: %d" % [
        RenderingServer.get_current_rendering_method(), float(c["mid_span_m"]),
        int(c["walls"]), int(c["towers"]), int(c["electrons"])
    ])
