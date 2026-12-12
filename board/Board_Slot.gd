class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal spell_button_clicked(slot: BoardSlot)
signal hand_card_dropped(hand_index: int, target_slot_index: int)
signal unit_attack_dropped(attacker_slot_index: int, target_slot_index: int)
signal unit_spell_dropped(caster_slot_index: int, target_slot_index: int)

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.24, 0.26, 0.30, 1.0),
	CardDefinition.School.DESTRUCTION: Color(0.58, 0.18, 0.15, 1.0),
	CardDefinition.School.WRATH: Color(0.62, 0.28, 0.10, 1.0),
	CardDefinition.School.LUST: Color(0.54, 0.18, 0.44, 1.0),
	CardDefinition.School.GREED: Color(0.56, 0.44, 0.12, 1.0),
	CardDefinition.School.GLUTTONY: Color(0.18, 0.44, 0.26, 1.0)
}

const SHORT_TAG_KEYS: Dictionary = {
	"divine_shield": "TAG_SHORT_SHIELD",
	"taunt": "TAG_SHORT_TAUNT",
	"deathrattle_draw": "TAG_SHORT_DEATHRATTLE",
	"lifesteal": "TAG_SHORT_LIFESTEAL",
	"poisonous": "TAG_SHORT_POISON",
	"rush_attack": "TAG_SHORT_RUSH_ATK",
	"rush_spell": "TAG_SHORT_RUSH_SPELL",
	"quickcast": "TAG_SHORT_RUSH_SPELL",
	"charge": "TAG_SHORT_CHARGE",
	"stealth": "TAG_SHORT_STEALTH",
	"cleave": "TAG_SHORT_CLEAVE",
	"adjacent_buff": "TAG_SHORT_ADJ_BUFF",
	"enrage_aura": "TAG_SHORT_ENRAGE",
	"damage_grow": "TAG_SHORT_ENRAGE",
	"frenzy": "TAG_SHORT_FRENZY",
	"honorable_kill": "TAG_SHORT_HONORABLE",
	"overkill": "TAG_SHORT_OVERKILL",
	"overheal": "TAG_SHORT_OVERHEAL",
	"stat_swap": "TAG_SHORT_STAT_SWAP",
	"mirror_copy": "TAG_SHORT_MIRROR",
	"sacrifice_buff": "TAG_SHORT_SACRIFICE",
	"devour_weaker": "TAG_SHORT_DEVOUR",
	"death_buff_board": "TAG_SHORT_DEATH_BUFF",
	"gluttony_absorb": "TAG_SHORT_ABSORB",
	"magnetic": "TAG_SHORT_ABSORB",
	"dormant": "TAG_SHORT_DORMANT",
	"lucifer_absorb": "TAG_SHORT_LUCIFER",
	"phoenix_rebirth": "TAG_SHORT_PHOENIX",
	"fire_mage_charge": "TAG_SHORT_FIRE_MAGE",
	"combo": "TAG_SHORT_COMBO",
	"finale": "TAG_SHORT_FINALE",
	"overload": "TAG_SHORT_OVERLOAD",
	"unlock_mana": "TAG_SHORT_UNLOCK_MANA",
	"future_mana": "TAG_SHORT_INVEST",
	"manathirst": "TAG_SHORT_MANATHIRST",
	"abyssal_curse": "TAG_SHORT_CURSE",
	"cast_when_drawn": "TAG_SHORT_TRAP",
	"corrupt": "TAG_SHORT_CORRUPT",
	"infuse": "TAG_SHORT_INFUSE"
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
var _turns_label: Label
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

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.13, 0.15, 0.18, 0.92)
	_panel_style.border_color = Color(0.35, 0.38, 0.44, 0.85)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	_panel_style.content_margin_left = 5
	_panel_style.content_margin_right = 5
	_panel_style.content_margin_top = 4
	_panel_style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", _panel_style)

	_empty_label = Label.new()
	_empty_label.text = tr("UI_SLOT_EMPTY")
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.modulate = Color(0.65, 0.68, 0.72, 0.65)
	_empty_label.add_theme_font_size_override("font_size", 12)
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_empty_label)

	_content_vbox = VBoxContainer.new()
	_content_vbox.add_theme_constant_override("separation", 3)
	_content_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_vbox.visible = false
	add_child(_content_vbox)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 3)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(top_hbox)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(_name_label)

	_turns_label = Label.new()
	_turns_label.add_theme_font_size_override("font_size", 11)
	_turns_label.modulate = Color(0.75, 0.85, 0.95, 0.9)
	_turns_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(_turns_label)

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

	var art_vbox := VBoxContainer.new()
	art_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	art_vbox.add_theme_constant_override("separation", 2)
	art_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_child(art_vbox)

	_traits_label = Label.new()
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.clip_text = true
	_traits_label.add_theme_font_size_override("font_size", 10)
	_traits_label.modulate = Color(1.0, 0.92, 0.55, 1.0)
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_traits_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_status_label)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(stats_hbox)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(28, 22)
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

	var stats_spacer := Control.new()
	stats_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_hbox.add_child(stats_spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(28, 22)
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

	var spell_hbox := HBoxContainer.new()
	spell_hbox.add_theme_constant_override("separation", 3)
	spell_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_content_vbox.add_child(spell_hbox)

	spell_btn = Button.new()
	spell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_btn.custom_minimum_size = Vector2(0, 30)
	spell_btn.clip_text = true
	spell_btn.add_theme_font_size_override("font_size", 11)
	spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	spell_btn.visible = false
	spell_btn.pressed.connect(func() -> void:
		spell_button_clicked.emit(self)
	)
	spell_btn.set_drag_forwarding(_get_spell_drag_data, Callable(), Callable())
	spell_hbox.add_child(spell_btn)

	_cd_container = Control.new()
	_cd_container.custom_minimum_size = Vector2(26, 26)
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
	_cd_num_label.add_theme_font_size_override("font_size", 12)
	_cd_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_container.add_child(_cd_num_label)


func set_unit(p_unit: CardInstance, available_mana: int = 0) -> void:
	_ensure_ui()
	unit = p_unit
	last_available_mana = available_mana

	if unit == null or unit.creature_def == null:
		is_highlighted = false
		is_valid_drop_target = false
		modulate = Color.WHITE
		_empty_label.visible = true
		_empty_label.text = tr("UI_SLOT_EMPTY")
		_content_vbox.visible = false
		_traits_label.text = ""
		spell_btn.visible = false
		_cd_container.visible = false
		_apply_frame_style()
		return

	_empty_label.visible = false
	_content_vbox.visible = true

	var school: CardDefinition.School = unit.creature_def.school
	_art_style.bg_color = SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE])

	_name_label.text = tr(unit.creature_def.name_key)
	_turns_label.text = "%dt" % unit.turns_on_board

	var dormant_left: int = int(unit.get("dormant_turns_left"))
	var is_stealthed: bool = _is_unit_stealthed(unit)

	if dormant_left > 0:
		_status_label.text = tr("UI_STATUS_DORMANT") % dormant_left
		_status_label.modulate = Color(0.55, 0.80, 1.0, 1.0)
	elif unit.is_stunned:
		_status_label.text = tr("UI_STATUS_STUNNED")
		_status_label.modulate = Color(1.0, 0.45, 0.45, 1.0)
	elif is_stealthed:
		_status_label.text = tr("UI_STATUS_STEALTH")
		_status_label.modulate = Color(0.84, 0.68, 1.0, 1.0)
	elif unit.actions_left > 0:
		_status_label.text = tr("UI_STATUS_READY")
		_status_label.modulate = Color(0.65, 1.0, 0.72, 1.0)
	else:
		_status_label.text = tr("UI_STATUS_WAIT")
		_status_label.modulate = Color(0.86, 0.90, 0.96, 1.0)

	modulate.a = 0.68 if is_stealthed else 1.0

	var badges: Array[String] = _format_short_badges(unit)
	_traits_label.text = " ".join(badges)
	_traits_label.visible = not badges.is_empty()

	_atk_label.text = str(unit.current_attack)
	_hp_label.text = str(unit.current_health)

	if unit.bound_spell != null:
		spell_btn.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		var can_cast_now: bool = is_player_side and dormant_left <= 0 and _can_unit_cast_spell(unit, available_mana)
		if unit.spell_cooldown_left > 0:
			var turns_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", unit.spell_cooldown_left) % unit.spell_cooldown_left
			spell_btn.text = tr("UI_SLOT_CD_BTN") % [unit.spell_cooldown_left, sp_name]
			spell_btn.tooltip_text = tr("UI_SLOT_CD_TIP") % [sp_name, turns_str]
			spell_btn.disabled = true
			_update_conic_cooldown(unit.spell_cooldown_left, unit.bound_spell.cooldown_turns)
		else:
			spell_btn.text = tr("UI_SLOT_SPELL_BTN") % [unit.bound_spell.mana_cost, pwr, sp_name]
			spell_btn.tooltip_text = tr("UI_SLOT_SPELL_TIP") % [sp_name, unit.bound_spell.mana_cost, pwr]
			spell_btn.disabled = not can_cast_now
			_cd_container.visible = false
	else:
		spell_btn.visible = false
		_cd_container.visible = false

	_apply_frame_style()


func _can_unit_cast_spell(u: CardInstance, available_mana: int) -> bool:
	if not u.can_cast_bound_spell(available_mana):
		return false
	if u.turns_on_board >= 1:
		return true
	var tags: Array[String] = collect_unit_tags(u)
	return tags.has("rush_spell") or tags.has("quickcast")


static func _is_unit_stealthed(u: CardInstance) -> bool:
	if u == null:
		return false
	var st_prop: Variant = u.get("is_stealthed")
	if st_prop != null:
		return bool(st_prop)
	return collect_unit_tags(u).has("stealth")


static func collect_unit_tags(u: CardInstance) -> Array[String]:
	var result: Array[String] = []
	if u == null:
		return result
	var st_prop: Variant = u.get("is_stealthed")
	var stealth_active: bool = bool(st_prop) if st_prop != null else true
	var dormant_left: int = int(u.get("dormant_turns_left"))

	if u.creature_def != null:
		for raw in u.creature_def.tags:
			_append_filtered_tag(result, str(raw), u.has_divine_shield, stealth_active, dormant_left)
		for raw_a in u.creature_def.ability_ids:
			_append_filtered_tag(result, str(raw_a), u.has_divine_shield, stealth_active, dormant_left)

	var extra: Variant = u.get("active_tags")
	if extra is Array:
		for raw_e in extra:
			_append_filtered_tag(result, str(raw_e), u.has_divine_shield, stealth_active, dormant_left)

	if u.has_divine_shield and not result.has("divine_shield"):
		result.append("divine_shield")
	return result


static func _append_filtered_tag(out: Array[String], tag_str: String, shield_ok: bool, stealth_ok: bool, dormant_left: int) -> void:
	if tag_str == "":
		return
	var base: String = tag_str.get_slice(":", 0)
	if base == "divine_shield" and not shield_ok:
		return
	if base == "stealth" and not stealth_ok:
		return
	if base == "dormant" and dormant_left <= 0:
		return
	if not out.has(tag_str):
		out.append(tag_str)


func _format_short_badges(u: CardInstance) -> Array[String]:
	var badges: Array[String] = []
	var tags: Array[String] = collect_unit_tags(u)
	var dormant_left: int = int(u.get("dormant_turns_left"))
	for raw in tags:
		var base: String = raw.get_slice(":", 0)
		var param: String = raw.get_slice(":", 1) if raw.contains(":") else ""
		if base == "dormant" and dormant_left > 0:
			param = str(dormant_left)
		var key: String = SHORT_TAG_KEYS.get(base, "")
		if key == "":
			continue
		var txt: String = tr(key)
		if txt.contains("%s"):
			txt = txt % param
		if not badges.has(txt):
			badges.append(txt)
	return badges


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

	var tags: Array[String] = collect_unit_tags(unit)
	var dormant_left: int = int(unit.get("dormant_turns_left"))

	if dormant_left > 0:
		_panel_style.bg_color = Color(0.11, 0.15, 0.22, 0.94)
		_panel_style.border_color = Color(0.45, 0.68, 0.95, 1.0)
		_panel_style.set_border_width_all(2)
		return

	_panel_style.bg_color = Color(0.14, 0.16, 0.20, 0.96)
	if unit.has_divine_shield:
		_panel_style.border_color = Color(1.0, 0.88, 0.35, 1.0)
		_panel_style.set_border_width_all(3)
	elif unit.has_taunt():
		_panel_style.border_color = Color(0.45, 0.78, 1.0, 1.0)
		_panel_style.set_border_width_all(3)
	elif _is_unit_stealthed(unit):
		_panel_style.border_color = Color(0.72, 0.48, 0.95, 1.0)
		_panel_style.set_border_width_all(3)
	elif tags.has("poisonous"):
		_panel_style.border_color = Color(0.42, 0.95, 0.36, 1.0)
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
	if unit.actions_left <= 0 or unit.is_stunned or int(unit.get("dormant_turns_left")) > 0:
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
	if int(unit.get("dormant_turns_left")) > 0 or not _can_unit_cast_spell(unit, last_available_mana):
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
		var dragged_card: Variant = d.get("card")
		if dragged_card is CardInstance:
			var d_tags: Array[String] = collect_unit_tags(dragged_card as CardInstance)
			return d_tags.has("gluttony_absorb") or d_tags.has("magnetic")
		return false
	if drag_type == "board_attack":
		return not is_player_side and unit != null and int(unit.get("dormant_turns_left")) <= 0
	if drag_type == "unit_spell":
		if unit == null or int(unit.get("dormant_turns_left")) > 0:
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
