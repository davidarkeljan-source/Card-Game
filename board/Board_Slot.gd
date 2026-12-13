class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal spell_button_clicked(slot: BoardSlot)
signal hand_card_dropped(hand_index: int, target_slot_index: int)
signal unit_attack_dropped(attacker_slot_index: int, target_slot_index: int)
signal unit_spell_dropped(caster_slot_index: int, target_slot_index: int)

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.24, 0.26, 0.30, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.56, 0.18, 0.15, 1.0),
	CardDefinition.School.WRATH: Color(0.60, 0.28, 0.11, 1.0),
	CardDefinition.School.LUST: Color(0.52, 0.18, 0.42, 1.0),
	CardDefinition.School.GREED: Color(0.54, 0.42, 0.12, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.18, 0.42, 0.26, 1.0)
}

var slot_index: int = 0
var is_player_side: bool = true
var unit: CardInstance = null
var last_available_mana: int = 0
var is_highlighted: bool = false
var is_valid_drop_target: bool = false

var _ui_built: bool = false
var _panel_style: StyleBoxFlat
var _art_style: StyleBoxFlat
var _empty_label: Label
var _content_vbox: VBoxContainer
var _name_label: Label
var _status_label: Label
var _traits_label: Label
var _atk_label: Label
var _hp_label: Label
var spell_btn: Button
var _cd_container: Control
var _cd_wheel_rect: TextureRect
var _cd_num_label: Label
var _cd_gradient_tex: GradientTexture2D
var _cd_gradient: Gradient


func _ready() -> void:
	custom_minimum_size = Vector2(126, 178)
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
	_panel_style.bg_color = Color(0.13, 0.15, 0.18, 0.92)
	_panel_style.border_color = Color(0.35, 0.38, 0.44, 0.85)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	_panel_style.content_margin_left = 4
	_panel_style.content_margin_right = 4
	_panel_style.content_margin_top = 4
	_panel_style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", _panel_style)

	_empty_label = Label.new()
	_empty_label.text = tr("UI_SLOT_EMPTY")
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.modulate = Color(0.65, 0.68, 0.72, 0.65)
	_empty_label.add_theme_font_size_override("font_size", 11)
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty_label)

	_content_vbox = VBoxContainer.new()
	_content_vbox.add_theme_constant_override("separation", 2)
	_content_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_vbox.visible = false
	add_child(_content_vbox)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(_name_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(_status_label)

	var art_panel := PanelContainer.new()
	art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_style = StyleBoxFlat.new()
	_art_style.bg_color = Color(0.24, 0.26, 0.30, 1.0)
	_art_style.set_corner_radius_all(6)
	_art_style.content_margin_left = 3
	_art_style.content_margin_right = 3
	_art_style.content_margin_top = 2
	_art_style.content_margin_bottom = 2
	art_panel.add_theme_stylebox_override("panel", _art_style)
	_content_vbox.add_child(art_panel)

	_traits_label = Label.new()
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.clip_text = false
	_traits_label.add_theme_font_size_override("font_size", 10)
	_traits_label.add_theme_constant_override("line_spacing", -1)
	_traits_label.modulate = Color(1.0, 0.94, 0.62, 1.0)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_child(_traits_label)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(stats_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(26, 20)
	atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.68, 0.46, 0.12, 1.0)
	atk_style.border_color = Color(1.0, 0.82, 0.35, 1.0)
	atk_style.set_border_width_all(1)
	atk_style.set_corner_radius_all(6)
	atk_badge.add_theme_stylebox_override("panel", atk_style)
	stats_hbox.add_child(atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 12)
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var stats_spacer := Control.new()
	stats_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_hbox.add_child(stats_spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(26, 20)
	hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.66, 0.16, 0.18, 1.0)
	hp_style.border_color = Color(1.0, 0.55, 0.55, 1.0)
	hp_style.set_border_width_all(1)
	hp_style.set_corner_radius_all(6)
	hp_badge.add_theme_stylebox_override("panel", hp_style)
	stats_hbox.add_child(hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_badge.add_child(_hp_label)

	var spell_hbox := HBoxContainer.new()
	spell_hbox.add_theme_constant_override("separation", 2)
	spell_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_vbox.add_child(spell_hbox)

	spell_btn = Button.new()
	spell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_btn.custom_minimum_size = Vector2(0, 34)
	spell_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spell_btn.clip_text = false
	spell_btn.add_theme_font_size_override("font_size", 10)
	spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	spell_btn.visible = false
	spell_btn.pressed.connect(func() -> void:
		spell_button_clicked.emit(self)
	)
	spell_btn.set_drag_forwarding(_get_spell_drag_data, Callable(), Callable())
	spell_hbox.add_child(spell_btn)

	_cd_container = Control.new()
	_cd_container.custom_minimum_size = Vector2(24, 24)
	_cd_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_container.visible = false
	spell_hbox.add_child(_cd_container)

	_cd_gradient = Gradient.new()
	_cd_gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	_cd_gradient.offsets = PackedFloat32Array([0.0, 0.5])
	_cd_gradient.colors = PackedColorArray([
		Color(0.95, 0.55, 0.15, 0.9),
		Color(0.16, 0.18, 0.24, 0.45)
	])

	_cd_gradient_tex = GradientTexture2D.new()
	_cd_gradient_tex.width = 48
	_cd_gradient_tex.height = 48
	_cd_gradient_tex.fill = GradientTexture2D.FILL_CONIC
	_cd_gradient_tex.fill_from = Vector2(0.5, 0.5)
	_cd_gradient_tex.fill_to = Vector2(0.5, 0.0)
	_cd_gradient_tex.gradient = _cd_gradient

	_cd_wheel_rect = TextureRect.new()
	_cd_wheel_rect.texture = _cd_gradient_tex
	_cd_wheel_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cd_wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_container.add_child(_cd_wheel_rect)

	_cd_num_label = Label.new()
	_cd_num_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cd_num_label.add_theme_font_size_override("font_size", 11)
	_cd_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_container.add_child(_cd_num_label)


func set_unit(p_unit: CardInstance, available_mana: int = 0) -> void:
	_ensure_ui()
	unit = p_unit
	last_available_mana = available_mana

	if unit == null or unit.creature_def == null:
		is_highlighted = false
		is_valid_drop_target = false
		_empty_label.visible = true
		_empty_label.text = tr("UI_SLOT_EMPTY")
		_content_vbox.visible = false
		_traits_label.text = ""
		spell_btn.visible = false
		_cd_container.visible = false
		tooltip_text = ""
		_apply_frame_style()
		return

	_empty_label.visible = false
	_content_vbox.visible = true

	var school: CardDefinition.School = unit.creature_def.school
	_art_style.bg_color = SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE])

	_name_label.text = tr(unit.creature_def.name_key)

	var dormant_left: int = int(unit.get("dormant_turns_left")) if "dormant_turns_left" in unit else 0
	if dormant_left > 0:
		_status_label.text = tr("UI_STATUS_DORMANT") % dormant_left
		_status_label.modulate = Color(0.65, 0.85, 1.0, 1.0)
	elif unit.is_stunned:
		_status_label.text = "%dt · %s" % [unit.turns_on_board, tr("UI_STATUS_STUNNED")]
		_status_label.modulate = Color(1.0, 0.45, 0.45, 1.0)
	elif unit.actions_left > 0:
		_status_label.text = "%dt · %s" % [unit.turns_on_board, tr("UI_STATUS_READY")]
		_status_label.modulate = Color(0.55, 1.0, 0.65, 1.0)
	else:
		_status_label.text = "%dt · %s" % [unit.turns_on_board, tr("UI_STATUS_WAIT")]
		_status_label.modulate = Color(0.84, 0.88, 0.94, 0.9)

	var tags: Array[String] = TraitRegistry.collect_unit_tags(unit)
	var badges: Array[String] = TraitRegistry.format_slot_badges(tags, unit)
	_traits_label.text = "\n".join(badges)
	_traits_label.visible = not badges.is_empty()
	tooltip_text = "\n".join(TraitRegistry.format_full_descriptions(tags))

	_atk_label.text = str(unit.current_attack)
	_hp_label.text = str(unit.current_health)

	if unit.bound_spell != null:
		spell_btn.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		if unit.spell_cooldown_left > 0:
			var turns_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", unit.spell_cooldown_left) % unit.spell_cooldown_left
			spell_btn.text = tr("UI_SLOT_CD_BTN") % [sp_name, unit.spell_cooldown_left]
			spell_btn.tooltip_text = tr("UI_SLOT_CD_TIP") % [sp_name, turns_str]
			spell_btn.disabled = true
			_update_conic_cooldown(unit.spell_cooldown_left, unit.bound_spell.cooldown_turns)
		else:
			spell_btn.text = tr("UI_SLOT_SPELL_BTN") % [sp_name, unit.bound_spell.mana_cost, pwr]
			spell_btn.tooltip_text = tr("UI_SLOT_SPELL_TIP") % [sp_name, unit.bound_spell.mana_cost, pwr]
			spell_btn.disabled = not (is_player_side and dormant_left <= 0 and unit.can_cast_bound_spell(available_mana))
			_cd_container.visible = false
	else:
		spell_btn.visible = false
		_cd_container.visible = false

	_apply_frame_style()


func _update_conic_cooldown(cd_left: int, max_cd: int) -> void:
	_cd_container.visible = true
	_cd_num_label.text = str(cd_left)
	var ratio: float = clampf(float(cd_left) / float(maxi(1, max_cd)), 0.0, 1.0)
	if ratio >= 0.999:
		_cd_gradient.offsets = PackedFloat32Array([0.0])
		_cd_gradient.colors = PackedColorArray([Color(0.95, 0.55, 0.15, 0.9)])
	else:
		_cd_gradient.offsets = PackedFloat32Array([0.0, ratio])
		_cd_gradient.colors = PackedColorArray([
			Color(0.95, 0.55, 0.15, 0.9),
			Color(0.16, 0.18, 0.24, 0.45)
		])


func set_highlighted(active: bool) -> void:
	is_highlighted = active and unit != null
	_apply_frame_style()


func set_drop_target_highlight(active: bool) -> void:
	is_valid_drop_target = active
	_apply_frame_style()


func _apply_frame_style() -> void:
	if _panel_style == null:
		return
	if is_valid_drop_target:
		_panel_style.bg_color = Color(0.12, 0.24, 0.28, 0.96)
		_panel_style.border_color = Color(0.32, 0.88, 1.0, 1.0)
		_panel_style.set_border_width_all(3)
		return
	if unit == null or unit.creature_def == null:
		_panel_style.bg_color = Color(0.12, 0.14, 0.17, 0.72)
		_panel_style.border_color = Color(0.32, 0.36, 0.42, 0.75)
		_panel_style.set_border_width_all(2)
		return
	if is_highlighted:
		_panel_style.bg_color = Color(0.24, 0.21, 0.12, 0.98)
		_panel_style.border_color = Color(1.0, 0.82, 0.25, 1.0)
		_panel_style.set_border_width_all(3)
		return

	_panel_style.bg_color = Color(0.14, 0.16, 0.20, 0.96)
	var dormant_left: int = int(unit.get("dormant_turns_left")) if "dormant_turns_left" in unit else 0
	if dormant_left > 0:
		_panel_style.border_color = Color(0.42, 0.62, 0.92, 0.9)
		_panel_style.set_border_width_all(2)
	elif unit.has_divine_shield:
		_panel_style.border_color = Color(1.0, 0.88, 0.35, 1.0)
		_panel_style.set_border_width_all(3)
	elif unit.has_taunt():
		_panel_style.border_color = Color(0.45, 0.78, 1.0, 1.0)
		_panel_style.set_border_width_all(3)
	elif is_player_side and unit.actions_left > 0 and not unit.is_stunned:
		_panel_style.border_color = Color(0.38, 0.92, 0.52, 1.0)
		_panel_style.set_border_width_all(3)
	else:
		_panel_style.border_color = Color(0.42, 0.45, 0.52, 1.0)
		_panel_style.set_border_width_all(2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null or unit.creature_def == null:
		return null
	var dormant_left: int = int(unit.get("dormant_turns_left")) if "dormant_turns_left" in unit else 0
	if dormant_left > 0 or unit.actions_left <= 0 or unit.is_stunned:
		return null

	var preview := Label.new()
	preview.text = "%s (%d)" % [tr(unit.creature_def.name_key), unit.current_attack]
	set_drag_preview(preview)

	return {
		"type": "board_attack",
		"slot_index": slot_index,
		"unit": unit
	}


func _get_spell_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null or unit.bound_spell == null:
		return null
	var dormant_left: int = int(unit.get("dormant_turns_left")) if "dormant_turns_left" in unit else 0
	if dormant_left > 0 or not unit.can_cast_bound_spell(last_available_mana):
		return null

	var preview := Label.new()
	preview.text = tr(unit.bound_spell.name_key)
	set_drag_preview(preview)

	return {
		"type": "unit_spell",
		"caster_slot": slot_index,
		"target_type": unit.bound_spell.target_type
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	if drag_type == "hand_card":
		if not is_player_side:
			return false
		if unit == null:
			return true
		var dragged_card: Variant = d.get("card", null)
		if dragged_card is CardInstance:
			var tags: Array[String] = TraitRegistry.collect_unit_tags(dragged_card as CardInstance)
			return tags.has("magnetic") or tags.has("gluttony_absorb") or tags.has("lucifer_absorb")
		return false
	if drag_type == "board_attack":
		return not is_player_side and unit != null
	if drag_type == "unit_spell":
		if unit == null:
			return false
		var tt: int = int(d.get("target_type", -1))
		match tt:
			SpellDefinition.TargetType.ENEMY_UNIT:
				return not is_player_side
			SpellDefinition.TargetType.ALLY_UNIT:
				return is_player_side
			SpellDefinition.TargetType.ANY_UNIT:
				return true
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	if drag_type == "hand_card":
		hand_card_dropped.emit(int(d.get("hand_index", -1)), slot_index)
	elif drag_type == "board_attack":
		unit_attack_dropped.emit(int(d.get("slot_index", -1)), slot_index)
	elif drag_type == "unit_spell":
		unit_spell_dropped.emit(int(d.get("caster_slot", -1)), slot_index)
