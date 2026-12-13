class_name CardInspectPopup
extends ColorRect

const SCHOOL_KEYS: Dictionary = {
	CardDefinition.School.NONE: "SCHOOL_NONE",
	CardDefinition.School.DESTRUCTION: "SCHOOL_DESTRUCTION",
	CardDefinition.School.WRATH: "SCHOOL_WRATH",
	CardDefinition.School.LUST: "SCHOOL_LUST",
	CardDefinition.School.GREED: "SCHOOL_GREED",
	CardDefinition.School.GLUTTONY: "SCHOOL_GLUTTONY"
}

const TAG_DESC_KEYS: Dictionary = {
	"taunt": "TAG_DESC_TAUNT",
	"divine_shield": "TAG_DESC_DIVINE_SHIELD",
	"lifesteal": "TAG_DESC_LIFESTEAL",
	"spell_lifesteal": "TAG_DESC_SPELL_LIFESTEAL",
	"deathrattle_draw": "TAG_DESC_DEATHRATTLE_DRAW",
	"poisonous": "TAG_DESC_POISONOUS",
	"spell_poisonous": "TAG_DESC_SPELL_POISONOUS",
	"rush": "TAG_DESC_RUSH",
	"rush_attack": "TAG_DESC_RUSH",
	"charge": "TAG_DESC_CHARGE",
	"rush_spell": "TAG_DESC_SPELL_RUSH",
	"spell_rush": "TAG_DESC_SPELL_RUSH",
	"quickcast": "TAG_DESC_SPELL_RUSH",
	"windfury": "TAG_DESC_WINDFURY",
	"stealth": "TAG_DESC_STEALTH",
	"reborn": "TAG_DESC_REBORN",
	"elusive": "TAG_DESC_ELUSIVE",
	"cleave": "TAG_DESC_CLEAVE",
	"frenzy": "TAG_DESC_FRENZY",
	"overheal": "TAG_DESC_OVERHEAL",
	"overkill": "TAG_DESC_OVERKILL",
	"honorable_kill": "TAG_DESC_HONORABLE_KILL",
	"dormant": "TAG_DESC_DORMANT",
	"combo": "TAG_DESC_COMBO",
	"finale": "TAG_DESC_FINALE",
	"overload": "TAG_DESC_OVERLOAD",
	"manathirst": "TAG_DESC_MANATHIRST",
	"infuse": "TAG_DESC_INFUSE",
	"corrupt": "TAG_DESC_CORRUPT",
	"magnetic": "TAG_DESC_MAGNETIC",
	"gluttony_absorb": "TAG_DESC_ABSORB"
}

var details_label: Label
var close_btn: Button


func _ready() -> void:
	color = Color(0.0, 0.0, 0.0, 0.78)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 410)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(vbox)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 310)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(scroll)

	details_label = Label.new()
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_label.custom_minimum_size = Vector2(484, 290)
	details_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(details_label)

	close_btn = Button.new()
	close_btn.text = tr("UI_INSPECT_CLOSE")
	close_btn.custom_minimum_size = Vector2(200, 46)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	close_btn.pressed.connect(func() -> void:
		visible = false
	)
	vbox.add_child(close_btn)


func show_creature(def: CardDefinition, equipped_spell_id: String, spell_level: int = 1) -> void:
	if def == null:
		return
	var sp: SpellDefinition = GameData.get_spell(equipped_spell_id)
	var def_tags: Array[String] = collect_def_tags(def)
	_render_details(def, def.mana_cost, def.attack, def.health, sp, spell_level, def_tags, null)


func show_card_instance(inst: CardInstance) -> void:
	if inst == null or inst.creature_def == null:
		return
	var lvl: int = inst.bound_spell.spell_level if inst.bound_spell != null else 1
	var inst_tags: Array[String] = collect_instance_tags(inst)
	_render_details(inst.creature_def, inst.current_mana_cost, inst.current_attack, inst.current_health, inst.bound_spell, lvl, inst_tags, inst)


static func collect_def_tags(def: CardDefinition) -> Array[String]:
	var result: Array[String] = []
	if def == null:
		return result
	for raw in def.tags:
		var tag_str: String = str(raw)
		if tag_str != "" and not result.has(tag_str):
			result.append(tag_str)
	return result


static func collect_instance_tags(inst: CardInstance) -> Array[String]:
	var result: Array[String] = []
	if inst == null:
		return result
	if inst.creature_def != null:
		result = collect_def_tags(inst.creature_def)
	for prop_name in ["active_tags", "absorbed_tags"]:
		var extra: Variant = inst.get(prop_name)
		if extra is Array:
			for raw in extra:
				var tag_str: String = str(raw)
				if tag_str != "" and not result.has(tag_str):
					result.append(tag_str)
	return result


static func format_tag_descriptions(tags: Array[String]) -> String:
	var readable_tags: Array[String] = []
	for raw in tags:
		var base: String = raw.get_slice(":", 0)
		var param: String = raw.get_slice(":", 1) if raw.contains(":") else ""
		if param == "":
			var sep_idx: int = base.rfind("_")
			if sep_idx > 0 and base.substr(sep_idx + 1).is_valid_int():
				param = base.substr(sep_idx + 1)
				base = base.substr(0, sep_idx)
		var desc_key: String = TAG_DESC_KEYS.get(base, "")
		if desc_key == "":
			desc_key = TraitRegistry.get_desc_key(raw)
		if desc_key == "":
			readable_tags.append(raw)
			continue
		var desc_txt: String = str(TranslationServer.translate(desc_key))
		var str_placeholders: int = desc_txt.count("%s")
		if str_placeholders == 1:
			desc_txt = desc_txt % param
		elif str_placeholders >= 2:
			desc_txt = desc_txt % [param, param]
		elif desc_txt.count("%d") == 1 and param.is_valid_int():
			desc_txt = desc_txt % int(param)
		readable_tags.append(desc_txt)
	return ", ".join(readable_tags) if not readable_tags.is_empty() else str(TranslationServer.translate("UI_NONE"))


func _render_details(def: CardDefinition, cost: int, atk: int, hp: int, sp: SpellDefinition, spell_level: int, tags: Array[String], live_inst: CardInstance = null) -> void:
	close_btn.text = tr("UI_INSPECT_CLOSE")
	var school_str: String = tr(SCHOOL_KEYS.get(def.school, "SCHOOL_NONE"))
	var tags_str: String = format_tag_descriptions(tags)

	var text: String = tr("UI_INSPECT_CREATURE") % [
		tr(def.name_key), cost, school_str, atk, hp, tags_str
	]

	if sp != null:
		var sp_school: String = tr(SCHOOL_KEYS.get(sp.school, "SCHOOL_NONE"))
		var cd_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", sp.cooldown_turns) % sp.cooldown_turns
		var p0: int = _calc_power(sp, 0, spell_level)
		var p1: int = _calc_power(sp, 1, spell_level)
		var p2: int = _calc_power(sp, 2, spell_level)
		var p3: int = _calc_power(sp, 3, spell_level)
		var has_quick_spell: bool = tags.has("rush_spell") or tags.has("quickcast") or tags.has("spell_rush")
		if has_quick_spell:
			text += tr("UI_INSPECT_SPELL") % [
				tr(sp.name_key), spell_level, sp.mana_cost, cd_str, sp_school, p0, p1, p2, p3
			]
		else:
			text += tr("UI_INSPECT_SPELL_DELAYED") % [
				tr(sp.name_key), spell_level, sp.mana_cost, cd_str, sp_school, p1, p2, p3
			]
	else:
		text += tr("UI_INSPECT_NO_SPELL")

	if live_inst != null:
		text += _format_live_state(live_inst)

	details_label.text = text
	visible = true


func _format_live_state(inst: CardInstance) -> String:
	var cd_left_str: String = tr("UI_STATUS_READY") if inst.spell_cooldown_left <= 0 else (tr_n("PLURAL_TURNS", "PLURAL_TURNS", inst.spell_cooldown_left) % inst.spell_cooldown_left)
	var statuses: Array[String] = []
	var dormant_left: int = _get_inst_dormant_left(inst)
	if dormant_left > 0:
		statuses.append(tr("UI_STATUS_DORMANT") % dormant_left)
	if _is_inst_stealthed(inst):
		statuses.append(tr("UI_STATUS_STEALTH"))
	if inst.has_divine_shield:
		statuses.append(tr("TAG_DIVINE_SHIELD"))
	if inst.is_stunned:
		statuses.append(tr("UI_STATUS_STUNNED"))
	elif inst.actions_left > 0:
		statuses.append(tr("UI_STATUS_READY"))
	else:
		statuses.append(tr("UI_STATUS_WAIT"))

	var status_str: String = ", ".join(statuses)
	return tr("UI_INSPECT_LIVE_STATE") % [
		inst.current_health,
		inst.max_health,
		inst.turns_on_board,
		inst.get_bound_spell_power(),
		cd_left_str,
		status_str
	]


func _is_inst_stealthed(inst: CardInstance) -> bool:
	if inst == null:
		return false
	if inst.has_method("has_stealth") and bool(inst.call("has_stealth")):
		return true
	return inst.get("has_stealth") == true or inst.get("is_stealthed") == true


func _get_inst_dormant_left(inst: CardInstance) -> int:
	for prop_name in ["dormant_turns", "dormant_turns_left"]:
		var val: Variant = inst.get(prop_name)
		if val is int and int(val) > 0:
			return int(val)
	return 0


func _calc_power(sp: SpellDefinition, host_turns: int, spell_level: int) -> int:
	var eff_turns: int = clampi(host_turns, 0, sp.max_escalation_turns)
	var lvl_bonus: int = maxi(0, spell_level - 1)
	var step_ratio: float = maxf(0.0, sp.escalation_multiplier - 1.0)
	var linear_bonus: int = roundi(float(sp.base_power) * step_ratio * float(eff_turns))
	return sp.base_power + lvl_bonus + linear_bonus


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			visible = false
			accept_event()
