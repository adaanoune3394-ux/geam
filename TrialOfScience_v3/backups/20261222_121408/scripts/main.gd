extends Node3D
## Trial of Science — Single Root Scene Controller (Milestone 1 / Gate G1)
## Manages Compatibility WorldEnvironment, minimal lighting, smooth isometric camera,
## 3-phase Stellar Cycle preview, i18n JSON loading, and sleek corner FPS HUD.

const GC := preload("res://scripts/game_constants.gd")
const ArenaBuilderScript := preload("res://scripts/arena_builder.gd")

var _strings: Dictionary = {}
var _phases_meta: Array[Dictionary] = []
var _phases_visual: Array[Dictionary] = []

var _arena: ArenaBuilderScript
var _camera: Camera3D
var _rim_light: DirectionalLight3D

# Smooth damped isometric camera state
var _cam_target: Vector3 = GC.CAM_START_TARGET
var _cam_goal_target: Vector3 = GC.CAM_START_TARGET
var _cam_dist: float = GC.CAM_START_DIST
var _cam_goal_dist: float = GC.CAM_START_DIST
var _cam_yaw: float = deg_to_rad(GC.CAM_START_YAW_DEG)
var _cam_goal_yaw: float = deg_to_rad(GC.CAM_START_YAW_DEG)
var _cam_pitch: float = deg_to_rad(GC.CAM_START_PITCH_DEG)
var _orbit_dragging: bool = false

# Live animation & cycle timer
var _paused: bool = false
var _elapsed: float = 0.0
var _phase_index: int = 0
var _phase_timer: float = 0.0
var _cycle_color_current: Color = GC.TEAM_ALPHA
var _fps_accum: float = 0.0

# HUD references
var _hud_layer: CanvasLayer
var _hud_card: PanelContainer
var _lbl_phase: Label
var _lbl_fps: Label
var _lbl_status: Label
var _lbl_hint: Label


func _ready() -> void:
    _load_i18n("res://data/en.json")
    _phases_visual = GC.get_stellar_phases()
    if _phases_visual.size() > 0:
        _cycle_color_current = _phases_visual[0]["color"]

    _setup_environment()
    _setup_lights()
    _setup_arena()
    _setup_camera()
    _setup_hud()
    _apply_camera_immediate()
    _print_startup_report()


func _process(delta: float) -> void:
    _update_camera_input(delta)

    if not _paused:
        _elapsed += delta
        _phase_timer += delta
        if _phase_timer >= GC.STELLAR_PHASE_SECONDS and _phases_visual.size() > 0:
            _phase_timer = fposmod(_phase_timer, GC.STELLAR_PHASE_SECONDS)
            _phase_index = (_phase_index + 1) % _phases_visual.size()
            _refresh_phase_label()

    if _phases_visual.size() > 0:
        var target_col: Color = _phases_visual[_phase_index]["color"]
        var target_rim: Color = _phases_visual[_phase_index]["rim"]
        var speed_mult: float = float(_phases_visual[_phase_index]["speed"])
        _cycle_color_current = _cycle_color_current.lerp(target_col, clampf(delta * 2.4, 0.0, 1.0))
        if _rim_light != null:
            _rim_light.light_color = _rim_light.light_color.lerp(target_rim, clampf(delta * 2.0, 0.0, 1.0))
        if _arena != null and not _paused:
            _arena.update_arena(delta, _cycle_color_current, speed_mult, _elapsed)

    _fps_accum += delta
    if _fps_accum >= 0.35:
        _fps_accum = 0.0
        _refresh_fps_label()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
            _orbit_dragging = mb.pressed
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
            _cam_goal_dist = clampf(_cam_goal_dist - 3.8, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _cam_goal_dist = clampf(_cam_goal_dist + 3.8, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
    elif event is InputEventMouseMotion and _orbit_dragging:
        var mm: InputEventMouseMotion = event as InputEventMouseMotion
        _cam_goal_yaw -= mm.relative.x * 0.0055
    elif event is InputEventKey:
        var ke: InputEventKey = event as InputEventKey
        if ke.pressed and not ke.echo:
            match ke.keycode:
                KEY_R:
                    _cam_goal_target = GC.CAM_START_TARGET
                    _cam_goal_dist = GC.CAM_START_DIST
                    _cam_goal_yaw = deg_to_rad(GC.CAM_START_YAW_DEG)
                KEY_SPACE:
                    _paused = not _paused
                    _refresh_status_label()
                KEY_1:
                    _jump_phase(0)
                KEY_2:
                    _jump_phase(1)
                KEY_3:
                    _jump_phase(2)
                KEY_H:
                    if _hud_layer != null:
                        _hud_layer.visible = not _hud_layer.visible
                KEY_F11:
                    _toggle_fullscreen()


func _jump_phase(idx: int) -> void:
    if idx >= 0 and idx < _phases_visual.size():
        _phase_index = idx
        _phase_timer = 0.0
        _refresh_phase_label()


func _toggle_fullscreen() -> void:
    var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
    if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
    else:
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _update_camera_input(delta: float) -> void:
    var move_x: float = 0.0
    var move_z: float = 0.0
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        move_x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        move_x += 1.0
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        move_z -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        move_z += 1.0
    if Input.is_key_pressed(KEY_Q):
        _cam_goal_yaw += delta * 1.15
    if Input.is_key_pressed(KEY_E):
        _cam_goal_yaw -= delta * 1.15

    if move_x != 0.0 or move_z != 0.0:
        var pan_speed: float = 22.0 * (_cam_dist / GC.CAM_START_DIST)
        var input_vec: Vector2 = Vector2(move_x, move_z).normalized()
        var forward: Vector3 = Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
        var right: Vector3 = Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
        var world_delta: Vector3 = (right * input_vec.x - forward * input_vec.y) * pan_speed * delta
        _cam_goal_target += world_delta
        _cam_goal_target.x = clampf(_cam_goal_target.x, -GC.CAM_PAN_BOUND, GC.CAM_PAN_BOUND)
        _cam_goal_target.z = clampf(_cam_goal_target.z, -GC.CAM_PAN_BOUND, GC.CAM_PAN_BOUND)

    var damp: float = clampf(delta * 7.5, 0.0, 1.0)
    _cam_target = _cam_target.lerp(_cam_goal_target, damp)
    _cam_dist = lerpf(_cam_dist, _cam_goal_dist, damp)
    _cam_yaw = lerpf(_cam_yaw, _cam_goal_yaw, damp)
    _apply_camera_immediate()


func _apply_camera_immediate() -> void:
    if _camera == null:
        return
    var horiz: float = cos(_cam_pitch) * _cam_dist
    var vert: float = sin(_cam_pitch) * _cam_dist
    var offset: Vector3 = Vector3(sin(_cam_yaw) * horiz, vert, cos(_cam_yaw) * horiz)
    _camera.position = _cam_target + offset
    _camera.look_at(_cam_target, Vector3.UP)


func _setup_environment() -> void:
    var env: Environment = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = GC.BG_COSMIC
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = GC.AMBIENT_COSMIC
    env.ambient_light_energy = 0.78
    env.tonemap_mode = Environment.TONE_MAPPER_ACES

    # Compatibility Glow Law: ONLY glow_enabled, glow_intensity, glow_hdr_threshold, glow_bloom
    env.glow_enabled = true
    env.glow_intensity = GC.GLOW_INTENSITY
    env.glow_hdr_threshold = GC.GLOW_HDR_THRESHOLD
    env.glow_bloom = GC.GLOW_BLOOM

    var world_env: WorldEnvironment = WorldEnvironment.new()
    world_env.name = "CosmicEnvironment"
    world_env.environment = env
    add_child(world_env)


func _setup_lights() -> void:
    # Single cool key light (shadows OFF on Intel UHD? Very cheap ORTHO optional)
    var key_light: DirectionalLight3D = DirectionalLight3D.new()
    key_light.name = "KeyLight"
    key_light.light_color = Color(0.76, 0.86, 1.0, 1.0)
    key_light.light_energy = 0.92
    key_light.rotation_degrees = Vector3(-56.0, 26.0, 0.0)
    key_light.shadow_enabled = false
    add_child(key_light)

    # Subtle opposite rim light modulated softly by active Stellar Cycle
    _rim_light = DirectionalLight3D.new()
    _rim_light.name = "StellarRimLight"
    _rim_light.light_color = Color(0.18, 0.38, 0.88, 1.0)
    _rim_light.light_energy = 0.56
    _rim_light.rotation_degrees = Vector3(-28.0, -148.0, 0.0)
    _rim_light.shadow_enabled = false
    add_child(_rim_light)


func _setup_arena() -> void:
    _arena = ArenaBuilderScript.new()
    _arena.name = "DiamondArena3D"
    add_child(_arena)
    _arena.build_arena()


func _setup_camera() -> void:
    _camera = Camera3D.new()
    _camera.name = "IsometricCamera"
    _camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    _camera.fov = 38.0
    _camera.near = 0.25
    _camera.far = 220.0
    _camera.current = true
    add_child(_camera)


func _setup_hud() -> void:
    _hud_layer = CanvasLayer.new()
    _hud_layer.name = "MinimalHUD"
    add_child(_hud_layer)

    var meta: Dictionary = _strings.get("meta", {}) as Dictionary
    var is_rtl: bool = str(meta.get("dir", "ltr")) == "rtl"

    var root_ctrl: Control = Control.new()
    root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
    root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root_ctrl.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_rtl else Control.LAYOUT_DIRECTION_LTR
    _hud_layer.add_child(root_ctrl)

    var margin: MarginContainer = MarginContainer.new()
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_top", 16)
    root_ctrl.add_child(margin)

    _hud_card = PanelContainer.new()
    _hud_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = Color(0.03, 0.045, 0.11, 0.78)
    style.border_color = Color(0.0, 0.88, 1.0, 0.52)
    style.set_border_width_all(1)
    style.set_corner_radius_all(8)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    _hud_card.add_theme_stylebox_override("panel", style)
    margin.add_child(_hud_card)

    var vbox: VBoxContainer = VBoxContainer.new()
    vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
    vbox.add_theme_constant_override("separation", 3)
    _hud_card.add_child(vbox)

    var title_lbl: Label = _make_hud_label(_t("app", "title", "Trial of Science"), 18, Color(0.92, 0.98, 1.0))
    vbox.add_child(title_lbl)

    var badge_lbl: Label = _make_hud_label(_t("hud", "arena_badge", "4v4 Diamond 3-Lane Preview"), 12, Color(0.55, 0.84, 1.0))
    vbox.add_child(badge_lbl)

    var row: HBoxContainer = HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation", 14)
    vbox.add_child(row)

    _lbl_fps = _make_hud_label("FPS: --", 12, Color(0.45, 1.0, 0.78))
    _lbl_status = _make_hud_label("LIVE", 12, Color(0.0, 0.92, 1.0))
    row.add_child(_lbl_fps)
    row.add_child(_lbl_status)

    _lbl_phase = _make_hud_label("Cycle: --", 12, Color(0.95, 0.86, 1.0))
    vbox.add_child(_lbl_phase)

    var hint_margin: MarginContainer = MarginContainer.new()
    hint_margin.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    hint_margin.offset_left = 16
    hint_margin.offset_bottom = -12
    hint_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
    hint_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hint_margin.add_theme_constant_override("margin_bottom", 6)
    root_ctrl.add_child(hint_margin)

    _lbl_hint = _make_hud_label(
        _t("hud", "controls_hint", "WASD Pan | RMB/Q/E Orbit | Wheel Zoom | 1-3 Phase | Space Pause | R Reset | H HUD | F11"),
        11,
        Color(0.72, 0.82, 0.96, 0.74)
    )
    hint_margin.add_child(_lbl_hint)

    _refresh_phase_label()
    _refresh_status_label()
    _refresh_fps_label()


func _make_hud_label(text_val: String, font_size: int, color: Color) -> Label:
    var lbl: Label = Label.new()
    lbl.text = text_val
    lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lbl.add_theme_font_size_override("font_size", font_size)
    lbl.add_theme_color_override("font_color", color)
    return lbl


func _refresh_fps_label() -> void:
    if _lbl_fps == null:
        return
    var fps: int = int(Engine.get_frames_per_second())
    _lbl_fps.text = "%s: %d" % [_t("hud", "fps_prefix", "FPS"), fps]


func _refresh_status_label() -> void:
    if _lbl_status == null:
        return
    if _paused:
        _lbl_status.text = _t("hud", "paused_tag", "PAUSED")
        _lbl_status.add_theme_color_override("font_color", GC.NEUTRAL_GOLD)
    else:
        _lbl_status.text = _t("hud", "live_tag", "LIVE")
        _lbl_status.add_theme_color_override("font_color", GC.TEAM_ALPHA)


func _refresh_phase_label() -> void:
    if _lbl_phase == null:
        return
    var p_name: String = "Nebula"
    if _phase_index < _phases_meta.size():
        p_name = str(_phases_meta[_phase_index].get("name", p_name))
    elif _phase_index < _phases_visual.size():
        p_name = str(_phases_visual[_phase_index].get("id", p_name))
    _lbl_phase.text = "%s: %s" % [_t("hud", "phase_prefix", "Cycle"), p_name]
    if _phase_index < _phases_visual.size():
        var col: Color = _phases_visual[_phase_index]["color"]
        _lbl_phase.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))


func _load_i18n(path: String) -> void:
    if not FileAccess.file_exists(path):
        push_warning("Missing i18n file: " + path)
        return
    var f: FileAccess = FileAccess.open(path, FileAccess.READ)
    if f == null:
        return
    var raw: String = f.get_as_text()
    var parsed: Variant = JSON.parse_string(raw)
    if typeof(parsed) == TYPE_DICTIONARY:
        _strings = parsed as Dictionary
        var raw_phases: Variant = _strings.get("phases", [])
        if typeof(raw_phases) == TYPE_ARRAY:
            for item: Variant in (raw_phases as Array):
                if typeof(item) == TYPE_DICTIONARY:
                    _phases_meta.append(item as Dictionary)


func _t(section: String, key: String, fallback: String) -> String:
    var sec_var: Variant = _strings.get(section, null)
    if typeof(sec_var) == TYPE_DICTIONARY:
        var sec: Dictionary = sec_var as Dictionary
        return str(sec.get(key, fallback))
    return fallback


func _print_startup_report() -> void:
    var counts: Dictionary = _arena.get_summary_counts() if _arena != null else {}
    var renderer: String = RenderingServer.get_current_rendering_method()
    print("============================================================")
    print("Trial of Science — Gate G1 Arena Ready")
    print("Renderer: %s | Glow: ENABLED (PER_PIXEL >= 2.2)" % renderer)
    print("Structures: %d Towers + %d Reactors | Electrons: %d/%d max" % [
        int(counts.get("towers", 0)),
        int(counts.get("reactors", 0)),
        int(counts.get("electrons", 0)),
        GC.MAX_ELECTRONS_TOTAL
    ])
    print("Jungle Myth Camps: %d | Catalytic Prism Shrines: %d (3x pips)" % [
        int(counts.get("myth_camps", 0)),
        int(counts.get("prism_shrines", 0))
    ])
    print("Balance flags ('?'): preserved for @DESIGN tuning")
    print("============================================================")
