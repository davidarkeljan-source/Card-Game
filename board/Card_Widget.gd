class_name CardWidget
extends PanelContainer

signal card_clicked(widget: CardWidget)

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.24, 0.26, 0.30, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.58, 0.18, 0.15, 1.0),
	CardDefinition.School.WRATH: Color(0.62, 0.28, 0.10, 1.0),
	CardDefinition.School.LUST: Color(0.54, 0.18, 0.44, 1.0),
	CardDefinition.School.GREED: Color(0.56, 0.44, 0.12, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.18, 0.44, 0.26, 1.0)
}

var hand_index: int = 0
var card: CardInstance = null
var is_selected: bool = false

var _ui_built: bool = false
var _panel_style: StyleBoxFlat
var _body_style: StyleBoxFlat
var _mana_label: Label
var _name_label: Label
var _school_label: Label
var _traits_label: Label
var _spell_panel: PanelContainer
var _spell_label: Label
var _atk_label: Label
var _hp_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(132, 182)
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
	_panel_style.bg_color = Color(0.14, 0.16, 0.20, 0.98)
	_panel_style.border_color = Color(0.45, 0.48, 0.56, 1.0)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	_panel_style.content_margin_left = 4
	_panel_style.content_margin_right = 4
	_panel_style.content_margin_top = 4
	_panel_style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", _panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 4)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_hbox)

	var mana_badge := PanelContainer.new()
	mana_badge.custom_minimum_size = Vector2(24, 22)
	mana_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mana_style := StyleBoxFlat.new()
	mana_style.bg_color = Color(0.14, 0.42, 0.78, 1.0)
	mana_style.border_color = Color(0.55, 0.85, 1.0, 1.0)
	mana_style.set_border_width_all(1)
	mana_style.set_corner_radius_all(6)
	mana_badge.add_theme_stylebox_override("panel", mana_style)
	top_hbox.add_child(mana_badge)

	_mana_label = Label.new()
	_mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mana_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mana_label.add_theme_font_size_override("font_size", 12)
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mana_badge.add_child(_mana_label)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(_name_label)

	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_style = StyleBoxFlat.new()
	_body_style.bg_color = Color(0.24, 0.26, 0.30, 1.0)
	_body_style.set_corner_radius_all(6)
	_body_style.content_margin_left = 4
	_body_style.content_margin_right = 4
	_body_style.content_margin_top = 3
	_body_style.content_margin_bottom = 3
	body_panel.add_theme_stylebox_override("panel", _body_style)
	vbox.add_child(body_panel)

	var body_vbox := VBoxContainer.new()
	body_vbox.add_theme_constant_override("separation", 2)
	body_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_panel.add_child(body_vbox)

	_school_label = Label.new()
	_school_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_school_label.clip_text = true
	_school_label.add_theme_font_size_override("font_size", 10)
	_school_label.modulate = Color(0.86, 0.90, 0.98, 0.9)
	_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_vbox.add_child(_school_label)

	_traits_label = Label.new()
	_traits_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.add_theme_font_size_override("font_size", 10)
	_traits_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_vbox.add_child(_traits_label)

	_spell_panel = PanelContainer.new()
	_spell_panel.custom_minimum_size = Vector2(0, 22)
	_spell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spell_style := StyleBoxFlat.new()
	spell_style.bg_color = Color(0.11, 0.20, 0.34, 0.98)
	spell_style.border_color = Color(0.28, 0.52, 0.78, 0.90)
	spell_style.set_border_width_all(1)
	spell_style.set_corner_radius_all(6)
	spell_style.content_margin_left = 3
	spell_style.content_margin_right = 3
	spell_style.content_margin_top = 1
	spell_style.content_margin_bottom = 1
	_spell_panel.add_theme_stylebox_override("panel", spell_style)
	vbox.add_child(_spell_panel)

	_spell_label = Label.new()
	_spell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spell_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spell_label.clip_text = true
	_spell_label.add_theme_font_size_override("font_size", 9)
	_spell_label.modulate = Color(0.82, 0.96, 1.0, 1.0)
	_spell_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_panel.add_child(_spell_label)

	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bottom_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(28, 22)
	atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.68, 0.46, 0.12, 1.0)
	atk_style.border_color = Color(1.0, 0.82, 0.35, 1.0)
	atk_style.set_border_width_all(1)
	atk_style.set_corner_radius_all(6)
	atk_badge.add_theme_stylebox_override("panel", atk_style)
	bottom_hbox.add_child(atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 13)
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hbox.add_child(bottom_spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(28, 22)
	hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.66, 0.16, 0.18, 1.0)
	hp_style.border_color = Color(1.0, 0.55, 0.55, 1.0)
	hp_style.set_border_width_all(1)
	hp_style.set_corner_radius_all(6)
	hp_badge.add_theme_stylebox_override("panel", hp_style)
	bottom_hbox.add_child(hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_badge.add_child(_hp_label)


func setup_card(p_index: int, p_card: CardInstance) -> void:
	_ensure_ui()
	hand_index = p_index
	card = p_card
	if card == null or card.creature_def == null:
		tooltip_text = ""
		return

	var school: CardDefinition.School = card.creature_def.school
	_body_style.bg_color = SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE])

	var unit_name: String = tr(card.creature_def.name_key)
	_mana_label.text = str(card.current_mana_cost)
	_name_label.text = unit_name
	_school_label.text = tr(SCHOOL_KEYS.get(school, "SCHOOL_NONE"))

	var tags: Array[String] = _collect_card_tags(card)
	var trait_lines: Array[String] = TraitRegistry.format_card_trait_lines(card)
	if trait_lines.is_empty():
		_traits_label.text = ""
		_traits_label.visible = false
	else:
		_traits_label.text = "\n".join(trait_lines)
		_traits_label.visible = true

	var spell_tip_line: String = ""
	if card.bound_spell != null:
		var has_quick: bool = TraitRegistry.has_family(tags, "spell_rush") or TraitRegistry.has_family(tags, "rush_spell") or TraitRegistry.has_family(tags, "quickcast")
		var spell_key: String = "UI_CARD_SPELL_LINE" if has_quick else "UI_CARD_SPELL_LOCKED"
		var spell_fmt: String = tr(spell_key)
		var spell_name: String = tr(card.bound_spell.name_key)
		if spell_fmt.count("%") == 2:
			spell_tip_line = spell_fmt % [spell_name, card.bound_spell.mana_cost]
		else:
			spell_tip_line = "%s (%d)" % [spell_name, card.bound_spell.mana_cost]

		_spell_label.text = _format_compact_spell(spell_name, card.bound_spell.mana_cost)
		_spell_panel.visible = true
	else:
		_spell_label.text = ""
		_spell_panel.visible = false

	_atk_label.text = str(card.current_attack)
	_hp_label.text = str(card.current_health)

	var tip_lines: Array[String] = [unit_name]
	var full_descs: Array[String] = TraitRegistry.format_full_descriptions(tags)
	for desc in full_descs:
		tip_lines.append("• " + desc)
	if spell_tip_line != "":
		tip_lines.append(spell_tip_line)
	tooltip_text = "\n".join(tip_lines)

	_apply_card_frame(tags)


func _format_compact_spell(spell_name: String, mana_cost: int) -> String:
	var base_fmt: String = tr("UI_CARD_SPELL_LINE")
	var compact_fmt: String = base_fmt.get_slice(":", 1).strip_edges() if base_fmt.contains(":") else "%s (%d)"
	if compact_fmt.count("%") == 2:
		return "✦ " + (compact_fmt % [spell_name, mana_cost])
	return "✦ %s (%d)" % [spell_name, mana_cost]


func _collect_card_tags(inst: CardInstance) -> Array[String]:
	var result: Array[String] = []
	if inst == null:
		return result
	if inst.creature_def != null:
		for t in inst.creature_def.tags:
			var ts: String = str(t)
			if ts != "" and not result.has(ts):
				result.append(ts)
	var raw_active: Variant = inst.get("active_tags")
	if raw_active is Array:
		for t in raw_active:
			var ts: String = str(t)
			if ts != "" and not result.has(ts):
				result.append(ts)
	return result


func _apply_card_frame(tags: Array[String]) -> void:
	if _panel_style == null:
		return
	if is_selected:
		_panel_style.border_color = Color(1.0, 0.85, 0.25, 1.0)
		_panel_style.set_border_width_all(3)
		return
	var corrupt_val: int = _get_int_prop(card, "corrupt_count", 0)
	var infuse_val: int = _get_int_prop(card, "infuse_progress", 0)
	if TraitRegistry.has_family(tags, "abyssal_curse"):
		_panel_style.border_color = Color(0.88, 0.22, 0.48, 1.0)
		_panel_style.set_border_width_all(3)
	elif corrupt_val > 0 or infuse_val > 0:
		_panel_style.border_color = Color(0.35, 0.95, 0.65, 1.0)
		_panel_style.set_border_width_all(3)
	else:
		_panel_style.border_color = Color(0.45, 0.48, 0.56, 1.0)
		_panel_style.set_border_width_all(2)


func set_selected(selected: bool) -> void:
	is_selected = selected
	offset_transform_enabled = true
	offset_transform_visual_only = false
	offset_transform_position = Vector2(0.0, -22.0) if selected else Vector2.ZERO
	if card != null:
		_apply_card_frame(_collect_card_tags(card))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			card_clicked.emit(self)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if card == null or card.creature_def == null:
		return null

	var preview := Label.new()
	preview.text = "%s (%d)" % [tr(card.creature_def.name_key), card.current_mana_cost]
	set_drag_preview(preview)

	return {
		"type": "hand_card",
		"hand_index": hand_index,
		"card": card
	}


func _get_int_prop(obj: Object, prop_name: String, default_val: int = 0) -> int:
	if obj == null:
		return default_val
	var raw: Variant = obj.get(prop_name)
	if raw == null:
		return default_val
	return int(raw)
