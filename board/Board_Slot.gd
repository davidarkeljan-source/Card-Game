class_name BoardSlot
extends PanelContainer

signal slot_clicked(slot: BoardSlot)
signal spell_button_clicked(slot: BoardSlot)
signal hand_card_dropped(hand_index: int, target_slot: int)
signal unit_attack_dropped(attacker_slot: int, target_slot: int)
signal unit_spell_dropped(caster_slot: int, target_slot: int)

const SLOT_SIZE := Vector2(128, 174)

const SCHOOL_COLORS: Dictionary = {
	CardDefinition.School.NONE: Color(0.22, 0.23, 0.27, 0.92),
	CardDefinition.School.DESTRUCTION: Color(0.42, 0.16, 0.16, 0.92),
	CardDefinition.School.WRATH: Color(0.45, 0.24, 0.12, 0.92),
	CardDefinition.School.LUST: Color(0.38, 0.16, 0.36, 0.92),
	CardDefinition.School.GREED: Color(0.40, 0.33, 0.12, 0.92),
	CardDefinition.School.GLUTTONY: Color(0.16, 0.36, 0.22, 0.92)
}

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

var slot_index: int = 0
var is_player_side: bool = true
var unit: CardInstance = null
var last_available_mana: int = 0
var is_highlighted: bool = false
var is_valid_drop_target: bool = false

@onready var info_label: Label = $Label

var _root_vbox: VBoxContainer
var _header_label: Label
var _art_panel: PanelContainer
var _traits_label: Label
var _status_label: Label
var _stats_row: HBoxContainer
var _atk_label: Label
var _hp_label: Label
var _spell_row: HBoxContainer
var spell_btn: Button
var _cd_wheel_rect: TextureRect
var _cd_wheel_tex: GradientTexture2D
var _cd_num_label: Label
var _frame_style: StyleBoxFlat
var _art_style: StyleBoxFlat


func _ready() -> void:
	custom_minimum_size = SLOT_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP

	if info_label != null:
		info_label.visible = false
		info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color(0.13, 0.14, 0.18, 0.94)
	_frame_style.border_width_left = 2
	_frame_style.border_width_top = 2
	_frame_style.border_width_right = 2
	_frame_style.border_width_bottom = 2
	_frame_style.border_color = Color(0.34, 0.37, 0.44, 0.85)
	_frame_style.corner_radius_top_left = 8
	_frame_style.corner_radius_top_right = 8
	_frame_style.corner_radius_bottom_left = 8
	_frame_style.corner_radius_bottom_right = 8
	_frame_style.content_margin_left = 5
	_frame_style.content_margin_top = 4
	_frame_style.content_margin_right = 5
	_frame_style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", _frame_style)

	_root_vbox = VBoxContainer.new()
	_root_vbox.add_theme_constant_override("separation", 3)
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_root_vbox)

	_header_label = Label.new()
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.clip_text = true
	_header_label.add_theme_font_size_override("font_size", 12)
	_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_header_label)

	_art_style = StyleBoxFlat.new()
	_art_style.bg_color = SCHOOL_COLORS[CardDefinition.School.NONE]
	_art_style.corner_radius_top_left = 5
	_art_style.corner_radius_top_right = 5
	_art_style.corner_radius_bottom_left = 5
	_art_style.corner_radius_bottom_right = 5
	_art_style.content_margin_left = 4
	_art_style.content_margin_top = 3
	_art_style.content_margin_right = 4
	_art_style.content_margin_bottom = 3

	_art_panel = PanelContainer.new()
	_art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_panel.add_theme_stylebox_override("panel", _art_style)
	_root_vbox.add_child(_art_panel)

	var art_vbox := VBoxContainer.new()
	art_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	art_vbox.add_theme_constant_override("separation", 2)
	art_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_panel.add_child(art_vbox)

	_traits_label = Label.new()
	_traits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_traits_label.add_theme_font_size_override("font_size", 11)
	_traits_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.72, 1.0))
	_traits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_traits_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_vbox.add_child(_status_label)

	_stats_row = HBoxContainer.new()
	_stats_row.add_theme_constant_override("separation", 4)
	_stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_row.visible = false
	_root_vbox.add_child(_stats_row)

	var atk_badge := PanelContainer.new()
	atk_badge.custom_minimum_size = Vector2(28, 22)
	atk_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atk_style := StyleBoxFlat.new()
	atk_style.bg_color = Color(0.68, 0.46, 0.12, 1.0)
	atk_style.border_color = Color(1.0, 0.82, 0.35, 1.0)
	atk_style.set_border_width_all(1)
	atk_style.set_corner_radius_all(6)
	atk_badge.add_theme_stylebox_override("panel", atk_style)
	_stats_row.add_child(atk_badge)

	_atk_label = Label.new()
	_atk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_atk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_atk_label.add_theme_font_size_override("font_size", 13)
	_atk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atk_badge.add_child(_atk_label)

	var stats_spacer := Control.new()
	stats_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_row.add_child(stats_spacer)

	var hp_badge := PanelContainer.new()
	hp_badge.custom_minimum_size = Vector2(28, 22)
	hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.66, 0.16, 0.18, 1.0)
	hp_style.border_color = Color(1.0, 0.55, 0.55, 1.0)
	hp_style.set_border_width_all(1)
	hp_style.set_corner_radius_all(6)
	hp_badge.add_theme_stylebox_override("panel", hp_style)
	_stats_row.add_child(hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_badge.add_child(_hp_label)

	_spell_row = HBoxContainer.new()
	_spell_row.add_theme_constant_override("separation", 3)
	_spell_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_spell_row.visible = false
	_root_vbox.add_child(_spell_row)

	spell_btn = Button.new()
	spell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_btn.custom_minimum_size = Vector2(0, 28)
	spell_btn.clip_text = true
	spell_btn.add_theme_font_size_override("font_size", 11)
	spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	spell_btn.pressed.connect(func() -> void:
		spell_button_clicked.emit(self)
	)
	spell_btn.set_drag_forwarding(_get_spell_drag_data, _can_drop_data, _drop_data)
	_spell_row.add_child(spell_btn)

	_cd_wheel_tex = GradientTexture2D.new()
	_cd_wheel_tex.width = 28
	_cd_wheel_tex.height = 28
	_cd_wheel_tex.fill = GradientTexture2D.FILL_CONIC
	_cd_wheel_tex.fill_from = Vector2(0.5, 0.5)
	_cd_wheel_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.25, 0.75, 1.0, 0.95))
	grad.set_color(1, Color(0.12, 0.14, 0.20, 0.90))
	_cd_wheel_tex.gradient = grad

	_cd_wheel_rect = TextureRect.new()
	_cd_wheel_rect.custom_minimum_size = Vector2(28, 28)
	_cd_wheel_rect.texture = _cd_wheel_tex
	_cd_wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cd_wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_rect.visible = false
	_spell_row.add_child(_cd_wheel_rect)

	_cd_num_label = Label.new()
	_cd_num_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cd_num_label.add_theme_font_size_override("font_size", 12)
	_cd_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_wheel_rect.add_child(_cd_num_label)

	tooltip_text = " "
	set_unit(unit, last_available_mana)


func set_unit(p_unit: CardInstance, available_mana: int = 0) -> void:
	unit = p_unit
	last_available_mana = available_mana

	if not is_node_ready():
		return

	if unit == null:
		is_highlighted = false
		is_valid_drop_target = false
		_header_label.text = tr("UI_SLOT_EMPTY")
		_traits_label.text = ""
		_status_label.text = ""
		_atk_label.text = ""
		_hp_label.text = ""
		_stats_row.visible = false
		_spell_row.visible = false
		_art_style.bg_color = Color(0.16, 0.17, 0.21, 0.65)
		_apply_frame_style()
		return

	var unit_name: String = tr(unit.creature_def.name_key) if unit.creature_def != null else "?"
	_header_label.text = "%s (%d)" % [unit_name, unit.turns_on_board]

	var school: CardDefinition.School = unit.creature_def.school if unit.creature_def != null else CardDefinition.School.NONE
	_art_style.bg_color = SCHOOL_COLORS.get(school, SCHOOL_COLORS[CardDefinition.School.NONE])

	var active_tags: Array[String] = _collect_active_tags(unit)
	var short_badges: Array[String] = TraitRegistry.format_short_badges(active_tags)
	_traits_label.text = " ".join(short_badges)

	var dormant_left: int = _get_dormant_turns(unit)
	if dormant_left > 0:
		_status_label.text = _safe_fmt("UI_STATUS_DORMANT", [dormant_left], "ZZZ (%d)" % dormant_left)
		_status_label.add_theme_color_override("font_color", Color(0.68, 0.76, 1.0, 1.0))
	elif unit.is_stunned:
		_status_label.text = tr("UI_STATUS_STUNNED")
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.52, 1.0))
	elif unit.actions_left > 0:
		_status_label.text = tr("UI_STATUS_READY")
		_status_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62, 1.0))
	else:
		_status_label.text = tr("UI_STATUS_WAIT")
		_status_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84, 1.0))

	_stats_row.visible = true
	_atk_label.text = str(unit.current_attack)
	_hp_label.text = str(unit.current_health)
	if unit.current_health < unit.max_health:
		_hp_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.78, 1.0))
	else:
		_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))

	if unit.bound_spell != null:
		_spell_row.visible = true
		var sp_name: String = tr(unit.bound_spell.name_key)
		var pwr: int = unit.get_bound_spell_power()
		if unit.spell_cooldown_left > 0:
			var turns_str: String = _safe_fmt(
				"PLURAL_TURNS",
				[unit.spell_cooldown_left],
				"%d" % unit.spell_cooldown_left,
				true
			)
			spell_btn.text = _safe_fmt("UI_SLOT_CD_BTN", [unit.spell_cooldown_left, sp_name], "[%d] %s" % [unit.spell_cooldown_left, sp_name])
			spell_btn.tooltip_text = _safe_fmt("UI_SLOT_CD_TIP", [sp_name, turns_str], "%s (%s)" % [sp_name, turns_str])
			spell_btn.disabled = true

			_cd_wheel_rect.visible = true
			_cd_num_label.text = str(unit.spell_cooldown_left)
			var max_cd: float = float(maxi(1, unit.bound_spell.cooldown_turns))
			var ratio: float = clampf(float(unit.spell_cooldown_left) / max_cd, 0.0, 1.0)
			var angle: float = ratio * TAU
			_cd_wheel_tex.fill_to = Vector2(0.5 + 0.5 * sin(angle), 0.5 - 0.5 * cos(angle))
		else:
			_cd_wheel_rect.visible = false
			spell_btn.text = _safe_fmt("UI_SLOT_SPELL_BTN", [unit.bound_spell.mana_cost, pwr, sp_name], "%d|%d %s" % [unit.bound_spell.mana_cost, pwr, sp_name])
			spell_btn.tooltip_text = _safe_fmt("UI_SLOT_SPELL_TIP", [sp_name, unit.bound_spell.mana_cost, pwr], "%s (%d / %d)" % [sp_name, unit.bound_spell.mana_cost, pwr])
			spell_btn.disabled = not (is_player_side and unit.can_cast_bound_spell(available_mana))
	else:
		_spell_row.visible = false
		_cd_wheel_rect.visible = false

	_apply_frame_style()


func set_highlighted(active: bool) -> void:
	is_highlighted = active
	_apply_frame_style()


func set_drop_target_highlight(active: bool) -> void:
	is_valid_drop_target = active
	_apply_frame_style()


func _apply_frame_style() -> void:
	if _frame_style == null:
		return

	if unit == null:
		if is_valid_drop_target:
			_frame_style.border_color = Color(0.32, 0.92, 0.88, 1.0)
			_frame_style.bg_color = Color(0.14, 0.24, 0.26, 0.94)
		else:
			_frame_style.border_color = Color(0.34, 0.37, 0.44, 0.72)
			_frame_style.bg_color = Color(0.12, 0.13, 0.17, 0.78)
		return

	_frame_style.bg_color = Color(0.14, 0.15, 0.20, 0.95)
	if is_highlighted:
		_frame_style.border_color = Color(1.0, 0.78, 0.28, 1.0)
	elif is_valid_drop_target:
		_frame_style.border_color = Color(0.28, 0.95, 0.88, 1.0)
	elif unit.has_divine_shield:
		_frame_style.border_color = Color(1.0, 0.88, 0.35, 1.0)
	elif unit.has_taunt():
		_frame_style.border_color = Color(0.45, 0.80, 1.0, 1.0)
	elif is_player_side and unit.actions_left > 0 and not unit.is_stunned and _get_dormant_turns(unit) <= 0:
		_frame_style.border_color = Color(0.42, 0.94, 0.54, 1.0)
	else:
		_frame_style.border_color = Color(0.38, 0.41, 0.48, 0.90)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null:
		return null
	if unit.actions_left <= 0 or unit.is_stunned or unit.current_attack <= 0 or _get_dormant_turns(unit) > 0:
		return null

	var preview := Label.new()
	preview.text = "%s (%d)" % [tr(unit.creature_def.name_key), unit.current_attack]
	set_drag_preview(preview)
	return {
		"type": "unit_attack",
		"attacker_slot": slot_index,
		"unit": unit
	}


func _get_spell_drag_data(_at_position: Vector2) -> Variant:
	if not is_player_side or unit == null or unit.bound_spell == null:
		return null
	if not unit.can_cast_bound_spell(last_available_mana):
		return null

	var preview := Label.new()
	preview.text = tr(unit.bound_spell.name_key)
	set_drag_preview(preview)
	return {
		"type": "unit_spell",
		"caster_slot": slot_index,
		"spell": unit.bound_spell,
		"caster": unit
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	var drag_type: String = str(d.get("type", ""))

	if drag_type == "hand_card" or drag_type == "card":
		if not is_player_side:
			return false
		if unit == null:
			return true
		var card_inst: CardInstance = d.get("card", null) as CardInstance
		if card_inst != null and card_inst.creature_def != null:
			var tags: Array[String] = card_inst.creature_def.tags
			return TraitRegistry.has_family(tags, "gluttony_absorb") or TraitRegistry.has_family(tags, "magnetic")
		return false

	if drag_type == "unit_attack":
		return (not is_player_side) and unit != null and not _is_unit_stealthed(unit)

	if drag_type == "unit_spell":
		if unit == null:
			return false
		var sp: SpellDefinition = d.get("spell", null) as SpellDefinition
		if sp == null:
			return false
		if not is_player_side and (_is_unit_stealthed(unit) or _has_tag(unit, "elusive")):
			return false
		match sp.target_type:
			SpellDefinition.TargetType.ENEMY_UNIT:
				return not is_player_side
			SpellDefinition.TargetType.ALLY_UNIT:
				return is_player_side
			SpellDefinition.TargetType.ANY_UNIT:
				return true
			_:
				return false

	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	var drag_type: String = str(d.get("type", ""))

	if drag_type == "hand_card" or drag_type == "card":
		var hand_idx: int = int(d.get("hand_index", -1))
		if hand_idx >= 0:
			hand_card_dropped.emit(hand_idx, slot_index)
	elif drag_type == "unit_attack":
		var atk_slot: int = int(d.get("attacker_slot", -1))
		if atk_slot >= 0:
			unit_attack_dropped.emit(atk_slot, slot_index)
	elif drag_type == "unit_spell":
		var caster_slot: int = int(d.get("caster_slot", -1))
		if caster_slot >= 0:
			unit_spell_dropped.emit(caster_slot, slot_index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(self)
			accept_event()


func _make_custom_tooltip(_for_text: String) -> Object:
	if unit == null or unit.creature_def == null:
		return null

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	var school_name: String = tr(SCHOOL_KEYS.get(unit.creature_def.school, "SCHOOL_NONE"))
	var title := Label.new()
	title.text = "%s (%s) — %d / %d (%d)" % [
		tr(unit.creature_def.name_key),
		school_name,
		unit.current_attack,
		unit.current_health,
		unit.max_health
	]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title)

	var active_tags: Array[String] = _collect_active_tags(unit)
	var descs: Array[String] = TraitRegistry.format_full_descriptions(active_tags)
	for desc in descs:
		var lbl := Label.new()
		lbl.text = "• " + desc
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(260, 0)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl)

	if unit.bound_spell != null:
		var sp_lbl := Label.new()
		sp_lbl.text = "%s (%d | %d)" % [
			tr(unit.bound_spell.name_key),
			unit.bound_spell.mana_cost,
			unit.get_bound_spell_power()
		]
		sp_lbl.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0, 1.0))
		sp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(sp_lbl)

	return panel


static func _is_unit_stealthed(u: CardInstance) -> bool:
	if u == null:
		return false
	return u.has_stealth


static func _has_tag(u: CardInstance, tag_name: String) -> bool:
	if u == null:
		return false
	if u.creature_def != null and u.creature_def.tags.has(tag_name):
		return true
	var dyn_tags: Variant = u.get("active_tags")
	if typeof(dyn_tags) == TYPE_ARRAY:
		return (dyn_tags as Array).has(tag_name)
	return false


static func _get_dormant_turns(u: CardInstance) -> int:
	if u == null:
		return 0
	var val: Variant = u.get("dormant_turns_left")
	return int(val) if typeof(val) == TYPE_INT else 0


static func _collect_active_tags(u: CardInstance) -> Array[String]:
	var out: Array[String] = []
	if u == null:
		return out
	if u.creature_def != null:
		for t in u.creature_def.tags:
			if t == "divine_shield" and not u.has_divine_shield:
				continue
			if t == "stealth" and not u.has_stealth:
				continue
			if not out.has(t):
				out.append(t)
	var dyn_tags: Variant = u.get("active_tags")
	if typeof(dyn_tags) == TYPE_ARRAY:
		for raw_t in (dyn_tags as Array):
			var t_str: String = str(raw_t)
			if t_str == "divine_shield" and not u.has_divine_shield:
				continue
			if t_str == "stealth" and not u.has_stealth:
				continue
			if not out.has(t_str):
				out.append(t_str)
	if u.has_divine_shield and not out.has("divine_shield"):
		out.append("divine_shield")
	return out


func _safe_fmt(key: String, args: Array, fallback: String, use_plural: bool = false) -> String:
	var tmpl: String = tr_n(key, key, int(args[0])) if (use_plural and not args.is_empty()) else tr(key)
	if tmpl == key or not tmpl.contains("%"):
		return fallback
	return tmpl % args
