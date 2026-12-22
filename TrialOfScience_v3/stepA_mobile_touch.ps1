$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

$projPath = Join-Path $root "project.godot"
$mainTscnPath = Join-Path $root "main.tscn"
if (-not (Test-Path $projPath) -or -not (Test-Path $mainTscnPath)) {
    throw "Run this script from the TrialOfScience_v3 root folder containing project.godot and main.tscn."
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$backupRoot = Join-Path $root ("backups\" + $stamp)
New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
$backupsBase = Join-Path $root "backups"
$gdignorePath = Join-Path $backupsBase ".gdignore"
if (-not (Test-Path $gdignorePath)) {
    [System.IO.File]::WriteAllText($gdignorePath, "", $utf8NoBom)
}

function Backup-AndWrite {
    param(
        [string]$RelPath,
        [string]$Content
    )
    $full = Join-Path $root $RelPath
    $dir = Split-Path -Parent $full
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    if (Test-Path $full) {
        $bak = Join-Path $backupRoot $RelPath
        $bakDir = Split-Path -Parent $bak
        if (-not (Test-Path $bakDir)) {
            New-Item -ItemType Directory -Force -Path $bakDir | Out-Null
        }
        Copy-Item -Path $full -Destination $bak -Force
    }
    [System.IO.File]::WriteAllText($full, $Content, $utf8NoBom)
    return $full
}

function Set-IniSetting {
    param(
        [string]$IniText,
        [string]$Section,
        [string]$Key,
        [string]$ValueLine
    )
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($l in ($IniText -split "`r?`n")) {
        $lines.Add($l)
    }
    $secHeader = "[" + $Section + "]"
    $secIdx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -eq $secHeader) {
            $secIdx = $i
            break
        }
    }
    if ($secIdx -eq -1) {
        if ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -ne "") {
            $lines.Add("")
        }
        $lines.Add($secHeader)
        $lines.Add("$Key=$ValueLine")
        return ($lines -join "`n")
    }
    $endIdx = $lines.Count
    for ($i = $secIdx + 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim().StartsWith("[")) {
            $endIdx = $i
            break
        }
    }
    $foundIdx = -1
    for ($i = $secIdx + 1; $i -lt $endIdx; $i++) {
        $t = $lines[$i].Trim()
        if ($t.StartsWith($Key + "=")) {
            $foundIdx = $i
            break
        }
    }
    if ($foundIdx -ne -1) {
        $lines[$foundIdx] = "$Key=$ValueLine"
    } else {
        $lines.Insert($secIdx + 1, "$Key=$ValueLine")
    }
    return ($lines -join "`n")
}

# 1. Update project.godot safely
$projText = [System.IO.File]::ReadAllText($projPath, $utf8NoBom)
$projText = Set-IniSetting -IniText $projText -Section "display" -Key "window/handheld/orientation" -ValueLine "4"
$projText = Set-IniSetting -IniText $projText -Section "display" -Key "window/stretch/mode" -ValueLine '"canvas_items"'
$projText = Set-IniSetting -IniText $projText -Section "display" -Key "window/stretch/aspect" -ValueLine '"expand"'
$projText = Set-IniSetting -IniText $projText -Section "input_devices" -Key "pointing/emulate_mouse_from_touch" -ValueLine "true"
$null = Backup-AndWrite -RelPath "project.godot" -Content $projText

# 2. Write scripts/mobile_touch_hud.gd
$mobileHudCode = @'
class_name MobileTouchHud
extends CanvasLayer

const STICK_REST_OFFSET := Vector2(124.0, -122.0)
const STICK_OUTER_RADIUS := 64.0
const STICK_KNOB_RADIUS := 27.0
const STICK_DEADZONE := 0.08
const FALLBACK_MOVE_SPEED := 18.0

var _safe_root: Control
var _touch_canvas: Control
var _stick_finger: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_knob_pos: Vector2 = Vector2.ZERO
var _stick_vec: Vector2 = Vector2.ZERO
var _mouse_stick_active: bool = false

var _btn_fingers: Dictionary = {}
var _btn_flash: Dictionary = {}
var _btn_defs: Array[Dictionary] = []

var _safe_pad_l: float = 0.0
var _safe_pad_t: float = 0.0
var _safe_pad_r: float = 0.0
var _safe_pad_b: float = 0.0

var _hero: Node3D = null
var _camera: Camera3D = null
var _minimap: Control = null
var _gym_hud: Node = null
var _linked_buttons: Dictionary = {}
var _bind_retries: int = 0
var _tray_hidden: bool = false


func _ready() -> void:
	layer = 25
	process_priority = 10
	_build_overlay()
	_init_button_defs()
	_update_safe_area()
	get_viewport().size_changed.connect(_on_viewport_resized)
	call_deferred("_bind_scene_nodes")


func _build_overlay() -> void:
	_safe_root = Control.new()
	_safe_root.name = "SafeRoot"
	_safe_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_root)

	_touch_canvas = _TouchDrawSurface.new()
	_touch_canvas.name = "TouchSurface"
	_touch_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_canvas.owner_hud = self
	_safe_root.add_child(_touch_canvas)


func _init_button_defs() -> void:
	_btn_defs = [
		{"id": "basic", "label": "BASIC", "sub": "ATK", "offset": Vector2(-92.0, -90.0), "radius": 44.0, "color": Color(0.24, 0.88, 0.96, 1.0), "key": KEY_SPACE},
		{"id": "s1", "label": "S1", "sub": "Q", "offset": Vector2(-196.0, -70.0), "radius": 36.0, "color": Color(0.22, 0.82, 0.95, 1.0), "key": KEY_Q},
		{"id": "s2", "label": "S2", "sub": "E", "offset": Vector2(-180.0, -162.0), "radius": 36.0, "color": Color(0.45, 0.72, 1.0, 1.0), "key": KEY_E},
		{"id": "ult", "label": "ULT", "sub": "R", "offset": Vector2(-96.0, -198.0), "radius": 39.0, "color": Color(0.98, 0.78, 0.28, 1.0), "key": KEY_R},
		{"id": "switch", "label": "EL", "sub": "SWAP", "offset": Vector2(-254.0, -228.0), "radius": 32.0, "color": Color(0.68, 0.54, 0.98, 1.0), "key": KEY_TAB},
		{"id": "evolve", "label": "T+", "sub": "TIER", "offset": Vector2(-174.0, -248.0), "radius": 32.0, "color": Color(0.32, 0.94, 0.64, 1.0), "key": KEY_T},
	]
	for b: Dictionary in _btn_defs:
		var bid: String = str(b["id"])
		_btn_flash[bid] = 0.0


func _on_viewport_resized() -> void:
	_update_safe_area()
	_layout_existing_hud()


func _update_safe_area() -> void:
	if _safe_root == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	_safe_pad_l = 0.0
	_safe_pad_t = 0.0
	_safe_pad_r = 0.0
	_safe_pad_b = 0.0
	if OS.has_feature("ios") or OS.has_feature("android"):
		var win_size: Vector2 = Vector2(DisplayServer.window_get_size())
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if win_size.x > 0.0 and win_size.y > 0.0 and safe.size.x > 0 and safe.size.y > 0:
			var sx: float = vp_size.x / win_size.x
			var sy: float = vp_size.y / win_size.y
			_safe_pad_l = clampf(float(safe.position.x) * sx, 0.0, 96.0)
			_safe_pad_t = clampf(float(safe.position.y) * sy, 0.0, 56.0)
			_safe_pad_r = clampf(float(win_size.x - safe.end.x) * sx, 0.0, 96.0)
			_safe_pad_b = clampf(float(win_size.y - safe.end.y) * sy, 0.0, 44.0)
	_safe_root.offset_left = _safe_pad_l
	_safe_root.offset_top = _safe_pad_t
	_safe_root.offset_right = -_safe_pad_r
	_safe_root.offset_bottom = -_safe_pad_b
	if _stick_finger == -1 and not _mouse_stick_active:
		_stick_origin = _get_rest_stick_center()
		_stick_knob_pos = _stick_origin
	_touch_canvas.queue_redraw()


func _bind_scene_nodes() -> void:
	var root_node: Node = get_tree().root
	if _hero == null or not is_instance_valid(_hero):
		_hero = _find_by_script_suffix(root_node, "hero_controller.gd") as Node3D
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
	if _minimap == null or not is_instance_valid(_minimap):
		_minimap = _find_by_script_suffix(root_node, "minimap_hud.gd") as Control
	if _gym_hud == null or not is_instance_valid(_gym_hud):
		_gym_hud = _find_by_script_suffix(root_node, "gym_hud.gd")
	_scan_gym_buttons()
	_layout_existing_hud()
	if (_hero == null or _minimap == null or _linked_buttons.is_empty()) and _bind_retries < 10:
		_bind_retries += 1
		get_tree().create_timer(0.2).timeout.connect(_bind_scene_nodes)


func _find_by_script_suffix(node: Node, suffix: String) -> Node:
	var scr: Script = node.get_script() as Script
	if scr != null and scr.resource_path.ends_with(suffix):
		return node
	for child: Node in node.get_children():
		var hit: Node = _find_by_script_suffix(child, suffix)
		if hit != null:
			return hit
	return null


func _scan_gym_buttons() -> void:
	var search_root: Node = _gym_hud if _gym_hud != null else get_tree().root
	var buttons: Array[Button] = []
	_collect_buttons(search_root, buttons)
	var tray_parents: Dictionary = {}
	for btn: Button in buttons:
		var t: String = btn.text.to_upper()
		var n: String = btn.name.to_upper()
		var matched: String = ""
		if t.contains("BASIC") or t.contains("BOLT") or n.contains("BASIC"):
			matched = "basic"
		elif t.contains("S1") or t.contains("SKILL 1") or n.contains("S1"):
			matched = "s1"
		elif t.contains("S2") or t.contains("SKILL 2") or n.contains("S2"):
			matched = "s2"
		elif t.contains("ULT") or n.contains("ULT"):
			matched = "ult"
		elif t.contains("EL") or t.contains("TAB") or t.contains("SWITCH") or n.contains("SWITCH"):
			if not t.contains("VEL") and not t.contains("LEVEL"):
				matched = "switch"
		elif t.contains("EVOL") or t.contains("T+") or t.contains("TIER") or n.contains("EVOL"):
			matched = "evolve"
		if matched != "":
			_linked_buttons[matched] = btn
			var p: Node = btn.get_parent()
			if p != null:
				tray_parents[p] = int(tray_parents.get(p, 0)) + 1

	if not _tray_hidden:
		var vp_h: float = get_viewport().get_visible_rect().size.y
		for p_var: Variant in tray_parents.keys():
			var p_ctrl: Control = p_var as Control
			if p_ctrl != null and int(tray_parents[p_var]) >= 3:
				if p_ctrl.global_position.y > vp_h * 0.55:
					p_ctrl.visible = false
					_tray_hidden = true


func _collect_buttons(node: Node, out: Array[Button]) -> void:
	if node == self:
		return
	if node is Button:
		out.append(node as Button)
	for child: Node in node.get_children():
		_collect_buttons(child, out)


func _layout_existing_hud() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if _minimap != null and is_instance_valid(_minimap):
		if _minimap.get_parent() is Container:
			var grand: Node = _minimap.get_parent().get_parent()
			if grand != null:
				_minimap.reparent(grand)
		_minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var target_size: float = clampf(vp_size.y * 0.21, 132.0, 158.0)
		var raw_w: float = maxf(_minimap.size.x, 120.0)
		var s: float = 1.0
		if raw_w > target_size + 8.0 or raw_w < target_size - 24.0:
			s = target_size / raw_w
		_minimap.scale = Vector2(s, s)
		_minimap.position = Vector2(_safe_pad_l + 12.0, _safe_pad_t + 54.0)

	if _gym_hud != null and is_instance_valid(_gym_hud):
		for child: Node in _gym_hud.get_children():
			var c: Control = child as Control
			if c != null and c != _minimap:
				if c.global_position.y < 60.0 and c.size.x > vp_size.x * 0.5:
					c.offset_left = maxf(c.offset_left, _safe_pad_l + 8.0)
					c.offset_top = maxf(c.offset_top, _safe_pad_t + 6.0)
					c.offset_right = minf(c.offset_right, -(_safe_pad_r + 8.0))


func _get_safe_size() -> Vector2:
	if _touch_canvas != null and _touch_canvas.size.x > 10.0:
		return _touch_canvas.size
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(maxf(vp.x - _safe_pad_l - _safe_pad_r, 320.0), maxf(vp.y - _safe_pad_t - _safe_pad_b, 240.0))


func _get_rest_stick_center() -> Vector2:
	var s: Vector2 = _get_safe_size()
	return Vector2(STICK_REST_OFFSET.x, s.y + STICK_REST_OFFSET.y)


func _to_safe_pos(screen_pos: Vector2) -> Vector2:
	return screen_pos - Vector2(_safe_pad_l, _safe_pad_t)


func _get_btn_center(btn: Dictionary, safe_size: Vector2) -> Vector2:
	return safe_size + (btn["offset"] as Vector2)


func _input(event: InputEvent) -> void:
	var safe_size: Vector2 = _get_safe_size()
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pos: Vector2 = _to_safe_pos(te.position)
		if te.pressed:
			var hit_btn: String = _hit_test_button(local_pos, safe_size)
			if hit_btn != "":
				_btn_fingers[te.index] = hit_btn
				_fire_action(hit_btn)
				_touch_canvas.queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if _stick_finger == -1 and _is_in_stick_zone(local_pos, safe_size):
				_stick_finger = te.index
				_stick_origin = _clamp_stick_origin(local_pos, safe_size)
				_update_stick_drag(local_pos)
				_touch_canvas.queue_redraw()
				get_viewport().set_input_as_handled()
				return
		else:
			if _btn_fingers.has(te.index):
				_btn_fingers.erase(te.index)
				_touch_canvas.queue_redraw()
			if te.index == _stick_finger:
				_reset_stick()
				_touch_canvas.queue_redraw()
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if de.index == _stick_finger:
			var local_pos: Vector2 = _to_safe_pos(de.position)
			_update_stick_drag(local_pos)
			_touch_canvas.queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or OS.has_feature("ios") or OS.has_feature("android"):
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var local_pos: Vector2 = _to_safe_pos(mb.position)
			if mb.pressed:
				var hit_btn: String = _hit_test_button(local_pos, safe_size)
				if hit_btn != "":
					_fire_action(hit_btn)
					_touch_canvas.queue_redraw()
					get_viewport().set_input_as_handled()
					return
				var rest: Vector2 = _get_rest_stick_center()
				if local_pos.distance_to(rest) <= STICK_OUTER_RADIUS + 14.0:
					_mouse_stick_active = true
					_stick_origin = rest
					_update_stick_drag(local_pos)
					_touch_canvas.queue_redraw()
					get_viewport().set_input_as_handled()
			elif _mouse_stick_active:
				_mouse_stick_active = false
				_reset_stick()
				_touch_canvas.queue_redraw()
	elif event is InputEventMouseMotion and _mouse_stick_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_stick_drag(_to_safe_pos(mm.position))
		_touch_canvas.queue_redraw()


func _is_in_stick_zone(pos: Vector2, safe_size: Vector2) -> bool:
	return pos.x <= safe_size.x * 0.44 and pos.y >= safe_size.y * 0.36


func _clamp_stick_origin(pos: Vector2, safe_size: Vector2) -> Vector2:
	var min_x: float = STICK_OUTER_RADIUS + 18.0
	var max_x: float = safe_size.x * 0.38
	var min_y: float = safe_size.y * 0.44
	var max_y: float = safe_size.y - STICK_OUTER_RADIUS - 18.0
	return Vector2(clampf(pos.x, min_x, maxf(min_x, max_x)), clampf(pos.y, min_y, maxf(min_y, max_y)))


func _update_stick_drag(pos: Vector2) -> void:
	var delta_vec: Vector2 = pos - _stick_origin
	var dist: float = delta_vec.length()
	if dist > STICK_OUTER_RADIUS:
		delta_vec = delta_vec.normalized() * STICK_OUTER_RADIUS
		dist = STICK_OUTER_RADIUS
	_stick_knob_pos = _stick_origin + delta_vec
	var norm_mag: float = dist / STICK_OUTER_RADIUS
	if norm_mag <= STICK_DEADZONE:
		_stick_vec = Vector2.ZERO
	else:
		var scaled: float = (norm_mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		_stick_vec = delta_vec.normalized() * clampf(scaled, 0.0, 1.0)


func _reset_stick() -> void:
	_stick_finger = -1
	_stick_vec = Vector2.ZERO
	_stick_origin = _get_rest_stick_center()
	_stick_knob_pos = _stick_origin


func _hit_test_button(pos: Vector2, safe_size: Vector2) -> String:
	for b: Dictionary in _btn_defs:
		var center: Vector2 = _get_btn_center(b, safe_size)
		var r: float = float(b["radius"]) + 8.0
		if pos.distance_to(center) <= r:
			return str(b["id"])
	return ""


func _fire_action(btn_id: String) -> void:
	_btn_flash[btn_id] = 1.0
	var linked: Button = _linked_buttons.get(btn_id, null) as Button
	if linked != null and is_instance_valid(linked):
		if not linked.disabled:
			linked.pressed.emit()
		return
	for b: Dictionary in _btn_defs:
		if str(b["id"]) == btn_id:
			var key_code: Key = b["key"] as Key
			_send_key_tap(key_code)
			return


func _send_key_tap(key_code: Key) -> void:
	var ev_down: InputEventKey = InputEventKey.new()
	ev_down.keycode = key_code
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	get_tree().create_timer(0.05).timeout.connect(func() -> void:
		var ev_up: InputEventKey = InputEventKey.new()
		ev_up.keycode = key_code
		ev_up.pressed = false
		Input.parse_input_event(ev_up)
	)


func _process(delta: float) -> void:
	var redraw_needed: bool = false
	for k: String in _btn_flash.keys():
		var v: float = float(_btn_flash[k])
		if v > 0.0:
			_btn_flash[k] = maxf(0.0, v - delta * 4.5)
			redraw_needed = true
	if redraw_needed and _touch_canvas != null:
		_touch_canvas.queue_redraw()


func _physics_process(delta: float) -> void:
	if _stick_vec.length() <= STICK_DEADZONE:
		return
	if _hero == null or not is_instance_valid(_hero):
		_hero = _find_by_script_suffix(get_tree().root, "hero_controller.gd") as Node3D
		if _hero == null:
			return
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()

	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
	var cam_right: Vector3 = Vector3(1.0, 0.0, 0.0)
	if _camera != null:
		var b: Basis = _camera.global_transform.basis
		var f: Vector3 = Vector3(-b.z.x, 0.0, -b.z.z)
		var r: Vector3 = Vector3(b.x.x, 0.0, b.x.z)
		if f.length_squared() > 0.0001:
			cam_fwd = f.normalized()
		if r.length_squared() > 0.0001:
			cam_right = r.normalized()

	var move_dir: Vector3 = cam_right * _stick_vec.x + cam_fwd * (-_stick_vec.y)
	if move_dir.length_squared() < 0.0001:
		return

	var spd: float = FALLBACK_MOVE_SPEED
	if "move_speed" in _hero:
		spd = maxf(float(_hero.get("move_speed")), 14.0)
	elif "speed" in _hero:
		spd = maxf(float(_hero.get("speed")), 14.0)

	var motion: Vector3 = move_dir * spd * delta
	if _hero is CharacterBody3D:
		var cb: CharacterBody3D = _hero as CharacterBody3D
		cb.move_and_collide(motion)
	else:
		_hero.global_position += motion

	var target_yaw: float = atan2(move_dir.x, move_dir.z)
	_hero.rotation.y = lerp_angle(_hero.rotation.y, target_yaw, clampf(delta * 18.0, 0.0, 1.0))


func draw_controls(canvas: Control) -> void:
	var safe_size: Vector2 = _get_safe_size()
	var fnt: Font = canvas.get_theme_default_font()
	if fnt == null:
		fnt = ThemeDB.fallback_font

	# Left virtual thumbstick
	var origin: Vector2 = _stick_origin if (_stick_finger != -1 or _mouse_stick_active) else _get_rest_stick_center()
	var knob: Vector2 = _stick_knob_pos if (_stick_finger != -1 or _mouse_stick_active) else origin
	var stick_active: bool = (_stick_finger != -1 or _mouse_stick_active)
	var ring_col: Color = Color(0.28, 0.90, 0.98, 0.72) if stick_active else Color(0.24, 0.72, 0.84, 0.36)
	var fill_col: Color = Color(0.05, 0.08, 0.14, 0.48) if stick_active else Color(0.05, 0.08, 0.14, 0.28)
	canvas.draw_circle(origin, STICK_OUTER_RADIUS, fill_col)
	canvas.draw_arc(origin, STICK_OUTER_RADIUS, 0.0, TAU, 48, ring_col, 2.5, true)
	canvas.draw_arc(origin, STICK_OUTER_RADIUS * 0.42, 0.0, TAU, 28, Color(0.28, 0.90, 0.98, 0.18), 1.2, true)
	if stick_active:
		canvas.draw_line(origin, knob, Color(0.35, 0.94, 1.0, 0.45), 2.0, true)
	var knob_col: Color = Color(0.34, 0.95, 1.0, 0.88) if stick_active else Color(0.30, 0.78, 0.88, 0.50)
	canvas.draw_circle(knob, STICK_KNOB_RADIUS, Color(0.08, 0.14, 0.22, 0.85))
	canvas.draw_arc(knob, STICK_KNOB_RADIUS, 0.0, TAU, 32, knob_col, 3.0, true)
	canvas.draw_circle(knob, 7.0, knob_col)

	# Right thumb arc buttons
	for b: Dictionary in _btn_defs:
		var bid: String = str(b["id"])
		var center: Vector2 = _get_btn_center(b, safe_size)
		var r: float = float(b["radius"])
		var base_col: Color = b["color"] as Color
		var flash: float = float(_btn_flash.get(bid, 0.0))
		var pressed_now: bool = _btn_fingers.values().has(bid)
		var boost: float = 1.0 if pressed_now else flash
		var draw_r: float = r * (0.94 if pressed_now else 1.0)
		var bg: Color = Color(0.05, 0.08, 0.14, 0.62).lerp(Color(base_col.r * 0.35, base_col.g * 0.35, base_col.b * 0.35, 0.82), boost)
		var rim: Color = Color(base_col.r, base_col.g, base_col.b, 0.65 + 0.35 * boost)
		canvas.draw_circle(center, draw_r, bg)
		canvas.draw_arc(center, draw_r, 0.0, TAU, 40, rim, 2.6 + boost * 1.4, true)
		var lbl: String = str(b["label"])
		var sub: String = str(b["sub"])
		var main_sz: int = 16 if r >= 40.0 else 13
		canvas.draw_string(fnt, center + Vector2(-r, 2.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, main_sz, Color(0.95, 0.98, 1.0, 0.95))
		canvas.draw_string(fnt, center + Vector2(-r, 17.0), sub, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 10, Color(base_col.r, base_col.g, base_col.b, 0.85))


class _TouchDrawSurface extends Control:
	var owner_hud: MobileTouchHud = null

	func _draw() -> void:
		if owner_hud != null:
			owner_hud.draw_controls(self)
'@
$null = Backup-AndWrite -RelPath "scripts\mobile_touch_hud.gd" -Content $mobileHudCode

# 3. Surgically patch scripts/main.gd
$mainGdRel = "scripts\main.gd"
$mainGdFull = Join-Path $root $mainGdRel
if (-not (Test-Path $mainGdFull)) {
    throw "Missing scripts/main.gd"
}
$mainRaw = [System.IO.File]::ReadAllText($mainGdFull, $utf8NoBom)
$mainLines = [System.Collections.Generic.List[string]]::new()
foreach ($l in ($mainRaw -split "`r?`n")) {
    $mainLines.Add($l)
}

# Detect indentation (tab vs 4 spaces)
$indentUnit = "`t"
foreach ($l in $mainLines) {
    if ($l -match '^(\s+)\S') {
        if ($Matches[1].StartsWith(" ")) {
            $indentUnit = "    "
        } else {
            $indentUnit = "`t"
        }
        break
    }
}

$patchedGuard = $false
if ($mainRaw -notmatch "MOBILE_TOUCH_GUARD") {
    for ($i = 0; $i -lt $mainLines.Count; $i++) {
        if ($mainLines[$i] -match '^func (_unhandled_input|_input)\(\s*([A-Za-z_][A-Za-z0-9_]*)') {
            $evParam = $Matches[2]
            $guardLines = @(
                "${indentUnit}# MOBILE_TOUCH_GUARD",
                "${indentUnit}if $evParam is InputEventMouseButton and $evParam.button_index == MOUSE_BUTTON_LEFT:",
                "${indentUnit}${indentUnit}if $evParam.device == InputEvent.DEVICE_ID_EMULATION or OS.has_feature(""ios"") or OS.has_feature(""android""):",
                "${indentUnit}${indentUnit}${indentUnit}return"
            )
            for ($g = $guardLines.Count - 1; $g -ge 0; $g--) {
                $mainLines.Insert($i + 1, $guardLines[$g])
            }
            $patchedGuard = $true
            $i += $guardLines.Count
        }
    }
}

$patchedSetup = $false
if ($mainRaw -notmatch "_setup_mobile_touch_hud") {
    for ($i = 0; $i -lt $mainLines.Count; $i++) {
        if ($mainLines[$i] -match '^func _ready\(') {
            $mainLines.Insert($i + 1, "${indentUnit}call_deferred(""_setup_mobile_touch_hud"")")
            $patchedSetup = $true
            break
        }
    }
    $mainLines.Add("")
    $mainLines.Add("func _setup_mobile_touch_hud() -> void:")
    $mainLines.Add("${indentUnit}if get_node_or_null(""MobileTouchHud"") != null:")
    $mainLines.Add("${indentUnit}${indentUnit}return")
    $mainLines.Add("${indentUnit}var touch_hud: MobileTouchHud = MobileTouchHud.new()")
    $mainLines.Add("${indentUnit}touch_hud.name = ""MobileTouchHud""")
    $mainLines.Add("${indentUnit}add_child(touch_hud)")
}

$mainOut = ($mainLines -join "`n")
$null = Backup-AndWrite -RelPath $mainGdRel -Content $mainOut

# 4. Update CODE_MAP.md
$codeMapPath = Join-Path $root "CODE_MAP.md"
$codeMapNote = @"
# CODE_MAP - Trial of Science (v3.0)

- res://main.tscn -> Single Node3D main scene
- res://scripts/main.gd -> Bootstrap, Compatibility glow, lights, camera, input + MobileTouchHud mount + touch MOUSE_BUTTON_LEFT guard
- res://scripts/mobile_touch_hud.gd -> Mobile-first multi-touch left thumbstick, right thumb-arc skill cluster (>=64px), iPhone safe-area padding, top-left Minimap layout
- res://scripts/arena_builder.gd -> Procedural slate/shadow textures, MultiMesh stars/asteroids, Diamond 3-lane arena, towers, reactors, covalent core
- res://scripts/hero_controller.gd -> WASD + RMB + mobile analog move, HP/Energy, EXP/Gold, radioactive aura
- res://scripts/combat_gym.gd -> 1v1 bot, mid electrons (18 max cap), T1->T10 evolution, Fallout Cloud isolation, Net Diff
- res://scripts/gym_hud.gd -> Top HUD bar (Alpha | Net Diff | Omega | Timer | Tier | Cycle | FPS | Mute), Reaction Toast
- res://scripts/minimap_hud.gd -> Interactive vector Diamond minimap (top-left mobile placement)
- res://scripts/data_loader.gd -> JSON catalog loader + catalytic reaction matcher
- res://scripts/sfx_manager.gd -> Procedural PCM16 AudioStreamWAV + Master limiter + Geiger cue
- res://scripts/game_constants.gd -> Arena dimensions, palette, balance helpers
- res://data/*.json -> en.json, balance_config.json, periodic_table.json, events_catalog.json
"@
$null = Backup-AndWrite -RelPath "CODE_MAP.md" -Content $codeMapNote

# 5. Verification & Hygiene Audit
Write-Host ""
Write-Host "=== VERIFICATION SUMMARY ===" -ForegroundColor Cyan
$checkFiles = @("project.godot", "main.tscn", "scripts\mobile_touch_hud.gd", "scripts\main.gd", "CODE_MAP.md")
foreach ($cf in $checkFiles) {
    $fp = Join-Path $root $cf
    if (Test-Path $fp) {
        $lc = ([System.IO.File]::ReadAllLines($fp)).Length
        Write-Host ("[OK] {0} ({1} lines)" -f $cf, $lc) -ForegroundColor Green
    } else {
        Write-Host ("[MISSING] {0}" -f $cf) -ForegroundColor Red
    }
}
Write-Host ("main.gd guard inserted: {0} | hook inserted: {1}" -f $patchedGuard, $patchedSetup) -ForegroundColor Yellow

$badFiles = Get-ChildItem -Path $root -Recurse -File | Where-Object {
    $_.FullName -notmatch "\\backups\\" -and $_.FullName -notmatch "\\.godot\\" -and (
        $_.Name -match '\.(md|ps1|gd|json|tscn)\.txt$' -or
        ($_.Extension -eq ".tscn" -and $_.FullName -ne $mainTscnPath)
    )
}
if ($badFiles.Count -gt 0) {
    Write-Host "[WARNING] Suspicious files detected:" -ForegroundColor Red
    $badFiles | ForEach-Object { Write-Host ("  -> " + $_.FullName) -ForegroundColor Red }
} else {
    Write-Host "[OK] Zero .txt double extensions and zero duplicate .tscn files." -ForegroundColor Green
}
Write-Host ("Backups saved to: {0}" -f $backupRoot) -ForegroundColor Gray
# === END_OF_SCRIPT_CHECK ===