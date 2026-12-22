extends Node3D
## Trial of Science - Gate G2 Main Controller (408m Diamond + 1v1 Combat Gym)

const GC := preload("res://scripts/game_constants.gd")
const DataLoaderScript := preload("res://scripts/data_loader.gd")
const SFXManagerScript := preload("res://scripts/sfx_manager.gd")
const ArenaBuilderScript := preload("res://scripts/arena_builder.gd")
const HeroControllerScript := preload("res://scripts/hero_controller.gd")
const CombatGymScript := preload("res://scripts/combat_gym.gd")
const MinimapHUDScript := preload("res://scripts/minimap_hud.gd")
const GymHUDScript := preload("res://scripts/gym_hud.gd")

var _data: DataLoaderScript
var _sfx: SFXManagerScript
var _arena: ArenaBuilderScript
var _hero: HeroControllerScript
var _gym: CombatGymScript
var _minimap: MinimapHUDScript
var _hud: GymHUDScript
var _hud_layer_mm: CanvasLayer
var _camera: Camera3D
var _rim_light: DirectionalLight3D

var _phases_visual: Array[Dictionary] = []
var _cam_target: Vector3 = Vector3(0.0, 0.0, 38.0)
var _cam_goal_target: Vector3 = Vector3(0.0, 0.0, 38.0)
var _cam_dist: float = 36.0
var _cam_goal_dist: float = 36.0
var _cam_pitch: float = deg_to_rad(47.0)
var _cam_goal_pitch: float = deg_to_rad(47.0)
var _follow_hero: bool = true
var _overview_mode: bool = false

var _paused: bool = false
var _elapsed: float = 0.0
var _phase_idx: int = 0
var _phase_timer: float = 0.0
var _cycle_col: Color = GC.TEAM_ALPHA
var _ui_accum: float = 0.0
var _alpha_pts: int = 0
var _omega_pts: int = 0
var _net_diff: int = 0


func _ready() -> void:
    call_deferred("_setup_mobile_touch_hud")
    _data = DataLoaderScript.new()
    _data.load_all()
    _phases_visual = GC.get_stellar_phases()
    _cycle_col = _phases_visual[0]["color"]

    _sfx = SFXManagerScript.new()
    add_child(_sfx)
    _sfx.setup()

    _setup_environment()
    _setup_lights()
    _setup_world()
    _setup_camera()
    _setup_hud()
    _apply_camera_now()
    print("=== Trial of Science G2 Test Gym READY | Elements: %d | Reactions: %d ===" % [
        _data.starter_elements.size(), _data.reaction_rules.size()
    ])


func _process(delta: float) -> void:
    # Always-on WASD Hero movement fix (independent of camera follow lock!)
    var wasd: Vector2 = Vector2.ZERO
    if Input.is_key_pressed(KEY_A): wasd.x -= 1.0
    if Input.is_key_pressed(KEY_D): wasd.x += 1.0
    if Input.is_key_pressed(KEY_W): wasd.y -= 1.0
    if Input.is_key_pressed(KEY_S): wasd.y += 1.0

    var arrows: Vector2 = Vector2.ZERO
    if Input.is_key_pressed(KEY_LEFT): arrows.x -= 1.0
    if Input.is_key_pressed(KEY_RIGHT): arrows.x += 1.0
    if Input.is_key_pressed(KEY_UP): arrows.y -= 1.0
    if Input.is_key_pressed(KEY_DOWN): arrows.y += 1.0

    if not _paused:
        _elapsed += delta
        _phase_timer += delta
        if _phase_timer >= 90.0:
            _phase_timer = fposmod(_phase_timer, 90.0)
            _phase_idx = (_phase_idx + 1) % _phases_visual.size()

        _hero.update_hero(delta, wasd)
        _gym.update_gym(delta)

        var p_col: Color = _phases_visual[_phase_idx]["color"]
        var p_rim: Color = _phases_visual[_phase_idx]["rim"]
        var spd: float = float(_phases_visual[_phase_idx]["speed"])
        _cycle_col = _cycle_col.lerp(p_col, clampf(delta * 1.8, 0.0, 1.0))
        _rim_light.light_color = _rim_light.light_color.lerp(p_rim, clampf(delta * 1.6, 0.0, 1.0))
        _arena.update_arena(delta, _cycle_col, spd, _elapsed)

    if _overview_mode:
        _cam_goal_target = Vector3(0.0, 0.0, -8.0)
    elif _follow_hero:
        _cam_goal_target = _hero.position
    elif arrows.length_squared() > 0.01:
        var pan: Vector3 = Vector3(arrows.x, 0.0, arrows.y).normalized() * 130.0 * delta
        _cam_goal_target = (_cam_goal_target + pan).clamp(Vector3(-250.0, 0.0, -250.0), Vector3(250.0, 0.0, 250.0))

    var damp: float = clampf(delta * 7.5, 0.0, 1.0)
    _cam_target = _cam_target.lerp(_cam_goal_target, damp)
    _cam_dist = lerpf(_cam_dist, _cam_goal_dist, damp)
    _cam_pitch = lerpf(_cam_pitch, _cam_goal_pitch, damp)
    _apply_camera_now()

    _minimap.update_state(_hero.position, _cam_target)
    _ui_accum += delta
    if _ui_accum >= 0.08:
        _ui_accum = 0.0
        var mins: int = int(_elapsed) / 60
        var secs: int = int(_elapsed) % 60
        var pn: String = str(_phases_visual[_phase_idx]["id"]).capitalize()
        var top_txt: String = "A %d | NET %+d | O %d | %02d:%02d | T%d | %s" % [
            _alpha_pts, _net_diff, _omega_pts, mins, secs, _gym.electron_tier, pn
        ]
        _hud.tick(0.08, top_txt, int(Engine.get_frames_per_second()), _hero, _gym.get_active_element(), _gym.cooldowns)


func _unhandled_input(event: InputEvent) -> void:
    # MOBILE_TOUCH_GUARD
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.device == InputEvent.DEVICE_ID_EMULATION or OS.has_feature("ios") or OS.has_feature("android"):
            return
    if event is InputEventMouseButton:
        var mb: InputEventMouseButton = event as InputEventMouseButton
        if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
            var p: Vector3 = _screen_to_ground(mb.position)
            if p != Vector3.INF: _hero.set_move_target(p)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
            _cast_at_cursor("basic")
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
            _overview_mode = false
            _cam_goal_pitch = deg_to_rad(47.0)
            _cam_goal_dist = clampf(_cam_goal_dist - 10.0, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
        elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _cam_goal_dist = clampf(_cam_goal_dist + 12.0, GC.CAM_MIN_DIST, GC.CAM_MAX_DIST)
    elif event is InputEventKey:
        var ke: InputEventKey = event as InputEventKey
        if ke.pressed and not ke.echo:
            match ke.keycode:
                KEY_E: _cast_at_cursor("s1")
                KEY_R: _cast_at_cursor("s2")
                KEY_F: _cast_at_cursor("ult")
                KEY_TAB: _gym.cycle_element(1)
                KEY_T:
                    var t: int = _gym.force_evolve_tier()
                    _hud.show_toast("Electrons Evolved -> T%d" % t, GC.GOLD_ACCENT)
                KEY_M: _hud.set_mute_visual(_sfx.toggle_mute())
                KEY_Y:
                    _overview_mode = false
                    _follow_hero = not _follow_hero
                    _cam_goal_dist = 36.0
                    _cam_goal_pitch = deg_to_rad(47.0)
                KEY_V:
                    _overview_mode = not _overview_mode
                    _cam_goal_dist = GC.CAM_OVERVIEW_DIST if _overview_mode else 36.0
                    _cam_goal_pitch = deg_to_rad(GC.CAM_OVERVIEW_PITCH_DEG if _overview_mode else 47.0)
                KEY_F1: _phase_idx = 0; _phase_timer = 0.0
                KEY_F2: _phase_idx = 1; _phase_timer = 0.0
                KEY_F3: _phase_idx = 2; _phase_timer = 0.0
                KEY_SPACE: _paused = not _paused
                KEY_H:
                    _hud.visible = not _hud.visible
                    _hud_layer_mm.visible = _hud.visible


func _cast_at_cursor(kind: String) -> void:
    var p: Vector3 = _screen_to_ground(get_viewport().get_mouse_position())
    if p == Vector3.INF:
        p = _hero.position + Vector3(-sin(_hero.rotation.y), 0.0, -cos(_hero.rotation.y)) * 10.0
    _gym.cast_action(kind, p)


func _screen_to_ground(screen_pos: Vector2) -> Vector3:
    var ro: Vector3 = _camera.project_ray_origin(screen_pos)
    var rd: Vector3 = _camera.project_ray_normal(screen_pos)
    var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ro, rd)
    return (hit as Vector3) if hit != null else Vector3.INF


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
    var ec: Dictionary = _data.balance.get("economy", {})
    _hero.setup(_arena.wall_colliders, _arena.get_shadow_material(), float(ec.get("energy_cap", 100.0)), float(ec.get("energy_regen_per_sec", 8.0)))

    _gym = CombatGymScript.new()
    add_child(_gym)
    _gym.setup(_data, _sfx, _hero, _arena)
    _gym.reaction_triggered.connect(func(en_t: String, _ar_t: String, col: Color) -> void: _hud.show_toast(en_t + "!", col))
    _gym.score_changed.connect(func(a: int, o: int, nd: int) -> void: _alpha_pts = a; _omega_pts = o; _net_diff = nd)


func _setup_camera() -> void:
    _camera = Camera3D.new()
    _camera.fov = 38.0
    _camera.near = 0.5
    _camera.far = 1200.0
    _camera.current = true
    add_child(_camera)


func _setup_hud() -> void:
    _hud = GymHUDScript.new()
    add_child(_hud)
    _hud.setup(str(_data.i18n.get("meta", {}).get("dir", "ltr")) == "rtl")
    _hud.skill_pressed.connect(func(k: String) -> void: _cast_at_cursor(k))
    _hud.switch_pressed.connect(func() -> void: _gym.cycle_element(1))
    _hud.mute_pressed.connect(func() -> void: _hud.set_mute_visual(_sfx.toggle_mute()))
    _hud.volume_changed.connect(func(v: float) -> void: _sfx.set_volume_linear(v))

    _hud_layer_mm = CanvasLayer.new()
    add_child(_hud_layer_mm)
    var mm_root: Control = Control.new()
    mm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
    mm_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud_layer_mm.add_child(mm_root)
    _minimap = MinimapHUDScript.new()
    _minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    _minimap.offset_left = -202; _minimap.offset_top = -202; _minimap.offset_right = -14; _minimap.offset_bottom = -14
    _minimap.setup(_arena)
    _minimap.map_clicked.connect(func(p: Vector3) -> void: _overview_mode = false; _follow_hero = false; _cam_goal_target = p)
    mm_root.add_child(_minimap)


func _setup_mobile_touch_hud() -> void:
    if get_node_or_null("MobileTouchHud") != null:
        return
    var touch_hud: MobileTouchHud = MobileTouchHud.new()
    touch_hud.name = "MobileTouchHud"
    add_child(touch_hud)