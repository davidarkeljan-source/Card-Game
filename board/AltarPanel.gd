class_name AltarPanel
extends PanelContainer

signal activate_requested

const ENV_ART_DIR: String = "res://assets/environments/"
const ENV_ART_EXTENSIONS: Array[String] = ["png", "webp", "jpg"]
const SQUARE_SIZE: float = 190.0
const MARGIN: float = 16.0

static var _env_art_cache: Dictionary = {}

var _ui_built: bool = false
var _can_activate: bool = false
var _style: StyleBoxFlat
var _bg_rect: ColorRect
var _image: TextureRect
var _fill_rect: ColorRect
var _name_panel: PanelContainer
var _name_label: Label
var _charge_panel: PanelContainer
var _charge_label: Label


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = MARGIN
	offset_bottom = -MARGIN
	offset_right = MARGIN + SQUARE_SIZE
	offset_top = -(MARGIN + SQUARE_SIZE)
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not gui_input.is_connected(_on_gui_input):
		gui_input.connect(_on_gui_input)

	_style = _make_box(Color(0.18, 0.16, 0.24, 0.96), Color(0.48, 0.44, 0.52, 1.0), 3, 12)
	add_theme_stylebox_override("panel", _style)

	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.22, 0.20, 0.28, 1.0)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bg_rect)

	_image = TextureRect.new()
	_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.visible = false
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_image)

	_fill_rect = ColorRect.new()
	_fill_rect.anchor_left = 0.0
	_fill_rect.anchor_right = 1.0
	_fill_rect.anchor_top = 1.0
	_fill_rect.anchor_bottom = 1.0
	_fill_rect.color = Color(0.45, 0.65, 0.96, 0.26)
	_fill_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fill_rect)

	var name_style: StyleBoxFlat = _make_box(Color(0.06, 0.06, 0.10, 0.78), Color.TRANSPARENT, 0, 6)
	name_style.content_margin_left = 4
	name_style.content_margin_right = 4
	name_style.content_margin_top = 3
	name_style.content_margin_bottom = 3
	_name_panel = _make_overlay_panel(Control.PRESET_TOP_WIDE, 8.0, 8.0, -8.0, 54.0, name_style)
	layer.add_child(_name_panel)

	_name_label = _make_centered_label(14, Color(0.98, 0.95, 0.88, 1.0))
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_panel.add_child(_name_label)

	var charge_style: StyleBoxFlat = _make_box(Color(0.06, 0.08, 0.10, 0.82), Color.TRANSPARENT, 0, 8)
	charge_style.content_margin_left = 6
	charge_style.content_margin_right = 6
	_charge_panel = _make_overlay_panel(Control.PRESET_BOTTOM_WIDE, 14.0, -46.0, -14.0, -8.0, charge_style)
	layer.add_child(_charge_panel)

	_charge_label = _make_centered_label(20, Color(1.0, 1.0, 1.0, 1.0))
	_charge_panel.add_child(_charge_label)


func refresh(st: BattleState) -> void:
	if not _ui_built:
		_build_ui()
	if st == null or st.player_prepared_env == null:
		_can_activate = false
		visible = false
		return

	var prep: ZoneEffect = st.player_prepared_env
	visible = true
	var is_active: bool = st.has_player_active_env()
	var is_ready: bool = prep.is_ready_to_activate()
	_can_activate = is_ready and not st.game_over and st.is_player_turn
	var tex: Texture2D = resolve_env_texture(prep.id, is_active)

	_image.texture = tex
	_image.visible = tex != null
	_bg_rect.visible = tex == null
	if tex == null:
		_bg_rect.color = Color(0.16, 0.44, 0.34, 1.0) if is_active else (Color(0.56, 0.40, 0.14, 1.0) if is_ready else Color(0.22, 0.20, 0.28, 1.0))

	var env_name: String = tr(prep.name_key) if prep.name_key != "" else prep.id
	_name_panel.visible = not is_active
	_name_label.text = env_name
	_charge_panel.visible = true
	_charge_label.text = "%d/%d" % [prep.current_progress, prep.target_count]

	var ratio: float = clampf(float(prep.current_progress) / float(maxi(1, prep.target_count)), 0.0, 1.0)
	_fill_rect.anchor_top = 1.0 - ratio
	_fill_rect.color = Color(0.24, 0.84, 0.56, 0.24) if is_active else (Color(1.0, 0.82, 0.24, 0.34) if is_ready else Color(0.45, 0.65, 0.96, 0.26))

	_style.border_color = Color(1.0, 0.82, 0.22, 1.0) if is_ready else (Color(0.26, 0.88, 0.56, 1.0) if is_active else Color(0.48, 0.44, 0.52, 1.0))
	_style.set_border_width_all(4 if (is_ready or is_active) else 3)

	if st.game_over or not st.is_player_turn:
		modulate = Color(0.62, 0.62, 0.68, 0.90)
	elif is_ready or is_active:
		modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		modulate = Color(0.84, 0.84, 0.90, 0.95)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _can_activate else Control.CURSOR_ARROW

	var tip_lines: Array[String] = [tr("UI_ALTAR_CARD") % env_name, _format_charge_tip(prep)]
	if not st.can_accumulate_env_progress() and not is_ready:
		tip_lines.append(tr("UI_ALTAR_WAITING"))
	tooltip_text = "\n".join(tip_lines)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			if _can_activate:
				activate_requested.emit()


func _format_charge_tip(prep: ZoneEffect) -> String:
	var base_line: String = tr("UI_ALTAR_CHARGE") % [prep.current_progress, prep.target_count]
	match prep.condition_type:
		ZoneEffect.ConditionType.ENEMY_KILLS:
			return "%s (%s)" % [base_line, tr_n("PLURAL_KILLS", "PLURAL_KILLS", prep.target_count) % prep.target_count]
		ZoneEffect.ConditionType.TURNS_PASSED:
			return "%s (%s)" % [base_line, tr_n("PLURAL_TURNS", "PLURAL_TURNS", prep.target_count) % prep.target_count]
		ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS:
			return "%s (%s)" % [base_line, tr_n("PLURAL_DAMAGE", "PLURAL_DAMAGE", prep.target_count) % prep.target_count]
		_:
			return base_line


static func create_env_indicator() -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(42.0, 88.0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = _make_box(Color(0.14, 0.17, 0.18, 0.55), Color(0.32, 0.36, 0.38, 0.55), 2, 10)
	panel.add_theme_stylebox_override("panel", style)
	var lbl: Label = _make_centered_label(16, Color(0.55, 0.58, 0.60, 0.70))
	panel.add_child(lbl)
	return {"panel": panel, "style": style, "label": lbl}


static func update_env_indicator(env: ZoneEffect, style: StyleBoxFlat, lbl: Label, panel: PanelContainer) -> void:
	style.set_border_width_all(2)
	if env == null:
		style.bg_color = Color(0.14, 0.17, 0.18, 0.55)
		style.border_color = Color(0.32, 0.36, 0.38, 0.55)
		lbl.text = "–"
		lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.60, 0.70))
		panel.tooltip_text = panel.tr("UI_ALTAR_EMPTY")
		return
	if env.owner_is_player:
		style.bg_color = Color(0.14, 0.52, 0.34, 0.96)
		style.border_color = Color(0.42, 0.96, 0.68, 1.0)
	else:
		style.bg_color = Color(0.58, 0.18, 0.16, 0.96)
		style.border_color = Color(1.0, 0.48, 0.38, 1.0)
	lbl.text = "●\n%d" % env.remaining_turns
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	var env_name: String = panel.tr(env.name_key) if env.name_key != "" else env.id
	panel.tooltip_text = panel.tr("UI_ALTAR_HALF_FMT") % [env_name, env.remaining_turns]


static func resolve_env_texture(env_id: String, active_variant: bool) -> Texture2D:
	if env_id == "":
		return null
	var suffix: String = "_active" if active_variant else ""
	var cache_key: String = env_id + suffix
	if _env_art_cache.has(cache_key):
		return _env_art_cache[cache_key] as Texture2D
	var resolved: Texture2D = null
	for ext in ENV_ART_EXTENSIONS:
		var candidate: String = "%s%s%s.%s" % [ENV_ART_DIR, env_id, suffix, ext]
		if ResourceLoader.exists(candidate):
			resolved = load(candidate) as Texture2D
			break
	_env_art_cache[cache_key] = resolved
	return resolved


static func _make_box(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	return box


static func _make_overlay_panel(preset: Control.LayoutPreset, left: float, top: float, right: float, bottom: float, style: StyleBoxFlat) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(preset)
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func _make_centered_label(font_sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl
