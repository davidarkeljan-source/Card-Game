class_name BossDebugOverlay
extends Control

signal layout_copied(payload: String)

const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const FONT_SIZE: int = 18
const QUAD_LABELS: Array[String] = ["TL", "TR", "BR", "BL"]
const QUAD_FIELDS: Array[String] = ["table_quad_tl", "table_quad_tr", "table_quad_br", "table_quad_bl"]
const HIT_RECT_COLORS: Array[Color] = [
	Color(0.18, 0.92, 0.45), Color(1.0, 0.72, 0.16),
	Color(0.28, 0.78, 1.0), Color(1.0, 0.34, 0.62), Color(0.76, 0.48, 1.0)
]
const KEY_COPY_COORDS: String = "UI_BOSS_DEBUG_COPY_COORDS"
const KEY_COPIED: String = "UI_BOSS_DEBUG_COPIED"
const KEY_COPIED_MORPH: String = "UI_BOSS_DEBUG_COPIED_MORPH"
const KEY_NO_CLIPBOARD: String = "UI_BOSS_DEBUG_NO_CLIPBOARD"

var debug_enabled: bool = false
var _prop_runtime: Dictionary = {}
var _quad_points: Array[Vector2] = []
var _table_morph: float = 1.0
var _boss_id: String = ""
var _last_rects: Dictionary = {}
var _last_mouse_pos: Vector2 = Vector2(-1.0, -1.0)
var _controls_layer: CanvasLayer = null
var _copy_btn: Button = null
var _status_label: Label = null
var _feedback_timer: Timer = null

func _ready() -> void:
	name = "BossDebugOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_controls_layer()
	draw.connect(_on_draw_overlay)
	visible = debug_enabled
	set_process(debug_enabled)
	_sync_visibility()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_visibility()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and _copy_btn != null:
		_copy_btn.text = tr(KEY_COPY_COORDS)

func setup(p_prop_runtime: Dictionary) -> void:
	_prop_runtime = p_prop_runtime
	refresh()

func set_context(p_boss_id: String, p_table_morph: float) -> void:
	_boss_id = p_boss_id
	_table_morph = clampf(p_table_morph, 0.0, 1.0)

func set_quad_points(p_points: Array[Vector2], p_table_morph: float) -> void:
	_quad_points = p_points.duplicate()
	_table_morph = clampf(p_table_morph, 0.0, 1.0)
	if debug_enabled:
		queue_redraw()

func set_enabled(enabled: bool) -> void:
	debug_enabled = enabled
	visible = enabled
	set_process(enabled)
	if not enabled:
		if _feedback_timer != null:
			_feedback_timer.stop()
		if _status_label != null:
			_status_label.visible = false
	refresh()

func refresh() -> void:
	_last_rects.clear()
	visible = debug_enabled
	_sync_visibility()
	if debug_enabled:
		_sync_hit_rects()
		queue_redraw()

func _process(_delta: float) -> void:
	_sync_visibility()
	if not debug_enabled or not is_visible_in_tree():
		return
	_sync_hit_rects()
	var mpos: Vector2 = get_local_mouse_position()
	if not mpos.is_equal_approx(_last_mouse_pos):
		_last_mouse_pos = mpos
		queue_redraw()

func _build_controls_layer() -> void:
	_controls_layer = CanvasLayer.new()
	_controls_layer.name = "BossDebugControlsLayer"
	_controls_layer.layer = 25
	_controls_layer.visible = false
	add_child(_controls_layer)
	var panel := PanelContainer.new()
	panel.name = "BossDebugToolbar"
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -20.0
	panel.offset_right = -20.0
	panel.offset_top = 98.0
	panel.offset_bottom = 98.0
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.86)
	style.border_color = Color(0.20, 0.90, 1.0, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	_controls_layer.add_child(panel)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(hbox)
	_status_label = Label.new()
	_status_label.visible = false
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_status_label)
	_copy_btn = Button.new()
	_copy_btn.name = "CopyCoordsButton"
	_copy_btn.text = tr(KEY_COPY_COORDS)
	_copy_btn.custom_minimum_size = Vector2(240.0, 44.0)
	_copy_btn.focus_mode = Control.FOCUS_NONE
	_copy_btn.add_theme_font_size_override("font_size", 15)
	_copy_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_copy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_copy_btn.pressed.connect(_on_copy_button_pressed)
	hbox.add_child(_copy_btn)
	_feedback_timer = Timer.new()
	_feedback_timer.one_shot = true
	_feedback_timer.wait_time = 2.8
	_feedback_timer.timeout.connect(func() -> void: _status_label.visible = false)
	add_child(_feedback_timer)

func _sync_visibility() -> void:
	if _controls_layer != null:
		_controls_layer.visible = debug_enabled and is_visible_in_tree()

func _on_copy_button_pressed() -> void:
	var payload: String = build_clipboard_payload()
	var prop_count: int = _get_interactive_prop_keys().size()
	var has_clip: bool = DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)
	if has_clip:
		DisplayServer.clipboard_set(payload)
	print(payload)
	layout_copied.emit(payload)
	if not has_clip:
		_show_status(tr(KEY_NO_CLIPBOARD), Color(1.0, 0.72, 0.25))
	elif _table_morph < 0.999:
		var morph_fmt: String = tr(KEY_COPIED_MORPH)
		var morph_msg: String = morph_fmt % [prop_count, _table_morph] if morph_fmt != KEY_COPIED_MORPH and morph_fmt.count("%") == 2 else KEY_COPIED_MORPH
		_show_status(morph_msg, Color(1.0, 0.84, 0.35))
	else:
		var ok_fmt: String = tr(KEY_COPIED)
		var ok_msg: String = ok_fmt % prop_count if ok_fmt != KEY_COPIED and ok_fmt.count("%") == 1 else KEY_COPIED
		_show_status(ok_msg, Color(0.42, 0.96, 0.58))

func _show_status(msg: String, color: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = msg
	_status_label.modulate = color
	_status_label.visible = true
	if _feedback_timer != null:
		_feedback_timer.start()

func build_clipboard_payload() -> String:
	var id_part: String = _boss_id if _boss_id != "" else "unknown"
	var suffix: String = " (not fully open)" if _table_morph < 0.999 else ""
	var lines: Array[String] = ["; boss=%s table_morph=%.2f%s" % [id_part, _table_morph, suffix]]
	if _quad_points.size() == 4:
		for i in range(4):
			lines.append("%s = Vector2(%.3f, %.3f)" % [QUAD_FIELDS[i], _quad_points[i].x, _quad_points[i].y])
	for prop_key in _get_interactive_prop_keys():
		var cfg: ScenePropConfig = (_prop_runtime[prop_key] as Dictionary).get("config", null) as ScenePropConfig
		var r: Rect2 = cfg.hit_rect
		lines.append("\n; prop=%s\nhit_rect = Rect2(%d, %d, %d, %d)" % [cfg.id, roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	return "\n".join(lines)

func _get_interactive_prop_keys() -> Array[String]:
	var out: Array[String] = []
	for k in _prop_runtime.keys():
		var cfg: ScenePropConfig = (_prop_runtime[k] as Dictionary).get("config", null) as ScenePropConfig
		if cfg != null and cfg.is_interactive:
			out.append(str(k))
	return out

func _sync_hit_rects() -> void:
	var changed: bool = false
	var keys: Array[String] = _get_interactive_prop_keys()
	for prop_key in keys:
		var data: Dictionary = _prop_runtime[prop_key]
		var cfg: ScenePropConfig = data.get("config", null) as ScenePropConfig
		var hit_btn: Control = data.get("hit_btn", null) as Control
		if hit_btn != null and (not hit_btn.position.is_equal_approx(cfg.hit_rect.position) or not hit_btn.size.is_equal_approx(cfg.hit_rect.size)):
			hit_btn.position = cfg.hit_rect.position
			hit_btn.size = cfg.hit_rect.size
			changed = true
		if not _last_rects.has(prop_key) or (_last_rects[prop_key] as Rect2) != cfg.hit_rect:
			_last_rects[prop_key] = cfg.hit_rect
			changed = true
	if _last_rects.size() != keys.size():
		_last_rects.clear()
		for prop_key in keys:
			_last_rects[prop_key] = ((_prop_runtime[prop_key] as Dictionary).get("config", null) as ScenePropConfig).hit_rect
		changed = true
	if changed:
		queue_redraw()

func _draw_badge(font: Font, pos: Vector2, text: String, color: Color) -> void:
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE)
	draw_rect(Rect2(pos - Vector2(4.0, 2.0), sz + Vector2(8.0, 6.0)), Color(0.0, 0.0, 0.0, 0.80), true)
	draw_string(font, Vector2(pos.x, pos.y + FONT_SIZE - 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)

func _on_draw_overlay() -> void:
	if not debug_enabled:
		return
	var font: Font = ThemeDB.fallback_font
	if _quad_points.size() == 4:
		var q_col := Color(0.20, 0.90, 1.0, 0.95)
		for i in range(4):
			var a: Vector2 = _quad_points[i] * BASE_SIZE
			draw_line(a, _quad_points[(i + 1) % 4] * BASE_SIZE, q_col, 3.0)
			draw_circle(a, 7.0, q_col)
			if font != null:
				draw_string(font, a + Vector2(10.0, -10.0 if i < 2 else -18.0), "%s (%.3f, %.3f)" % [QUAD_LABELS[i], _quad_points[i].x, _quad_points[i].y], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, q_col)
	var idx: int = 0
	for prop_key in _get_interactive_prop_keys():
		var cfg: ScenePropConfig = (_prop_runtime[prop_key] as Dictionary).get("config", null) as ScenePropConfig
		var col: Color = HIT_RECT_COLORS[idx % HIT_RECT_COLORS.size()]
		idx += 1
		var r: Rect2 = cfg.hit_rect
		draw_rect(r, Color(col.r, col.g, col.b, 0.20), true)
		draw_rect(r, col, false, 3.0)
		var c: Vector2 = r.get_center()
		draw_line(c + Vector2(-10.0, 0.0), c + Vector2(10.0, 0.0), col, 2.0)
		draw_line(c + Vector2(0.0, -10.0), c + Vector2(0.0, 10.0), col, 2.0)
		if font != null:
			var lbl: String = "%s (%d, %d, %dx%d)" % [cfg.id, roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]
			_draw_badge(font, Vector2(r.position.x, maxf(4.0, r.position.y - font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).y - 8.0)), lbl, col)
	if font != null:
		var mpos: Vector2 = get_local_mouse_position()
		if Rect2(Vector2.ZERO, BASE_SIZE).has_point(mpos):
			var c_txt: String = "x=%d y=%d" % [roundi(mpos.x), roundi(mpos.y)]
			var c_sz: Vector2 = font.get_string_size(c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE)
			var p: Vector2 = mpos + Vector2(16.0, 20.0)
			p.x = mpos.x - c_sz.x - 16.0 if p.x + c_sz.x + 12.0 > BASE_SIZE.x else p.x
			p.y = mpos.y - c_sz.y - 12.0 if p.y + c_sz.y + 10.0 > BASE_SIZE.y else p.y
			_draw_badge(font, p, c_txt, Color.WHITE)
