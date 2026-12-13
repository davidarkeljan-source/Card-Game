class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal slot_spell_clicked(slot: BoardSlot)
signal card_dropped_on_slot(hand_index: int, slot: BoardSlot)
signal attack_dropped_on_slot(attacker_slot: BoardSlot, target_slot: BoardSlot)
signal spell_dropped_on_slot(caster_slot: BoardSlot, target_slot: BoardSlot)

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.22, 0.24, 0.28, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.56, 0.17, 0.14, 1.0),
	CardDefinition.School.WRATH: Color(0.60, 0.26, 0.10, 1.0),
	CardDefinition.School.LUST: Color(0.52, 0.17, 0.42, 1.0),
	CardDefinition.School.GREED: Color(0.54, 0.42, 0.12, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.17, 0.42, 0.25, 1.0)
}

var slot_index: int = 0
var is_player_side: bool = true
var unit: CardInstance = null
var is_highlighted: bool = false
var is_spell_target_highlighted: bool = false
var is_valid_drop_target: bool = false

var _ui_built: bool = false
var _frame_style: StyleBoxFlat
var _art_style: StyleBoxFlat
var _name_label: Label
var _turns_label: Label
var _traits_label: Label
var _status_label: Label
var _atk_label: Label
var _hp_label: Label
var _spell_btn: Button
var _cd_wheel_rect: TextureRect
var _cd_wheel_tex: GradientTexture2D
var _cd_num_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(128, 174)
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

	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color(0.13, 0.15, 0.19, 0.94)
	_frame_style.border_color = Color(0.36, 0.39, 0.46, 0.85)
	_frame_style.set_border_width_all(2)
	_frame_style.set_corner_radius_all(8)
	_frame_style.content_margin_left = 5
	_frame_style.content_margin_right = 5
	_frame_style.content_margin_top = 4
	_frame_style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", _frame_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(vbox)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 3)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_hbox)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(_name_label)

	_turns_label = Label.new()
	_turns_label.add_theme_font_size_override("font_size", 10)
	_turns_label.modulate = Color(0.78, 0.84, 0.94, 0.9)
	_turns_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(_turns_label)

	var art_panel := PanelContainer.new()
	art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_style = StyleBoxFlat.new()
	_art_style.bg_color = SCHOOL_COLORS[CardDefinition.School.NONE]
	_art_style.set_corner_radius_all(6)
	_art_style.content_margin_left = 4
	_art_style.content_margin_right = 4
	_art_style.content_margin_top = 2
	_art_style.content_margin_bottom = 2
	art_panel.add_theme_stylebox_override("panel", _art_style)
	vbox.add_child(art_panel)

	var art_vbox := VBoxContainer.new()
	art_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	art_vbox.add_theme_constant_override("separation", 2)
	art_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_child(art_vbox)

	_traits_label = Label.new()
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.clip_text = true
	_traits_label.add_theme_font_size_override("font_size", 10)
	_traits_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_traits_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_status_label)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(stats_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(26, 20)
	atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.68, 0.46, 0.12, 1.0)
	atk_style.border_color = Color(1.0, 0.82, 0.35, 1.0)
	atk_style.set_border_width_all(1)
	atk_style.set_corner_radius_all(5)
	atk_badge.add_theme_stylebox_override("panel", atk_style)
	stats_hbox.add_child(atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 12)
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_hbox.add_child(spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(26, 20)
	hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.66, 0.16, 0.18, 1.0)
	hp_style.border_color = Color(1.0, 0.55, 0.55, 1.0)
	hp_style.set_border_width_all(1)
	hp_style.set_corner_radius_all(5)
	hp_badge.add_theme_stylebox_override("panel", hp_style)
	stats_hbox.add_child(hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_badge.add_child(_hp_label)

	var spell_hbox := HBoxContainer.new()
	spell_hbox.add_theme_constant_override("separation", 3)
	spell_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(spell_hbox)

	_spell_btn = Button.new()
	_spell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spell_btn.custom_minimum_size = Vector2(0, 24)
	_spell_btn.clip_text = true
	_spell_btn.add_theme_font_size_override("font_size", 10)
	_spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_spell_btn.pressed.connect(func() -> void:
		slot_spell_clicked.emit(self)
	)
	spell_hbox.add_child(_spell_btn)

	_cd_wheel_rect = TextureRect.new()
	_cd_wheel_rect.custom_minimum_size = Vector2(22, 22)
	_cd_wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cd_wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_rect.visible = false
	spell_hbox.add_child(_cd_wheel_rect)

	_cd_wheel_tex = GradientTexture2D.new()
	_cd_wheel_tex.width = 24
	_cd_wheel_tex.height = 24
	_cd_wheel_tex.fill = GradientTexture2D.FILL_CONIC
	_cd_wheel_tex.fill_from = Vector2(0.5, 0.5)
	_cd_wheel_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.95, 0.55, 0.15, 0.95), Color(0.18, 0.20, 0.25, 0.85)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	_cd_wheel_tex.gradient = grad
	_cd_wheel_rect.texture = _cd_wheel_tex

	_cd_num_label = Label.new()
	_cd_num_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cd_num_label.add_theme_font_size_override("font_size", 10)
	_cd_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_rect.add_child(_cd_num_label)


func set_unit(p_unit: CardInstance) -> void:
	_ensure_ui()
	unit = p_unit
	if unit == null or unit.creature_def == null:
		is_highlighted = false
		is_spell_target_highlighted = false
		is_valid_drop_target = false
		_name_label.text = tr("UI_SLOT_EMPTY")
		_turns_label.text = ""
		_traits_label.text = ""
		_status_label.text = ""
		_atk_label.text = "-"
		_hp_label.text = "-"
		_spell_btn.visible = false
		_cd_wheel_rect.visible = false
		_art_style.bg_color = SCHOOL_COLORS[CardDefinition.School.NONE]
		tooltip_text = ""
		modulate = Color.WHITE
		_apply_frame_style()
		return

	_name_label.text = tr(unit.creature_def.name_key)
	_turns_label.text = "%dt" % unit.turns_on_board
	_art_style.bg_color = SCHOOL_COLORS.get(unit.creature_def.school, SCHOOL_COLORS[CardDefinition.School.NONE])

	var tags: Array[String] = TraitRegistry.collect_unit_tags(unit)
	var badges: Array[String] = TraitRegistry.format_short_badges(tags, unit)
	_traits_label.text = " ".join(badges)
	_traits_label.visible = not badges.is_empty()

	var full_descs: Array[String] = TraitRegistry.format_full_descriptions(tags)
	tooltip_text = "\n".join(full_descs)

	var dormant_left: int = int(unit.get("dormant_turns_left"))
	if dormant_left > 0:
		var dorm_tmpl: String = tr("UI_STATUS_DORMANT")
		_status_label.text = (dorm_tmpl % dormant_left) if dorm_tmpl.contains("%") else dorm_tmpl
		_status_label.modulate = Color(0.75, 0.85, 1.0, 1.0)
	elif unit.is_stunned:
		_status_label.text = tr("UI_STATUS_STUNNED")
		_status_label.modulate = Color(1.0, 0.55, 0.55, 1.0)
	elif unit.actions_left > 0:
		_status_label.text = tr("UI_STATUS_READY")
		_status_label.modulate = Color(0.55, 1.0, 0.65, 1.0)
	else:
		_status_label.text = tr("UI_STATUS_WAIT")
		_status_label.modulate = Color(0.82, 0.84, 0.90, 0.85)

	_atk_label.text = str(unit.current_attack)
	_hp_label.text = str(unit.current_health)

	modulate = Color(0.72, 0.78, 0.95, 0.78) if unit.has_stealth else Color.WHITE

	if unit.bound_spell != null:
		_spell_btn.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		if unit.spell_cooldown_left > 0:
			var cd_tmpl: String = tr("UI_SLOT_CD_BTN")
			_spell_btn.text = (cd_tmpl % [unit.spell_cooldown_left, sp_name]) if cd_tmpl.count("%") >= 2 else ("CD %d | %s" % [unit.spell_cooldown_left, sp_name])
			_spell_btn.disabled = true
			var cd_tip: String = tr("UI_SLOT_CD_TIP")
			var turns_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", unit.spell_cooldown_left) % unit.spell_cooldown_left
			_spell_btn.tooltip_text = (cd_tip % [sp_name, turns_str]) if cd_tip.count("%") >= 2 else sp_name
			_cd_wheel_rect.visible = true
			_cd_num_label.text = str(unit.spell_cooldown_left)
			var max_cd: int = maxi(1, unit.bound_spell.cooldown_turns)
			var ratio: float = clampf(float(unit.spell_cooldown_left) / float(max_cd), 0.05, 0.98)
			if _cd_wheel_tex != null and _cd_wheel_tex.gradient != null:
				_cd_wheel_tex.gradient.offsets = PackedFloat32Array([0.0, ratio])
		else:
			var btn_tmpl: String = tr("UI_SLOT_SPELL_BTN")
			_spell_btn.text = (btn_tmpl % [unit.bound_spell.mana_cost, pwr, sp_name]) if btn_tmpl.count("%") >= 3 else ("%d|%d %s" % [unit.bound_spell.mana_cost, pwr, sp_name])
			_spell_btn.disabled = not is_player_side or dormant_left > 0
			var tip_tmpl: String = tr("UI_SLOT_SPELL_TIP")
			_spell_btn.tooltip_text = (tip_tmpl % [sp_name, unit.bound_spell.mana_cost, pwr]) if tip_tmpl.count("%") >= 3 else sp_name
			_cd_wheel_rect.visible = false
	else:
		_spell_btn.visible = false
		_cd_wheel_rect.visible = false

	_apply_frame_style()


func set_highlighted(active: bool) -> void:
	is_highlighted = active
	_apply_frame_style()


func set_spell_target_highlighted(active: bool) -> void:
	is_spell_target_highlighted = active
	_apply_frame_style()


func set_valid_drop_target(active: bool) -> void:
	is_valid_drop_target = active
	_apply_frame_style()


func _apply_frame_style() -> void:
	if _frame_style == null:
		return
	if unit == null:
		if is_valid_drop_target:
			_frame_style.border_color = Color(0.45, 0.95, 0.65, 1.0)
			_frame_style.set_border_width_all(3)
		else:
			_frame_style.border_color = Color(0.36, 0.39, 0.46, 0.85)
			_frame_style.set_border_width_all(2)
		return

	if is_highlighted or is_valid_drop_target:
		_frame_style.border_color = Color(1.0, 0.88, 0.25, 1.0)
		_frame_style.set_border_width_all(3)
	elif is_spell_target_highlighted:
		_frame_style.border_color = Color(0.25, 0.92, 0.95, 1.0)
		_frame_style.set_border_width_all(3)
	elif unit.has_divine_shield:
		_frame_style.border_color = Color(0.98, 0.80, 0.22, 1.0)
		_frame_style.set_border_width_all(3)
	elif unit.has_taunt:
		_frame_style.border_color = Color(0.35, 0.72, 1.0, 1.0)
		_frame_style.set_border_width_all(3)
	elif is_player_side and unit.actions_left > 0 and not unit.is_stunned and int(unit.get("dormant_turns_left")) <= 0:
		_frame_style.border_color = Color(0.36, 0.90, 0.48, 1.0)
		_frame_style.set_border_width_all(2)
	else:
		_frame_style.border_color = Color(0.42, 0.45, 0.52, 0.95)
		_frame_style.set_border_width_all(2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null or unit.creature_def == null:
		return null
	if unit.actions_left <= 0 or unit.is_stunned or int(unit.get("dormant_turns_left")) > 0:
		return null

	var preview := Label.new()
	preview.text = "%s (%d/%d)" % [tr(unit.creature_def.name_key), unit.current_attack, unit.current_health]
	set_drag_preview(preview)

	return {
		"type": "board_attack",
		"attacker_slot": self
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	var dtype: String = str(d.get("type", ""))
	if dtype == "hand_card":
		return is_player_side and unit == null
	if dtype == "board_attack":
		return not is_player_side and unit != null and not unit.has_stealth
	if dtype == "board_spell":
		return unit != null
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	var dtype: String = str(d.get("type", ""))
	if dtype == "hand_card":
		card_dropped_on_slot.emit(int(d.get("hand_index", -1)), self)
	elif dtype == "board_attack":
		var atk_slot: BoardSlot = d.get("attacker_slot", null)
		if atk_slot != null:
			attack_dropped_on_slot.emit(atk_slot, self)
	elif dtype == "board_spell":
		var caster_slot: BoardSlot = d.get("caster_slot", null)
		if caster_slot != null:
			spell_dropped_on_slot.emit(caster_slot, self)
