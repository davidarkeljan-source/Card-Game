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
	"divine_shield": "TAG_DESC_DIVINE_SHIELD",
	"taunt": "TAG_DESC_TAUNT",
	"deathrattle_draw": "TAG_DESC_DEATHRATTLE_DRAW",
	"lifesteal": "TAG_DESC_LIFESTEAL",
	"poisonous": "TAG_DESC_POISON",
	"rush_attack": "TAG_DESC_RUSH_ATK",
	"rush_spell": "TAG_DESC_RUSH_SPELL",
	"quickcast": "TAG_DESC_RUSH_SPELL",
	"charge": "TAG_DESC_CHARGE",
	"stealth": "TAG_DESC_STEALTH",
	"cleave": "TAG_DESC_CLEAVE",
	"adjacent_buff": "TAG_DESC_ADJ_BUFF",
	"enrage_aura": "TAG_DESC_ENRAGE",
	"damage_grow": "TAG_DESC_ENRAGE",
	"frenzy": "TAG_DESC_FRENZY",
	"honorable_kill": "TAG_DESC_HONORABLE",
	"overkill": "TAG_DESC_OVERKILL",
	"overheal": "TAG_DESC_OVERHEAL",
	"stat_swap": "TAG_DESC_STAT_SWAP",
	"mirror_copy": "TAG_DESC_MIRROR",
	"sacrifice_buff": "TAG_DESC_SACRIFICE",
	"devour_weaker": "TAG_DESC_DEVOUR",
	"death_buff_board": "TAG_DESC_DEATH_BUFF",
	"gluttony_absorb": "TAG_DESC_ABSORB",
	"magnetic": "TAG_DESC_ABSORB",
	"dormant": "TAG_DESC_DORMANT",
	"lucifer_absorb": "TAG_DESC_LUCIFER",
	"phoenix_rebirth": "TAG_DESC_PHOENIX",
	"fire_mage_charge": "TAG_DESC_FIRE_MAGE",
	"combo": "TAG_DESC_COMBO",
	"finale": "TAG_DESC_FINALE",
	"overload": "TAG_DESC_OVERLOAD",
	"unlock_mana": "TAG_DESC_UNLOCK_MANA",
	"future_mana": "TAG_DESC_INVEST",
	"manathirst": "TAG_DESC_MANATHIRST",
	"abyssal_curse": "TAG_DESC_CURSE",
	"cast_when_drawn": "TAG_DESC_TRAP",
	"corrupt": "TAG_DESC_CORRUPT",
	"infuse": "TAG_DESC_INFUSE"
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
	panel.custom_minimum_size = Vector2(560, 420)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(vbox)

	details_label = Label.new()
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_label.custom_minimum_size = Vector2(520, 320)
	details_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	details_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(details_label)

	close_btn = Button.new()
	close_btn.text = tr("UI_INSPECT_CLOSE")
	close_btn.custom_minimum_size = Vector2(200, 46)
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
	_render_details(def, def.mana_cost, def.attack, def.health, def_tags, sp, spell_level, null)


func show_card_instance(inst: CardInstance) -> void:
	if inst == null or inst.creature_def == null:
		return
	var lvl: int = inst.bound_spell.spell_level if inst.bound_spell != null else 1
	var unit_tags: Array[String] = BoardSlot.collect_unit_tags(inst)
	_render_details(inst.creature_def, inst.current_mana_cost, inst.current_attack, inst.current_health, unit_tags, inst.bound_spell, lvl, inst)


static func collect_def_tags(def: CardDefinition) -> Array[String]:
	var result: Array[String] = []
	if def == null:
		return result
	for t in def.tags:
		var s: String = str(t)
		if s != "" and not result.has(s):
			result.append(s)
	for a in def.ability_ids:
		var sa: String = str(a)
		if sa != "" and not result.has(sa):
			result.append(sa)
	return result

static func format_tag_descriptions(tags: Array[String]) -> String:
	var readable_tags: Array[String] = []
	for raw in tags:
		var base: String = raw.get_slice(":", 0)
		var param: String = raw.get_slice(":", 1) if raw.contains(":") else ""
		var desc_key: String = TAG_DESC_KEYS.get(base, "")
		if desc_key == "":
			readable_tags.append(raw)
			continue
		var desc_txt: String = str(TranslationServer.translate(desc_key))
		var placeholder_count: int = desc_txt.count("%s")
		if placeholder_count == 1:
			desc_txt = desc_txt % param
		elif placeholder_count >= 2:
			desc_txt = desc_txt % [param, param]
		readable_tags.append(desc_txt)
	return ", ".join(readable_tags) if not readable_tags.is_empty() else str(TranslationServer.translate("UI_NONE"))

func _render_details(def: CardDefinition, cost: int, atk: int, hp: int, tags: Array[String], sp: SpellDefinition, spell_level: int, live_inst: CardInstance) -> void:
	close_btn.text = tr("UI_INSPECT_CLOSE")
	var school_str: String = tr(SCHOOL_KEYS.get(def.school, "SCHOOL_NONE"))
	var tags_str: String = format_tag_descriptions(tags)

	var text: String = tr("UI_INSPECT_CREATURE") % [
		tr(def.name_key), cost, school_str, atk, hp, tags_str
	]

	if sp != null:
		var sp_school: String = tr(SCHOOL_KEYS.get(sp.school, "SCHOOL_NONE"))
		var cd_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", sp.cooldown_turns) % sp.cooldown_turns
		var has_quick: bool = tags.has("rush_spell") or tags.has("quickcast")
		if has_quick:
			var p0: int = _calc_power(sp, 0, spell_level)
			var p1: int = _calc_power(sp, 1, spell_level)
			var p2: int = _calc_power(sp, 2, spell_level)
			var p3: int = _calc_power(sp, 3, spell_level)
			text += tr("UI_INSPECT_SPELL") % [
				tr(sp.name_key), spell_level, sp.mana_cost, cd_str, sp_school, p0, p1, p2, p3
			]
		else:
			var p1: int = _calc_power(sp, 0, spell_level)
			var p2: int = _calc_power(sp, 1, spell_level)
			var p3: int = _calc_power(sp, 2, spell_level)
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
	var dormant_left: int = int(inst.get("dormant_turns_left"))
	if dormant_left > 0:
		statuses.append(tr("UI_STATUS_DORMANT") % dormant_left)
	if inst.has_divine_shield:
		statuses.append(tr("TAG_DIVINE_SHIELD"))
	if BoardSlot._is_unit_stealthed(inst):
		statuses.append(tr("UI_STATUS_STEALTH"))
	if inst.is_stunned:
		statuses.append(tr("UI_STATUS_STUNNED"))
	elif dormant_left <= 0 and inst.actions_left > 0:
		statuses.append(tr("UI_STATUS_READY"))
	elif dormant_left <= 0:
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


func _calc_power(sp: SpellDefinition, effective_escalation_turns: int, spell_level: int) -> int:
	var eff_turns: int = clampi(effective_escalation_turns, 0, sp.max_escalation_turns)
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
