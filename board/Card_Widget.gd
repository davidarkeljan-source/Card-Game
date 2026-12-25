class_name CardWidget
extends PanelContainer

signal card_clicked(widget: CardWidget)
signal card_double_clicked(widget: CardWidget)

const CARD_ART_DIR: String = "res://assets/cards/"
const ART_EXTENSIONS: Array[String] = ["png", "webp", "jpg"]

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

const SCHOOL_ART_TINTS: Dictionary = {
	CardDefinition.School.NONE: Color(0.76, 0.75, 0.72, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.84, 0.62, 0.58, 1.0),
	CardDefinition.School.WRATH: Color(0.86, 0.68, 0.54, 1.0),
	CardDefinition.School.LUST: Color(0.82, 0.62, 0.76, 1.0),
	CardDefinition.School.GREED: Color(0.86, 0.78, 0.56, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.62, 0.78, 0.66, 1.0)
}

static var _art_cache: Dictionary = {}

var hand_index: int = 0
var card: CardInstance = null
var is_selected: bool = false

var _fan_offset: Vector2 = Vector2.ZERO
var _fan_rotation: float = 0.0

var _ui_built: bool = false
var _panel_style: StyleBoxFlat
var _art_placeholder: ColorRect
var _art_texture: TextureRect
var _mana_label: Label
var _name_label: Label
var _school_label: Label
var _traits_label: Label
var _spell_panel: PanelContainer
var _spell_label: Label
var _atk_label: Label
var _hp_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(190, 278)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	call_deferred("_apply_transform")


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	var legacy_label: Node = get_node_or_null("Label")
	if legacy_label is Control:
		(legacy_label as Control).visible = false
		(legacy_label as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.95, 0.93, 0.87, 1.0)
	_panel_style.border_color = Color(0.22, 0.17, 0.12, 1.0)
	_panel_style.set_border_width_all(3)
	_panel_style.set_corner_radius_all(10)
	_panel_style.content_margin_left = 7
	_panel_style.content_margin_right = 7
	_panel_style.content_margin_top = 7
	_panel_style.content_margin_bottom = 7
	add_theme_stylebox_override("panel", _panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	# 1. Верхняя полоса: мана слева + название по центру
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 6)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_hbox)

	var mana_badge := PanelContainer.new()
	mana_badge.custom_minimum_size = Vector2(34, 34)
	mana_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mana_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mana_style := StyleBoxFlat.new()
	mana_style.bg_color = Color(0.11, 0.45, 0.84, 1.0)
	mana_style.border_color = Color(0.04, 0.12, 0.28, 1.0)
	mana_style.set_border_width_all(2)
	mana_style.set_corner_radius_all(6)
	mana_badge.add_theme_stylebox_override("panel", mana_style)
	top_hbox.add_child(mana_badge)

	_mana_label = Label.new()
	_mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mana_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mana_label.add_theme_font_size_override("font_size", 18)
	_mana_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mana_badge.add_child(_mana_label)

	var title_box := PanelContainer.new()
	title_box.custom_minimum_size = Vector2(0, 34)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_style := StyleBoxFlat.new()
	title_style.bg_color = Color(0.98, 0.96, 0.91, 0.95)
	title_style.border_color = Color(0.32, 0.25, 0.18, 1.0)
	title_style.set_border_width_all(2)
	title_style.set_corner_radius_all(6)
	title_style.content_margin_left = 4
	title_style.content_margin_right = 4
	title_box.add_theme_stylebox_override("panel", title_style)
	top_hbox.add_child(title_box)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_label.clip_text = false
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_constant_override("line_spacing", -4)
	_name_label.add_theme_color_override("font_color", Color(0.14, 0.12, 0.09, 1.0))
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_name_label)

	# 2. Место под иллюстрацию + плашка школы поверх нижней границы рамки арта
	var art_wrapper := Control.new()
	art_wrapper.custom_minimum_size = Vector2(0, 108)
	art_wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(art_wrapper)

	var art_frame := PanelContainer.new()
	art_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_frame.offset_bottom = -8
	art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_style := StyleBoxFlat.new()
	art_style.bg_color = Color(0.82, 0.78, 0.70, 1.0)
	art_style.border_color = Color(0.26, 0.20, 0.14, 1.0)
	art_style.set_border_width_all(2)
	art_style.set_corner_radius_all(6)
	art_frame.add_theme_stylebox_override("panel", art_style)
	art_wrapper.add_child(art_frame)

	_art_placeholder = ColorRect.new()
	_art_placeholder.color = SCHOOL_ART_TINTS[CardDefinition.School.NONE]
	_art_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(_art_placeholder)

	_art_texture = TextureRect.new()
	_art_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_texture.visible = false
	_art_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(_art_texture)

	var school_center := CenterContainer.new()
	school_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	school_center.offset_top = -22
	school_center.offset_bottom = 0
	school_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrapper.add_child(school_center)

	var school_badge := PanelContainer.new()
	school_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var school_style := StyleBoxFlat.new()
	school_style.bg_color = Color(0.93, 0.87, 0.71, 1.0)
	school_style.border_color = Color(0.26, 0.20, 0.14, 1.0)
	school_style.set_border_width_all(2)
	school_style.set_corner_radius_all(4)
	school_style.content_margin_left = 10
	school_style.content_margin_right = 10
	school_style.content_margin_top = 1
	school_style.content_margin_bottom = 1
	school_badge.add_theme_stylebox_override("panel", school_style)
	school_center.add_child(school_badge)

	_school_label = Label.new()
	_school_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_school_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_school_label.add_theme_font_size_override("font_size", 12)
	_school_label.add_theme_color_override("font_color", Color(0.16, 0.13, 0.09, 1.0))
	_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	school_badge.add_child(_school_label)

	# 3. Блок описания способностей / свойств
	var traits_panel := PanelContainer.new()
	traits_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	traits_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var traits_style := StyleBoxFlat.new()
	traits_style.bg_color = Color(0.98, 0.97, 0.94, 0.96)
	traits_style.border_color = Color(0.32, 0.25, 0.18, 1.0)
	traits_style.set_border_width_all(2)
	traits_style.set_corner_radius_all(6)
	traits_style.content_margin_left = 5
	traits_style.content_margin_right = 5
	traits_style.content_margin_top = 3
	traits_style.content_margin_bottom = 3
	traits_panel.add_theme_stylebox_override("panel", traits_style)
	vbox.add_child(traits_panel)

	_traits_label = Label.new()
	_traits_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.clip_text = false
	_traits_label.add_theme_font_size_override("font_size", 12)
	_traits_label.add_theme_constant_override("line_spacing", -4)
	_traits_label.add_theme_color_override("font_color", Color(0.16, 0.14, 0.11, 1.0))
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	traits_panel.add_child(_traits_label)

	# 4. Нижний ряд: Атака | Заклинание | Здоровье
	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.add_theme_constant_override("separation", 5)
	bottom_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bottom_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(34, 34)
	atk_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.93, 0.68, 0.12, 1.0)
	atk_style.border_color = Color(0.34, 0.20, 0.02, 1.0)
	atk_style.set_border_width_all(2)
	atk_style.set_corner_radius_all(6)
	atk_badge.add_theme_stylebox_override("panel", atk_style)
	bottom_hbox.add_child(atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 18)
	_atk_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var spell_slot := Control.new()
	spell_slot.custom_minimum_size = Vector2(0, 34)
	spell_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_hbox.add_child(spell_slot)

	_spell_panel = PanelContainer.new()
	_spell_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spell_style := StyleBoxFlat.new()
	spell_style.bg_color = Color(0.09, 0.15, 0.38, 1.0)
	spell_style.border_color = Color(0.03, 0.06, 0.18, 1.0)
	spell_style.set_border_width_all(2)
	spell_style.set_corner_radius_all(6)
	spell_style.content_margin_left = 3
	spell_style.content_margin_right = 3
	spell_style.content_margin_top = 1
	spell_style.content_margin_bottom = 1
	_spell_panel.add_theme_stylebox_override("panel", spell_style)
	spell_slot.add_child(_spell_panel)

	_spell_label = Label.new()
	_spell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spell_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spell_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spell_label.max_lines_visible = 2
	_spell_label.clip_text = false
	_spell_label.add_theme_font_size_override("font_size", 11)
	_spell_label.add_theme_constant_override("line_spacing", -4)
	_spell_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_spell_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_panel.add_child(_spell_label)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(34, 34)
	hp_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.80, 0.18, 0.18, 1.0)
	hp_style.border_color = Color(0.28, 0.04, 0.04, 1.0)
	hp_style.set_border_width_all(2)
	hp_style.set_corner_radius_all(6)
	hp_badge.add_theme_stylebox_override("panel", hp_style)
	bottom_hbox.add_child(hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 18)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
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
	_art_placeholder.color = SCHOOL_ART_TINTS.get(school, SCHOOL_ART_TINTS[CardDefinition.School.NONE])

	var art_tex: Texture2D = _resolve_card_texture(card.creature_def)
	if art_tex != null:
		_art_texture.texture = art_tex
		_art_texture.visible = true
		_art_placeholder.visible = false
	else:
		_art_texture.texture = null
		_art_texture.visible = false
		_art_placeholder.visible = true

	var unit_name: String = tr(card.creature_def.name_key)
	_mana_label.text = str(card.current_mana_cost)
	_name_label.text = unit_name
	_name_label.add_theme_font_size_override("font_size", 11 if unit_name.length() > 14 else 13)
	_school_label.text = tr(SCHOOL_KEYS.get(school, "SCHOOL_NONE"))

	var tags: Array[String] = TraitRegistry.collect_unit_tags(card)
	var trait_lines: Array[String] = TraitRegistry.format_card_trait_lines(card)
	_traits_label.text = "\n".join(trait_lines) if not trait_lines.is_empty() else ""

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
	var tooltip_traits: Array[String] = TraitRegistry.format_tooltip_lines(tags, card)
	for line in tooltip_traits:
		tip_lines.append("• " + line)
	if spell_tip_line != "":
		tip_lines.append(spell_tip_line)
	tooltip_text = "\n".join(tip_lines)

	_apply_card_frame(tags)


static func _resolve_card_texture(def: CardDefinition) -> Texture2D:
	if def == null:
		return null
	var cache_key: String = "%s|%s" % [def.id, def.art_path]
	if _art_cache.has(cache_key):
		return _art_cache[cache_key] as Texture2D

	var resolved: Texture2D = null
	if def.art_path != "" and ResourceLoader.exists(def.art_path):
		resolved = load(def.art_path) as Texture2D

	if resolved == null and def.id != "":
		for ext in ART_EXTENSIONS:
			var candidate: String = "%s%s.%s" % [CARD_ART_DIR, def.id, ext]
			if ResourceLoader.exists(candidate):
				resolved = load(candidate) as Texture2D
				break

	_art_cache[cache_key] = resolved
	return resolved


func _format_compact_spell(spell_name: String, mana_cost: int) -> String:
	var base_fmt: String = tr("UI_CARD_SPELL_LINE")
	var compact_fmt: String = base_fmt.get_slice(":", 1).strip_edges() if base_fmt.contains(":") else "%s (%d)"
	if compact_fmt.count("%") == 2:
		return "✦ " + (compact_fmt % [spell_name, mana_cost])
	return "✦ %s (%d)" % [spell_name, mana_cost]


func _apply_card_frame(tags: Array[String]) -> void:
	if _panel_style == null:
		return
	if is_selected:
		_panel_style.border_color = Color(1.0, 0.78, 0.18, 1.0)
		_panel_style.set_border_width_all(4)
		return
	var is_corrupted_card: bool = card != null and card.is_corrupted
	var is_infused_card: bool = card != null and (card.is_infused or card.infuse_progress > 0)
	if TraitRegistry.has_family(tags, "abyssal_curse"):
		_panel_style.border_color = Color(0.86, 0.20, 0.44, 1.0)
		_panel_style.set_border_width_all(4)
	elif is_corrupted_card or is_infused_card:
		_panel_style.border_color = Color(0.22, 0.82, 0.52, 1.0)
		_panel_style.set_border_width_all(4)
	else:
		_panel_style.border_color = Color(0.22, 0.17, 0.12, 1.0)
		_panel_style.set_border_width_all(3)


func set_fan_transform(offset: Vector2, rot_rad: float) -> void:
	_fan_offset = offset
	_fan_rotation = rot_rad
	_apply_transform()


func set_selected(selected: bool) -> void:
	is_selected = selected
	_apply_transform()
	if card != null:
		_apply_card_frame(TraitRegistry.collect_unit_tags(card))


func _apply_transform() -> void:
	var base_sz: Vector2 = size if size.x > 1.0 else custom_minimum_size
	pivot_offset = Vector2(base_sz.x * 0.5, base_sz.y)
	offset_transform_enabled = true
	offset_transform_visual_only = false
	if is_selected:
		offset_transform_position = Vector2(0.0, -40.0)
		offset_transform_rotation = 0.0
	else:
		offset_transform_position = _fan_offset
		offset_transform_rotation = _fan_rotation


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if mb.double_click:
				card_double_clicked.emit(self)
			else:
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
