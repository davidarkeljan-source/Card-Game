class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal slot_double_clicked(slot: BoardSlot)
signal spell_button_clicked(slot: BoardSlot)
signal hand_card_dropped(hand_index: int, target_slot: BoardSlot)
signal unit_attack_dropped(attacker_slot: int, target_slot: BoardSlot)
signal unit_spell_dropped(caster_slot: int, target_slot: BoardSlot)

const DOUBLE_CLICK_MS: int = 340

var slot_index: int = 0
var is_player_side: bool = true
var unit: CardInstance = null
var last_available_mana: int = 0
var is_highlighted: bool = false
var is_valid_drop_target: bool = false
var spell_drop_validator: Callable = Callable()

var _ui_built: bool = false
var _last_click_msec: int = 0
var _panel_style: StyleBoxFlat
var _frame_style_cache: Dictionary = {}
var _current_frame_style_key: String = ""
var _header_label: Label
var _art_panel: PanelContainer
var _art_placeholder: ColorRect
var _art_texture: TextureRect
var _status_label: Label
var _badges_panel: PanelContainer
var _badges_label: Label
var _atk_badge: PanelContainer
var _atk_label: Label
var _hp_badge: PanelContainer
var _hp_label: Label
var _spell_row: HBoxContainer
var _spell_btn: Button
var _cd_wheel_wrap: Control
var _cd_wheel_rect: TextureRect
var _cd_wheel_tex: GradientTexture2D
var _last_cd_ratio: float = -1.0
var _cd_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(196.0, 242.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	var legacy_label: Node = get_node_or_null("Label")
	if legacy_label is Control:
		(legacy_label as Control).visible = false
		(legacy_label as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.16, 0.19, 0.20, 0.72)
	_panel_style.border_color = Color(0.38, 0.42, 0.45, 0.85)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(10)
	_panel_style.content_margin_left = 6
	_panel_style.content_margin_right = 6
	_panel_style.content_margin_top = 6
	_panel_style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", _panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(vbox)

	_header_label = Label.new()
	_header_label.custom_minimum_size = Vector2(0.0, 28.0)
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header_label.max_lines_visible = 2
	_header_label.clip_text = false
	_header_label.add_theme_font_size_override("font_size", 13)
	_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_header_label)

	_art_panel = PanelContainer.new()
	_art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_style := StyleBoxFlat.new()
	art_style.bg_color = Color(0.12, 0.14, 0.16, 0.65)
	art_style.border_color = Color(0.45, 0.48, 0.52, 0.55)
	art_style.set_border_width_all(1)
	art_style.set_corner_radius_all(6)
	_art_panel.add_theme_stylebox_override("panel", art_style)
	vbox.add_child(_art_panel)

	var art_layer := Control.new()
	art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_panel.add_child(art_layer)

	_art_placeholder = ColorRect.new()
	_art_placeholder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_placeholder.color = SchoolMeta.get_slot_art_tint(CardDefinition.School.NONE)
	_art_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_layer.add_child(_art_placeholder)

	_art_texture = TextureRect.new()
	_art_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_texture.visible = false
	_art_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_layer.add_child(_art_texture)

	var status_pill := PanelContainer.new()
	status_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	status_pill.offset_left = -112.0
	status_pill.offset_top = 4.0
	status_pill.offset_right = -4.0
	status_pill.offset_bottom = 24.0
	status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_style := StyleBoxFlat.new()
	status_style.bg_color = Color(0.06, 0.08, 0.10, 0.72)
	status_style.set_corner_radius_all(4)
	status_style.content_margin_left = 4
	status_style.content_margin_right = 4
	status_pill.add_theme_stylebox_override("panel", status_style)
	art_layer.add_child(status_pill)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pill.add_child(_status_label)

	_badges_panel = PanelContainer.new()
	_badges_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_badges_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_badges_panel.offset_left = 4.0
	_badges_panel.offset_right = -4.0
	_badges_panel.offset_top = -24.0
	_badges_panel.offset_bottom = -4.0
	_badges_panel.visible = false
	_badges_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.06, 0.08, 0.10, 0.78)
	badge_style.set_corner_radius_all(4)
	badge_style.content_margin_left = 4
	badge_style.content_margin_right = 4
	badge_style.content_margin_top = 2
	badge_style.content_margin_bottom = 2
	_badges_panel.add_theme_stylebox_override("panel", badge_style)
	art_layer.add_child(_badges_panel)

	_badges_label = Label.new()
	_badges_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badges_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badges_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badges_label.clip_text = false
	_badges_label.add_theme_font_size_override("font_size", 10)
	_badges_label.add_theme_constant_override("line_spacing", -3)
	_badges_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	_badges_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badges_panel.add_child(_badges_label)

	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.custom_minimum_size = Vector2(0.0, 42.0)
	bottom_hbox.add_theme_constant_override("separation", 4)
	bottom_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(bottom_hbox)

	_atk_badge = PanelContainer.new()
	_atk_badge.custom_minimum_size = Vector2(34.0, 36.0)
	_atk_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.84, 0.58, 0.12, 1.0)
	atk_style.border_color = Color(1.0, 0.85, 0.42, 1.0)
	atk_style.set_border_width_all(2)
	atk_style.set_corner_radius_all(6)
	_atk_badge.add_theme_stylebox_override("panel", atk_style)
	bottom_hbox.add_child(_atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 17)
	_atk_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atk_badge.add_child(_atk_label)

	_spell_row = HBoxContainer.new()
	_spell_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_row.add_theme_constant_override("separation", 3)
	_spell_row.mouse_filter = Control.MOUSE_FILTER_PASS
	bottom_hbox.add_child(_spell_row)

	_spell_btn = Button.new()
	_spell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_btn.custom_minimum_size = Vector2(0.0, 40.0)
	_spell_btn.clip_text = false
	_spell_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spell_btn.add_theme_font_size_override("font_size", 11)
	_spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_spell_btn.pressed.connect(func() -> void:
		spell_button_clicked.emit(self)
	)
	_spell_row.add_child(_spell_btn)

	_cd_wheel_wrap = Control.new()
	_cd_wheel_wrap.custom_minimum_size = Vector2(32.0, 32.0)
	_cd_wheel_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cd_wheel_wrap.visible = false
	_cd_wheel_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_row.add_child(_cd_wheel_wrap)

	_cd_wheel_tex = GradientTexture2D.new()
	_cd_wheel_tex.width = 32
	_cd_wheel_tex.height = 32
	_cd_wheel_tex.fill = GradientTexture2D.FILL_CONIC
	_cd_wheel_tex.fill_from = Vector2(0.5, 0.5)
	_cd_wheel_tex.fill_to = Vector2(0.5, 0.0)
	_cd_wheel_tex.gradient = Gradient.new()

	_cd_wheel_rect = TextureRect.new()
	_cd_wheel_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_wheel_rect.texture = _cd_wheel_tex
	_cd_wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_wrap.add_child(_cd_wheel_rect)

	_cd_label = Label.new()
	_cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cd_label.add_theme_font_size_override("font_size", 13)
	_cd_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_wrap.add_child(_cd_label)

	_hp_badge = PanelContainer.new()
	_hp_badge.custom_minimum_size = Vector2(34.0, 36.0)
	_hp_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.76, 0.17, 0.17, 1.0)
	hp_style.border_color = Color(1.0, 0.56, 0.54, 1.0)
	hp_style.set_border_width_all(2)
	hp_style.set_corner_radius_all(6)
	_hp_badge.add_theme_stylebox_override("panel", hp_style)
	bottom_hbox.add_child(_hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 17)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_badge.add_child(_hp_label)


func set_unit(p_unit: CardInstance, available_mana: int = 0) -> void:
	_ensure_ui()
	is_highlighted = false
	is_valid_drop_target = false
	unit = p_unit
	last_available_mana = available_mana

	if unit == null or unit.creature_def == null:
		_header_label.text = tr("UI_SLOT_EMPTY")
		_header_label.add_theme_font_size_override("font_size", 13)
		_art_panel.modulate = Color.WHITE
		_art_placeholder.color = Color(0.16, 0.18, 0.20, 0.50)
		_art_placeholder.visible = true
		_art_texture.texture = null
		_art_texture.visible = false
		_status_label.text = ""
		_status_label.get_parent().visible = false
		_badges_panel.visible = false
		_atk_badge.visible = false
		_hp_badge.visible = false
		_spell_btn.visible = false
		_cd_wheel_wrap.visible = false
		tooltip_text = ""
		_apply_frame_style()
		return

	var school: CardDefinition.School = unit.creature_def.school
	var unit_name: String = tr(unit.creature_def.name_key)
	_header_label.text = unit_name
	_header_label.add_theme_font_size_override("font_size", 11 if unit_name.length() > 14 else 13)
	_art_placeholder.color = SchoolMeta.get_slot_art_tint(school)
	_art_panel.modulate = Color(0.72, 0.76, 0.86, 0.85) if unit.is_dormant() else Color.WHITE

	var tex: Texture2D = CardWidget._resolve_card_texture(unit.creature_def)
	if tex != null:
		_art_texture.texture = tex
		_art_texture.visible = true
		_art_placeholder.visible = false
	else:
		_art_texture.texture = null
		_art_texture.visible = false
		_art_placeholder.visible = true

	var status_text: String = ""
	if unit.is_dormant():
		status_text = tr("UI_STATUS_DORMANT") % unit.dormant_turns_left
	elif unit.has_stealth:
		status_text = tr("UI_STATUS_STEALTH")
	elif unit.is_stunned:
		status_text = tr("UI_STATUS_STUNNED")
	elif unit.actions_left > 0:
		status_text = tr("UI_STATUS_READY")
	else:
		status_text = tr("UI_STATUS_WAIT")
	_status_label.get_parent().visible = true
	_status_label.text = "%d • %s" % [unit.turns_on_board, status_text]

	var badges: Array[String] = _collect_short_badges(unit)
	if not badges.is_empty():
		_badges_label.text = " ".join(badges)
		_badges_panel.visible = true
	else:
		_badges_label.text = ""
		_badges_panel.visible = false

	_atk_badge.visible = true
	_hp_badge.visible = true
	_atk_label.text = str(unit.current_attack)
	_hp_label.text = str(unit.current_health)

	if unit.bound_spell != null:
		_spell_btn.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		if unit.spell_cooldown_left > 0:
			var turns_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", unit.spell_cooldown_left) % unit.spell_cooldown_left
			var cd_text: String = "%d | %s" % [unit.spell_cooldown_left, sp_name]
			_spell_btn.text = cd_text
			_spell_btn.add_theme_font_size_override("font_size", 9 if cd_text.length() > 10 else 10)
			_spell_btn.tooltip_text = tr("UI_SLOT_CD_TIP") % [sp_name, turns_str]
			_spell_btn.disabled = true
			_update_cd_wheel(unit.spell_cooldown_left, unit.bound_spell.cooldown_turns)
			_cd_wheel_wrap.visible = true
		else:
			var sp_text: String = "%d|%d %s" % [unit.bound_spell.mana_cost, pwr, sp_name]
			_spell_btn.text = sp_text
			_spell_btn.add_theme_font_size_override("font_size", 9 if sp_text.length() > 16 else (10 if sp_text.length() > 11 else 11))
			_spell_btn.tooltip_text = tr("UI_SLOT_SPELL_TIP") % [sp_name, unit.bound_spell.mana_cost, pwr]
			_spell_btn.disabled = not (is_player_side and unit.can_cast_bound_spell(available_mana))
			_cd_wheel_wrap.visible = false
	else:
		_spell_btn.visible = false
		_cd_wheel_wrap.visible = false

	tooltip_text = unit_name
	_apply_frame_style()


func _collect_short_badges(inst: CardInstance) -> Array[String]:
	var tags: Array[String] = TraitRegistry.collect_unit_tags(inst)
	return TraitRegistry.format_short_badges(tags, inst)


func _update_cd_wheel(cd_left: int, cd_max: int) -> void:
	_cd_label.text = str(cd_left)
	var ratio: float = clampf(float(cd_left) / float(maxi(1, cd_max)), 0.0, 1.0)
	if is_equal_approx(_last_cd_ratio, ratio):
		return
	_last_cd_ratio = ratio
	var grad: Gradient = _cd_wheel_tex.gradient
	if grad == null:
		grad = Gradient.new()
		_cd_wheel_tex.gradient = grad
	var cut: float = clampf(ratio, 0.002, 0.998)
	grad.offsets = PackedFloat32Array([0.0, cut, minf(0.999, cut + 0.001), 1.0])
	grad.colors = PackedColorArray([
		Color(0.24, 0.56, 0.96, 0.95),
		Color(0.24, 0.56, 0.96, 0.95),
		Color(0.14, 0.16, 0.20, 0.85),
		Color(0.14, 0.16, 0.20, 0.85)
	])

func set_highlighted(active: bool) -> void:
	is_highlighted = active
	_apply_frame_style()


func set_valid_drop_target(active: bool) -> void:
	is_valid_drop_target = active
	_apply_frame_style()


func _apply_frame_style() -> void:
	if _panel_style == null:
		return
	var style_key: String = ""
	var bg_col: Color
	var border_col: Color
	var border_w: int = 2

	if unit == null or unit.creature_def == null:
		style_key = "empty_drop" if is_valid_drop_target else "empty_normal"
		bg_col = Color(0.14, 0.17, 0.18, 0.62)
		border_col = Color(0.38, 0.92, 0.64, 1.0) if is_valid_drop_target else Color(0.34, 0.38, 0.42, 0.72)
		border_w = 3 if is_valid_drop_target else 2
	else:
		var school: CardDefinition.School = unit.creature_def.school
		bg_col = SchoolMeta.get_color(school)
		var state_name: String = "normal"
		if is_highlighted:
			state_name = "highlight"
			border_col = Color(1.0, 0.52, 0.18, 1.0)
			border_w = 4
		elif is_valid_drop_target:
			state_name = "drop_target"
			border_col = Color(0.32, 0.96, 0.88, 1.0)
			border_w = 3
		elif unit.is_dormant():
			state_name = "dormant"
			border_col = Color(0.42, 0.46, 0.56, 0.82)
			border_w = 2
		elif unit.has_divine_shield:
			state_name = "shield"
			border_col = Color(1.0, 0.88, 0.30, 1.0)
			border_w = 3
		elif unit.has_taunt():
			state_name = "taunt"
			border_col = Color(0.45, 0.78, 1.0, 1.0)
			border_w = 3
		elif is_player_side and unit.actions_left > 0 and not unit.is_stunned:
			state_name = "ready"
			border_col = Color(0.44, 0.95, 0.56, 1.0)
			border_w = 3
		else:
			state_name = "normal"
			border_col = Color(0.54, 0.56, 0.60, 0.92)
			border_w = 2
		style_key = "%d:%s" % [int(school), state_name]

	if style_key == _current_frame_style_key:
		return
	_current_frame_style_key = style_key

	var cached: StyleBoxFlat = _frame_style_cache.get(style_key, null) as StyleBoxFlat
	if cached == null:
		cached = StyleBoxFlat.new()
		cached.bg_color = bg_col
		cached.border_color = border_col
		cached.set_border_width_all(border_w)
		cached.set_corner_radius_all(10)
		cached.content_margin_left = 6
		cached.content_margin_right = 6
		cached.content_margin_top = 6
		cached.content_margin_bottom = 6
		_frame_style_cache[style_key] = cached
	_panel_style = cached
	add_theme_stylebox_override("panel", cached)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var now_ms: int = Time.get_ticks_msec()
			if mb.double_click or (now_ms - _last_click_msec <= DOUBLE_CLICK_MS):
				_last_click_msec = 0
				slot_double_clicked.emit(self)
			else:
				_last_click_msec = now_ms
				slot_clicked.emit(self)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null or unit.actions_left <= 0 or unit.is_stunned or unit.is_dormant():
		return null
	var preview := Label.new()
	preview.text = tr(unit.creature_def.name_key)
	set_drag_preview(preview)
	return {
		"type": "board_attack",
		"attacker_slot": slot_index
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	var kind: String = str(d.get("type", ""))
	match kind:
		"hand_card":
			if not is_player_side:
				return false
			if unit == null:
				return true
			if unit.is_dormant():
				return false
			var dropped_card: CardInstance = d.get("card", null) as CardInstance
			return dropped_card != null and dropped_card.has_magnetic()
		"board_attack":
			if is_player_side or unit == null:
				return false
			return not unit.is_dormant() and not unit.has_stealth
		"board_spell":
			if unit == null or not spell_drop_validator.is_valid():
				return false
			if unit.has_elusive() or unit.is_dormant() or unit.has_stealth:
				return false
			return bool(spell_drop_validator.call(int(d.get("caster_slot", -1)), self))
		_:
			return false

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	match str(d.get("type", "")):
		"hand_card":
			hand_card_dropped.emit(int(d.get("hand_index", -1)), self)
		"board_attack":
			unit_attack_dropped.emit(int(d.get("attacker_slot", -1)), self)
		"board_spell":
			unit_spell_dropped.emit(int(d.get("caster_slot", -1)), self)
