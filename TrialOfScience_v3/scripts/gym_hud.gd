class_name GymHUD
extends CanvasLayer
## Anti-slop minimal MOBA combat HUD: Net Diff top bar, Mute/Volume chip,
## Reaction Toast, and clickable Element/Skill action bar.

signal skill_pressed(kind: String)
signal switch_pressed()
signal mute_pressed()
signal volume_changed(val: float)

var _lbl_top: Label
var _lbl_fps: Label
var _btn_mute: Button
var _lbl_toast: Label
var _toast_timer: float = 0.0
var _lbl_el: Label
var _lbl_stats: Label
var _hp_bar: ProgressBar
var _en_bar: ProgressBar
var _skill_btns: Dictionary = {}


func setup(is_rtl: bool) -> void:
    var root: Control = Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.layout_direction = Control.LAYOUT_DIRECTION_RTL if is_rtl else Control.LAYOUT_DIRECTION_LTR
    add_child(root)

    # Top-center score / Net Diff / Cycle / Electron Tier pill
    var top_bar: PanelContainer = PanelContainer.new()
    top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
    top_bar.offset_left = -225; top_bar.offset_right = 225; top_bar.offset_top = 10
    top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top_bar.add_theme_stylebox_override("panel", _panel_style())
    _lbl_top = _lbl("A 0  |  NET 0  |  O 0  |  00:00  |  T1  |  Nebula", 13, Color(0.92, 0.96, 1.0))
    _lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top_bar.add_child(_lbl_top)
    root.add_child(top_bar)

    # Reaction Toast (hidden unless reaction fires)
    _lbl_toast = _lbl("", 18, Color(1.0, 0.88, 0.36))
    _lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
    _lbl_toast.offset_left = -220; _lbl_toast.offset_right = 220; _lbl_toast.offset_top = 54
    _lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _lbl_toast.visible = false
    root.add_child(_lbl_toast)

    # Top-right FPS + Mute + Volume slider
    var tr: PanelContainer = PanelContainer.new()
    tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    tr.offset_left = -210; tr.offset_right = -12; tr.offset_top = 10
    tr.add_theme_stylebox_override("panel", _panel_style())
    var tr_row: HBoxContainer = HBoxContainer.new()
    tr_row.add_theme_constant_override("separation", 8)
    _lbl_fps = _lbl("60 FPS", 12, Color(0.18, 0.85, 0.62))
    _btn_mute = Button.new()
    _btn_mute.text = "SFX"
    _btn_mute.focus_mode = Control.FOCUS_NONE
    _btn_mute.pressed.connect(func() -> void: mute_pressed.emit())
    var vol: HSlider = HSlider.new()
    vol.min_value = 0.0; vol.max_value = 1.0; vol.step = 0.05; vol.value = 0.65
    vol.custom_minimum_size = Vector2(72.0, 18.0)
    vol.focus_mode = Control.FOCUS_NONE
    vol.value_changed.connect(func(v: float) -> void: volume_changed.emit(v))
    tr_row.add_child(_lbl_fps)
    tr_row.add_child(_btn_mute)
    tr_row.add_child(vol)
    tr.add_child(tr_row)
    root.add_child(tr)

    # Bottom-center MOBA Action Tray
    var tray: PanelContainer = PanelContainer.new()
    tray.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    tray.offset_left = -245; tray.offset_right = 245; tray.offset_top = -104; tray.offset_bottom = -12
    tray.add_theme_stylebox_override("panel", _panel_style())
    var tv: VBoxContainer = VBoxContainer.new()
    tv.add_theme_constant_override("separation", 5)

    var info_r: HBoxContainer = HBoxContainer.new()
    info_r.add_theme_constant_override("separation", 12)
    _lbl_el = _lbl("[1] H - Hydrogen", 12, Color(0.32, 0.90, 0.98))
    _lbl_stats = _lbl("EXP 0  |  Gold 0", 11, Color(0.86, 0.72, 0.36))
    info_r.add_child(_lbl_el)
    info_r.add_child(_lbl_stats)
    tv.add_child(info_r)

    var btn_r: HBoxContainer = HBoxContainer.new()
    btn_r.add_theme_constant_override("separation", 6)
    for cfg: Array in [["basic", "LMB"], ["s1", "E: S1"], ["s2", "R: S2"], ["ult", "F: ULT"]]:
        var b: Button = Button.new()
        var kind: String = str(cfg[0])
        b.text = str(cfg[1])
        b.custom_minimum_size = Vector2(88.0, 28.0)
        b.focus_mode = Control.FOCUS_NONE
        b.pressed.connect(func() -> void: skill_pressed.emit(kind))
        _skill_btns[kind] = b
        btn_r.add_child(b)
    var sw: Button = Button.new()
    sw.text = "TAB: EL"
    sw.custom_minimum_size = Vector2(82.0, 28.0)
    sw.focus_mode = Control.FOCUS_NONE
    sw.pressed.connect(func() -> void: switch_pressed.emit())
    btn_r.add_child(sw)
    tv.add_child(btn_r)

    _hp_bar = _bar(Color(0.18, 0.80, 0.56))
    _en_bar = _bar(Color(0.16, 0.72, 0.94))
    tv.add_child(_hp_bar)
    tv.add_child(_en_bar)
    tray.add_child(tv)
    root.add_child(tray)


func show_toast(text_val: String, col: Color) -> void:
    _lbl_toast.text = text_val
    _lbl_toast.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.25))
    _lbl_toast.visible = true
    _toast_timer = 1.45


func set_mute_visual(muted: bool) -> void:
    _btn_mute.text = "MUTE" if muted else "SFX"


func tick(delta: float, top_txt: String, fps: int, hero: Node3D, el: Dictionary, cds: Dictionary) -> void:
    _lbl_top.text = top_txt
    _lbl_fps.text = "%d FPS" % fps
    var rad_tag: String = " [RAD]" if bool(el.get("rad", false)) else ""
    _lbl_el.text = "[%d] %s %s%s" % [int(el.get("z", 1)), str(el.get("sym", "H")), str(el.get("en", "")), rad_tag]
    _lbl_stats.text = "EXP %d | Gold %d | T-Key Evolve | V Map | Y Lock" % [hero.exp_pts, hero.gold]
    _hp_bar.max_value = hero.max_hp; _hp_bar.value = hero.hp
    _en_bar.max_value = hero.max_energy; _en_bar.value = hero.energy

    for cfg: Array in [["basic", "LMB"], ["s1", "E: S1"], ["s2", "R: S2"], ["ult", "F: ULT"]]:
        var k: String = str(cfg[0])
        var cd: float = float(cds.get(k, 0.0))
        var b: Button = _skill_btns[k] as Button
        b.text = ("%s %.1f" % [cfg[1], cd]) if cd > 0.05 else str(cfg[1])

    if _toast_timer > 0.0:
        _toast_timer -= delta
        if _toast_timer <= 0.0:
            _lbl_toast.visible = false


func _bar(col: Color) -> ProgressBar:
    var p: ProgressBar = ProgressBar.new()
    p.custom_minimum_size = Vector2(460.0, 9.0)
    p.show_percentage = false
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var fill: StyleBoxFlat = StyleBoxFlat.new()
    fill.bg_color = col
    fill.set_corner_radius_all(3)
    var bg: StyleBoxFlat = StyleBoxFlat.new()
    bg.bg_color = Color(0.08, 0.11, 0.17, 0.9)
    bg.set_corner_radius_all(3)
    p.add_theme_stylebox_override("fill", fill)
    p.add_theme_stylebox_override("background", bg)
    return p


func _panel_style() -> StyleBoxFlat:
    var s: StyleBoxFlat = StyleBoxFlat.new()
    s.bg_color = Color(0.045, 0.068, 0.118, 0.86)
    s.border_color = Color(0.38, 0.48, 0.62, 0.46)
    s.set_border_width_all(1)
    s.set_corner_radius_all(7)
    s.content_margin_left = 10; s.content_margin_right = 10
    s.content_margin_top = 6; s.content_margin_bottom = 6
    return s


func _lbl(txt: String, sz: int, col: Color) -> Label:
    var l: Label = Label.new()
    l.text = txt
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", col)
    return l
