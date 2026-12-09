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
	CardDefinition.School.NONE: Color(0.32, 0.34, 0.38, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.68, 0.22, 0.18, 1.0),
	CardDefinition.School.WRATH: Color(0.72, 0.34, 0.12, 1.0),
	CardDefinition.School.LUST: Color(0.62, 0.22, 0.52, 1.0),
	CardDefinition.School.GREED: Color(0.66, 0.52, 0.14, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.22, 0.52, 0.32, 1.0)
}

var hand_index: int = 0
var card: CardInstance = null
var is_selected: bool = false

var _ui_built: bool = false
var _panel_style: StyleBoxFlat
var _art_style: StyleBoxFlat
var _mana_label: Label
var _name_label: Label
var _school_label: Label
var _traits_label: Label
var _spell_label: Label
var _atk_label: Label
var _hp_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(124, 174)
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
	_panel_style.bg_color = Color(0.14, 0.15, 0.18, 0.98)
	_panel_style.border_color = Color(0.45, 0.48, 0.55, 1.0)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	_panel_style.content_margin_left = 5
	_panel_style.content_margin_right = 5
	_panel_style.content_margin_top = 5
	_panel_style.content_margin_bottom = 5
	add_theme_stylebox_override("panel", _panel_style)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 4)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# Верхняя строка: кристалл маны + имя существа
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 4)
	header_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(header_hbox)

	var mana_badge := PanelContainer.new()
	mana_badge.custom_minimum_size = Vector2(24, 24)
	mana_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mana_style := StyleBoxFlat.new()
	mana_style.bg_color = Color(0.14, 0.42, 0.78, 1.0)
	mana_style.border_color = Color(0.55, 0.82, 1.0, 1.0)
	mana_style.set_border_width_all(1)
	mana_style.set_corner_radius_all(12)
	mana_badge.add_theme_stylebox_override("panel", mana_style)
	header_hbox.add_child(mana_badge)

	_mana_label = Label.new()
	_mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mana_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mana_label.add_theme_font_size_override("font_size", 13)
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mana_badge.add_child(_mana_label)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hbox.add_child(_name_label)

	# Центральный блок школы и свойств
	var art_panel := PanelContainer.new()
	art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_style = StyleBoxFlat.new()
	_art_style.bg_color = Color(0.25, 0.27, 0.32, 1.0)
	_art_style.set_corner_radius_all(6)
	_art_style.content_margin_left = 4
	_art_style.content_margin_right = 4
	_art_style.content_margin_top = 4
	_art_style.content_margin_bottom = 4
	art_panel.add_theme_stylebox_override("panel", _art_style)
	root_vbox.add_child(art_panel)

	var art_vbox := VBoxContainer.new()
	art_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	art_vbox.add_theme_constant_override("separation", 2)
	art_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_child(art_vbox)

	_school_label = Label.new()
	_school_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_school_label.clip_text = true
	_school_label.add_theme_font_size_override("font_size", 11)
	_school_label.modulate = Color(0.95, 0.95, 0.98, 0.95)
	_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_school_label)

	_traits_label = Label.new()
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.clip_text = true
	_traits_label.add_theme_font_size_override("font_size", 11)
	_traits_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_traits_label)

	# Строка привязанного заклинания
	_spell_label = Label.new()
	_spell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spell_label.clip_text = true
	_spell_label.add_theme_font_size_override("font_size", 10)
	_spell_label.modulate = Color(0.75, 0.88, 1.0, 1.0)
	_spell_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(_spell_label)

	# Нижняя строка: жетоны Атаки и Здоровья
	var stats_hbox := HBoxContainer.new()
	stats_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(stats_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(28, 24)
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
	_atk_label.add_theme_font_size_override("font_size", 13)
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_hbox.add_child(spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(28, 24)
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
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_badge.add_child(_hp_label)


func setup_card(p_index: int, p_card: CardInstance) -> void:
	_ensure_ui()
	hand_index = p_index
	card = p_card
	if card == null or card.creature_def == null:
		return

	var school: CardDefinition.School = card.creature_def.school
	var school_color: Color = SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE])
	_art_style.bg_color = school_color

	_mana_label.text = str(card.current_mana_cost)
	_name_label.text = tr(card.creature_def.name_key)
	_school_label.text = tr(SCHOOL_KEYS.get(school, "SCHOOL_NONE"))

	var short_tags: Array[String] = []
	for t in card.creature_def.tags:
		match t:
			"divine_shield":
				short_tags.append(tr("TAG_SHORT_SHIELD"))
			"taunt":
				short_tags.append(tr("TAG_SHORT_TAUNT"))
			"lifesteal":
				short_tags.append(tr("TAG_SHORT_LIFESTEAL"))
			"deathrattle_draw":
				short_tags.append(tr("TAG_SHORT_DEATHRATTLE"))
	_traits_label.text = " ".join(short_tags)
	_traits_label.visible = not short_tags.is_empty()

	if card.bound_spell != null:
		_spell_label.text = "%s (%d)" % [tr(card.bound_spell.name_key), card.bound_spell.mana_cost]
	else:
		_spell_label.text = "-"

	_atk_label.text = str(card.current_attack)
	_hp_label.text = str(card.current_health)
	_update_border_style()


func set_selected(selected: bool) -> void:
	_ensure_ui()
	is_selected = selected
	offset_transform_enabled = true
	offset_transform_visual_only = false
	offset_transform_position = Vector2(0.0, -24.0) if selected else Vector2.ZERO
	_update_border_style()


func _update_border_style() -> void:
	if _panel_style == null:
		return
	if is_selected:
		_panel_style.border_color = Color(1.0, 0.85, 0.25, 1.0)
		_panel_style.set_border_width_all(3)
	else:
		_panel_style.border_color = Color(0.45, 0.48, 0.55, 1.0)
		_panel_style.set_border_width_all(2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			card_clicked.emit(self)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if card == null or card.creature_def == null:
		return null
	var preview := PanelContainer.new()
	var prev_style := StyleBoxFlat.new()
	prev_style.bg_color = Color(0.18, 0.22, 0.28, 0.9)
	prev_style.border_color = Color(1.0, 0.85, 0.3, 1.0)
	prev_style.set_border_width_all(2)
	prev_style.set_corner_radius_all(6)
	prev_style.set_content_margin_all(6)
	preview.add_theme_stylebox_override("panel", prev_style)

	var lbl := Label.new()
	lbl.text = "%s [%d]" % [tr(card.creature_def.name_key), card.current_mana_cost]
	preview.add_child(lbl)
	set_drag_preview(preview)

	return {
		"type": "hand_card",
		"hand_index": hand_index,
		"card": card
	}
